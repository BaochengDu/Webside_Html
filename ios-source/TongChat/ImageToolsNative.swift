import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit
import ImageIO
import CoreImage
import CoreImage.CIFilterBuiltins
import Vision

// All decoding, resizing, masking and exporting are local. No image upload.
private enum ITFailure {
    static func message(_ s: String) -> NSError { NSError(domain: "TongChat.ImageTools", code: 1, userInfo: [NSLocalizedDescriptionKey:s]) }
}
private enum ITFormat: String, CaseIterable, Identifiable, Sendable {
    case jpeg, png, webp
    var id: Self { self }
    var title: String { switch self { case .jpeg: "JPG"; case .png: "PNG"; case .webp: "WebP" } }
    var identifier: String { switch self { case .jpeg: "public.jpeg"; case .png: "public.png"; case .webp: "org.webmproject.webp" } }
    var ext: String { self == .jpeg ? "jpg" : rawValue }
    static var supported: [Self] {
        let ids = CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []
        return allCases.filter { ids.contains($0.identifier) }
    }
}
private struct ITInput: Identifiable, Sendable {
    let id = UUID()
    let name: String
    let bytes: Data
}
private struct ITOutput: Identifiable, Sendable {
    let id = UUID()
    let name: String
    let url: URL
    let width: Int
    let height: Int
    let size: Int
}
private struct ITBatchSettings: Sendable {
    let format: ITFormat
    let kb: Int?
    let width: Int?
    let height: Int?
}
private enum ITBackground: String, CaseIterable, Identifiable, Sendable {
    case original = "原背景", white = "白色", black = "黑色", red = "红色", blue = "蓝色"
    var id: Self { self }
    var color: CIColor {
        switch self {
        case .original, .white: CIColor(red: 1, green: 1, blue: 1)
        case .black: CIColor(red: 0.067, green: 0.067, blue: 0.067)
        case .red: CIColor(red: 0.86, green: 0.15, blue: 0.21)
        case .blue: CIColor(red: 0.26, green: 0.56, blue: 0.86)
        }
    }
}
private enum ITPreset: String, CaseIterable, Identifiable, Sendable {
    case original = "原比例", passport = "护照 33×48 mm", identity = "身份证 26×32 mm", one = "一寸 25×35 mm", two = "二寸 35×49 mm", custom = "自定义尺寸"
    var id: Self { self }
    var mm: CGSize? {
        switch self {
        case .original, .custom: nil
        case .passport: CGSize(width:33,height:48)
        case .identity: CGSize(width:26,height:32)
        case .one: CGSize(width:25,height:35)
        case .two: CGSize(width:35,height:49)
        }
    }
}
private struct ITPortraitSettings: Sendable {
    let mm: CGSize?
    let background: ITBackground
    let zoom: Double
    let horizontal: Double
    let vertical: Double
    let kb: Int?
    let copies: Int
}

private enum ITLocal {
    static let totalLimit = 60_000_000
    static let maximum = 16
    static func read(_ url: URL) throws -> ITInput {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys:[.fileSizeKey])
        guard let size = values.fileSize, size > 0, size <= totalLimit else { throw ITFailure.message("文件过大或为空（上限 60 MB）。") }
        let data = try Data(contentsOf:url)
        return try checked(name:url.lastPathComponent, bytes:data)
    }
    static func checked(name: String, bytes: Data) throws -> ITInput {
        guard bytes.count > 0, bytes.count <= totalLimit, let src = CGImageSourceCreateWithData(bytes as CFData,nil), CGImageSourceGetCount(src) > 0 else {
            throw ITFailure.message("不是可读取的图片，或文件超过 60 MB。")
        }
        return ITInput(name:name,bytes:bytes)
    }
    static func directory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("TongChatImageTools-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
        return url
    }
    static func decode(_ item: ITInput, maxSide: Int = 8000) throws -> CGImage {
        guard let src = CGImageSourceCreateWithData(item.bytes as CFData,[kCGImageSourceShouldCache:false] as CFDictionary),
              let props = CGImageSourceCopyPropertiesAtIndex(src,0,nil) as? [CFString:Any],
              let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              w > 0, h > 0, w.isFinite, h.isFinite else { throw ITFailure.message("图片尺寸无效。") }
        // Bound total decoded memory, even for tiny compressed inputs with huge dimensions.
        let factor = min(1, Double(maxSide)/max(w,h), sqrt(24_000_000/(w*h)))
        let bound = max(1,Int((max(w,h)*factor).rounded(.down)))
        let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:bound,kCGImageSourceShouldCacheImmediately:true]
        guard let image = CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary) else { throw ITFailure.message("本机无法解码这张图片。") }
        return image
    }
    static func render(_ image: CGImage, width:Int,height:Int,opaque:Bool, crop:CGRect? = nil) throws -> CGImage {
        guard width > 0, height > 0, width <= 8000,height <= 8000, width*height <= 24_000_000 else { throw ITFailure.message("输出尺寸超出本机安全范围。") }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = opaque
        let size = CGSize(width:width,height:height)
        let result = UIGraphicsImageRenderer(size:size,format:f).image { ctx in
            if opaque { UIColor.white.setFill(); ctx.cgContext.fill(CGRect(origin:.zero,size:size)) }
            UIImage(cgImage:image).draw(in:crop ?? CGRect(origin:.zero,size:size))
        }
        guard let cg = result.cgImage else { throw ITFailure.message("图片渲染失败。") }
        return cg
    }
    static func encode(_ image:CGImage,format:ITFormat,quality:Double,dpi:Int?=nil) throws -> Data {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data,format.identifier as CFString,1,nil) else {
            throw ITFailure.message("当前 iOS 不支持输出 "+format.title+"。")
        }
        var properties:[CFString:Any] = [:]
        if format != .png { properties[kCGImageDestinationLossyCompressionQuality] = quality }
        if let dpi { properties[kCGImagePropertyDPIWidth] = dpi; properties[kCGImagePropertyDPIHeight] = dpi }
        CGImageDestinationAddImage(dest,image,properties as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw ITFailure.message("图片编码失败。") }
        return data as Data
    }
    static func limited(_ image:CGImage,format:ITFormat,kb:Int?,allowResize:Bool,dpi:Int?=nil) throws -> (Data,Int,Int) {
        let cap = kb.map { $0*1000 }
        var current = image
        if format == .jpeg { current = try render(current,width:current.width,height:current.height,opaque:true) }
        for _ in 0..<22 {
            try Task.checkCancellation()
            let high = try encode(current,format:format,quality:0.94,dpi:dpi)
            guard let cap else { return (high,current.width,current.height) }
            if high.count <= cap { return (high,current.width,current.height) }
            var smallest = high
            if format != .png {
                var lo=0.04, hi=0.94
                for _ in 0..<9 {
                    let mid = (lo+hi)/2
                    let data = try encode(current,format:format,quality:mid,dpi:dpi)
                    if data.count < smallest.count { smallest=data }
                    if data.count <= cap { lo=mid } else { hi=mid }
                }
                if smallest.count <= cap {
                    // Find the best observed quality that meets the byte cap.
                    let candidate = try encode(current,format:format,quality:lo,dpi:dpi)
                    return (candidate.count <= cap ? candidate : smallest,current.width,current.height)
                }
            }
            guard allowResize, max(current.width,current.height)>1 else { break }
            let factor = min(0.85,max(0.25,sqrt(Double(cap)/Double(smallest.count))*0.9))
            let nw=max(1,Int(Double(current.width)*factor)), nh=max(1,Int(Double(current.height)*factor))
            current = try render(current,width:nw,height:nh,opaque:format == .jpeg)
        }
        throw ITFailure.message(allowResize ? "无法达到指定大小。请提高上限。" : "无法在固定像素尺寸下达到指定大小。请提高上限。")
    }
    static func batch(_ items:[ITInput], _ settings:ITBatchSettings) throws -> ([ITOutput],[String],URL) {
        let dir = try directory()
        do {
            var out:[ITOutput]=[], errors:[String]=[]
            for (i,item) in items.enumerated() {
                try Task.checkCancellation()
                do {
                    let result:ITOutput = try autoreleasepool {
                        let decoded = try decode(item)
                        let ratio = min(1, Double(settings.width ?? 8000)/Double(decoded.width), Double(settings.height ?? 8000)/Double(decoded.height))
                        let w=max(1,Int(Double(decoded.width)*ratio)), h=max(1,Int(Double(decoded.height)*ratio))
                        let img = try render(decoded,width:w,height:h,opaque:settings.format == .jpeg)
                        let (bytes,ow,oh)=try limited(img,format:settings.format,kb:settings.kb,allowResize:true)
                        let stem = URL(fileURLWithPath:item.name).deletingPathExtension().lastPathComponent
                        let safe = String(stem.map { $0 == "/" || $0 == "\\" || $0.isNewline ? "_" : $0 }.prefix(70))
                        let name = String(format:"%02d",i+1)+"-"+safe+"."+settings.format.ext
                        let url = dir.appendingPathComponent(name)
                        try bytes.write(to:url,options:.atomic)
                        return ITOutput(name:name,url:url,width:ow,height:oh,size:bytes.count)
                    }
                    out.append(result)
                } catch is CancellationError { throw CancellationError() }
                catch { errors.append(item.name+"： "+error.localizedDescription) }
            }
            let zip = dir.appendingPathComponent("处理后的图片.zip")
            if !out.isEmpty { try ITZip.write(out.map(\.url),to:zip) }
            return (out,errors,zip)
        } catch { try? FileManager.default.removeItem(at:dir); throw error }
    }
    static func portrait(_ item:ITInput,_ settings:ITPortraitSettings) throws -> CGImage {
        let decoded = try decode(item,maxSide:4000)
        var cg = decoded
        if settings.background != .original {
            let request = VNGeneratePersonSegmentationRequest()
            request.qualityLevel = .accurate
            request.outputPixelFormat = kCVPixelFormatType_OneComponent8
            let handler = VNImageRequestHandler(cgImage:decoded,orientation:.up,options:[:])
            let faces = VNDetectFaceRectanglesRequest()
            try handler.perform([faces,request])
            guard faces.results?.count == 1, let maskBuffer = request.results?.first?.pixelBuffer else { throw ITFailure.message("请使用仅包含一张清晰正面人脸的证件照。") }
            CVPixelBufferLockBaseAddress(maskBuffer,.readOnly)
            let mw=CVPixelBufferGetWidth(maskBuffer),mh=CVPixelBufferGetHeight(maskBuffer),rowStride=CVPixelBufferGetBytesPerRow(maskBuffer)
            var foreground=0
            if let address=CVPixelBufferGetBaseAddress(maskBuffer)?.assumingMemoryBound(to:UInt8.self) {
                for y in stride(from:0,to:mh,by:4) {for x in stride(from:0,to:mw,by:4) {if address[y*rowStride+x]>127{foreground+=1}}}
            }
            CVPixelBufferUnlockBaseAddress(maskBuffer,.readOnly)
            guard foreground > 0 else {throw ITFailure.message("未识别到有效人像，无法替换背景。")}
            let input = CIImage(cgImage:decoded)
            let mask0 = CIImage(cvPixelBuffer:maskBuffer)
            let mask = mask0.transformed(by:CGAffineTransform(scaleX:input.extent.width/mask0.extent.width,y:input.extent.height/mask0.extent.height)).cropped(to:input.extent)
            let filter = CIFilter.blendWithMask()
            filter.inputImage=input; filter.maskImage=mask
            filter.backgroundImage=CIImage(color:settings.background.color).cropped(to:input.extent)
            guard let output = filter.outputImage, let result=CIContext(options:[.cacheIntermediates:false]).createCGImage(output,from:input.extent) else {
                throw ITFailure.message("背景替换失败。")
            }
            cg=result
        }
        try Task.checkCancellation()
        let target = settings.mm.map { CGSize(width:($0.width*300/25.4).rounded(),height:($0.height*300/25.4).rounded()) } ?? CGSize(width:cg.width,height:cg.height)
        let scale=max(target.width/CGFloat(cg.width),target.height/CGFloat(cg.height))*CGFloat(settings.zoom)
        let sw=CGFloat(cg.width)*scale,sh=CGFloat(cg.height)*scale
        let crop=CGRect(x:(target.width-sw)*CGFloat(settings.horizontal),y:(target.height-sh)*CGFloat(settings.vertical),width:sw,height:sh)
        return try render(cg,width:Int(target.width),height:Int(target.height),opaque:true,crop:crop)
    }
    static func portraitFile(_ image:CGImage,_ settings:ITPortraitSettings) throws -> ITOutput {
        let (bytes,w,h)=try limited(image,format:.jpeg,kb:settings.kb,allowResize:settings.mm == nil,dpi:settings.mm == nil ? nil : 300)
        let dir=try directory(), name="证件照.jpg",url=dir.appendingPathComponent(name)
        try bytes.write(to:url,options:.atomic)
        return ITOutput(name:name,url:url,width:w,height:h,size:bytes.count)
    }
    static func printPDF(_ image:CGImage,_ settings:ITPortraitSettings) throws -> ITOutput {
        guard let mm=settings.mm else { throw ITFailure.message("请选择实际证件照尺寸。") }
        let pt:CGFloat=72/25.4, page=CGRect(x:0,y:0,width:210*pt,height:297*pt)
        let w=mm.width*pt,h=mm.height*pt,gap=3*pt,margin=10*pt
        let cols=Int((page.width-2*margin+gap)/(w+gap)), rows=Int((page.height-2*margin+gap)/(h+gap))
        guard cols>0,rows>0 else { throw ITFailure.message("照片尺寸不适合 A4 排版。") }
        let maxCopies=cols*rows, count=settings.copies == 0 ? maxCopies : settings.copies
        guard count<=maxCopies else { throw ITFailure.message("当前尺寸一页最多 "+String(maxCopies)+" 张，请减少打印数量。") }
        let dir=try directory(),name="证件照-A4.pdf",url=dir.appendingPathComponent(name)
        let pdf=UIGraphicsPDFRenderer(bounds:page)
        try pdf.writePDF(to:url) { ctx in
            ctx.beginPage()
            UIColor.white.setFill();ctx.cgContext.fill(page)
            let actualCols=min(cols,count)
            let actualRows=(count+actualCols-1)/actualCols
            let x0=(page.width-CGFloat(actualCols)*w-CGFloat(actualCols-1)*gap)/2
            let y0=(page.height-CGFloat(actualRows)*h-CGFloat(actualRows-1)*gap)/2
            for i in 0..<count {
                let r=CGRect(x:x0+CGFloat(i%actualCols)*(w+gap),y:y0+CGFloat(i/actualCols)*(h+gap),width:w,height:h)
                UIImage(cgImage:image).draw(in:r)
                ctx.cgContext.setStrokeColor(UIColor.lightGray.cgColor)
                ctx.cgContext.setLineWidth(0.25);ctx.cgContext.stroke(r)
            }
        }
        let size=(try url.resourceValues(forKeys:[.fileSizeKey])).fileSize ?? 0
        return ITOutput(name:name,url:url,width:image.width,height:image.height,size:size)
    }
}

// Standard ZIP stored entries, UTF-8 filename flag, CRC32 and central directory.
private enum ITZip {
    static func crc(_ data:Data)->UInt32 {
        var v:UInt32=0xffffffff
        for b in data { v ^= UInt32(b); for _ in 0..<8 { v = (v>>1) ^ ((v&1)==1 ? 0xedb88320:0) } }
        return v ^ 0xffffffff
    }
    static func write(_ files:[URL],to url:URL)throws {
        guard FileManager.default.createFile(atPath:url.path,contents:nil) else { throw ITFailure.message("无法创建 ZIP。") }
        let handle=try FileHandle(forWritingTo:url); defer { try? handle.close() }
        var central=Data(), offset:UInt32=0
        func u16(_ n:UInt16)->Data { var v=n.littleEndian; return withUnsafeBytes(of:&v){Data($0)} }
        func u32(_ n:UInt32)->Data { var v=n.littleEndian; return withUnsafeBytes(of:&v){Data($0)} }
        for file in files {
            try Task.checkCancellation()
            let bytes=try Data(contentsOf:file), name=Data(file.lastPathComponent.utf8)
            guard bytes.count<=Int(UInt32.max), UInt64(offset)+UInt64(bytes.count)+UInt64(name.count)+30 < UInt64(UInt32.max) else { throw ITFailure.message("ZIP 过大。") }
            let size=UInt32(bytes.count), checksum=crc(bytes)
            let common=u16(20)+u16(0x0800)+u16(0)+u16(0)+u16(0x21)+u32(checksum)+u32(size)+u32(size)+u16(UInt16(name.count))+u16(0)
            let local=u32(0x04034b50)+common+name
            try handle.write(contentsOf:local);try handle.write(contentsOf:bytes)
            central += u32(0x02014b50)+u16(20)+common+u16(0)+u16(0)+u16(0)+u32(0)+u32(offset)+name
            offset += UInt32(local.count)+size
        }
        try handle.write(contentsOf:central)
        let n=UInt16(files.count)
        try handle.write(contentsOf:u32(0x06054b50)+u16(0)+u16(0)+u16(n)+u16(n)+u32(UInt32(central.count))+u32(offset)+u16(0))
    }
}

@MainActor
struct ImageToolsNative: View {
    private enum Mode:String,CaseIterable,Identifiable { case batch="图片处理",portrait="人像 / 证件照"; var id:Self{self} }
    @State private var mode:Mode = .batch
    @State private var items:[ITInput]=[]
    @State private var photoItems:[PhotosPickerItem]=[]
    @State private var importer=false
    @State private var busy=false
    @State private var message=""
    @State private var format:ITFormat = .jpeg
    @State private var limit=""
    @State private var width=""
    @State private var height=""
    @State private var outputs:[ITOutput]=[]
    @State private var archive:URL?
    @State private var preset:ITPreset = .one
    @State private var mmW="35"
    @State private var mmH="45"
    @State private var portraitKB=""
    @State private var background:ITBackground = .original
    @State private var zoom=1.0
    @State private var horizontal=0.5
    @State private var vertical=0.5
    @State private var copies=0
    @State private var preview:CGImage?
    @State private var portraitOutput:ITOutput?
    var body:some View {
        Form {
            Section {
                Picker("工具",selection:$mode) { ForEach(Mode.allCases){Text($0.rawValue).tag($0)} }.pickerStyle(.segmented)
                Text("只在本机处理，不上传图片。每次最多 16 张，共 60 MB。").font(.footnote).foregroundStyle(.secondary)
                PhotosPicker(selection:$photoItems,maxSelectionCount:mode == .batch ? ITLocal.maximum:1,matching:.images,preferredItemEncoding:.current) { Label("从相册选择",systemImage:"photo.on.rectangle") }
                Button { importer=true } label:{Label("从文件选择",systemImage:"folder")}
                ForEach(items) { item in HStack{Text(item.name).lineLimit(1);Spacer();Text(sizeText(item.bytes.count)).foregroundStyle(.secondary)}.font(.caption) }
                if !items.isEmpty { Button("清空选择",role:.destructive){reset()} }
            }
            if mode == .batch { batchFields; batchResults } else { portraitFields; portraitResults }
            if busy { Section{ProgressView("正在本机处理…")} }
            if !message.isEmpty { Section{Text(message).font(.footnote).foregroundStyle(.secondary)} }
        }
        .disabled(busy)
        .navigationTitle("图片工具")
        .tongThemeList()
        .fileImporter(isPresented:$importer,allowedContentTypes:[.image],allowsMultipleSelection:mode == .batch) { result in
            switch result {case .success(let urls):importFiles(urls);case .failure(let error):message=error.localizedDescription}
        }
        .onChange(of:photoItems){_,new in if !new.isEmpty { importPhotos(new) }}
        .onChange(of:mode){_,_ in reset()}
        .onChange(of:preset){_,_ in invalidatePortrait()}
        .onChange(of:mmW){_,_ in invalidatePortrait()}
        .onChange(of:mmH){_,_ in invalidatePortrait()}
        .onChange(of:background){_,_ in invalidatePortrait()}
        .onChange(of:zoom){_,_ in invalidatePortrait()}
        .onChange(of:horizontal){_,_ in invalidatePortrait()}
        .onChange(of:vertical){_,_ in invalidatePortrait()}
        .onChange(of:portraitKB){_,_ in portraitOutput=nil}
        .onChange(of:copies){_,_ in portraitOutput=nil}
    }
    private var batchFields:some View {
        Section("压缩、改尺寸、转格式") {
            Picker("输出格式",selection:$format) {ForEach(ITFormat.supported){Text($0.title).tag($0)}}
            if !ITFormat.supported.contains(.webp) {Text("本机可解码 WebP 时支持导入；系统不提供 WebP 编码则不显示该输出格式。").font(.caption).foregroundStyle(.secondary)}
            numField("大小上限 KB（可选）",text:$limit)
            HStack {ForEach([100,200,500],id:\.self){n in Button("\(n) KB"){limit=String(n)}.buttonStyle(.bordered)}}
            numField("最大宽度 px（可选）",text:$width)
            numField("最大高度 px（可选）",text:$height)
            Text("保持比例，不放大。超过上限时继续降低质量或像素；PNG 保留透明，JPG 透明处变白。超大图会按本机内存限制缩小。").font(.caption).foregroundStyle(.secondary)
            Button("处理图片"){runBatch()}.buttonStyle(.borderedProminent).disabled(items.isEmpty)
        }.onChange(of:format){_,_ in clearBatch()}.onChange(of:limit){_,_ in clearBatch()}.onChange(of:width){_,_ in clearBatch()}.onChange(of:height){_,_ in clearBatch()}
    }
    @ViewBuilder private var batchResults:some View {
        if !outputs.isEmpty {
            Section("结果") {
                ForEach(outputs){r in
                    VStack(alignment:.leading){Text(r.name).font(.subheadline); Text("\(r.width) × \(r.height) px · "+sizeText(r.size)).font(.caption).foregroundStyle(.secondary);ShareLink(item:r.url){Label("分享 / 存到文件",systemImage:"square.and.arrow.up")}}
                }
                if let archive {ShareLink(item:archive){Label("打包分享 ZIP",systemImage:"archivebox")}}
            }
        }
    }
    private var portraitFields:some View {
        Section("人像换底色和证件照") {
            Picker("尺寸",selection:$preset){ForEach(ITPreset.allCases){Text($0.rawValue).tag($0)}}
            if preset == .custom {numField("宽 mm",text:$mmW,decimal:true);numField("高 mm",text:$mmH,decimal:true)}
            Picker("底色",selection:$background){ForEach(ITBackground.allCases){Text($0.rawValue).tag($0)}}
            Text("缩放"); Slider(value:$zoom,in:1...3)
            Text("左右构图"); Slider(value:$horizontal,in:0...1)
            Text("上下构图"); Slider(value:$vertical,in:0...1)
            Button("重置构图"){zoom=1;horizontal=0.5;vertical=0.5}
            Text("选择正面、头顶和肩膀完整的照片。背景分割仅在本机，不修脸；仍需核对办理方标准。").font(.caption).foregroundStyle(.secondary)
            Button("生成构图预览"){makePreview()}.buttonStyle(.borderedProminent).disabled(items.isEmpty)
        }
    }
    @ViewBuilder private var portraitResults:some View {
        if let preview {
            Section("预览及导出") {
                Image(uiImage:UIImage(cgImage:preview)).resizable().scaledToFit().frame(maxHeight:320).frame(maxWidth:.infinity)
                Text("\(preview.width) × \(preview.height) px"+(preset == .original ? "" : " · 300 DPI")).font(.caption)
                numField("电子照大小上限 KB（可选）",text:$portraitKB)
                Button("生成电子照 JPG"){exportPortrait(pdf:false)}
                if preset != .original {
                    Picker("A4 打印份数",selection:$copies){Text("铺满一页").tag(0);ForEach([4,6,8,12],id:\.self){Text("\($0) 张").tag($0)}}
                    Button("生成 A4 打印 PDF"){exportPortrait(pdf:true)}
                    Text("打印时用 A4、实际大小 / 100%，不要选适合页面。").font(.caption).foregroundStyle(.secondary)
                }
                if let r=portraitOutput {Text(r.name+" · "+sizeText(r.size));ShareLink(item:r.url){Label("分享 / 存到文件",systemImage:"square.and.arrow.up")}}
            }
        }
    }
    private func numField(_ title:String,text:Binding<String>,decimal:Bool=false)->some View {
        VStack(alignment:.leading){Text(title).font(.caption).foregroundStyle(.secondary);TextField("不限",text:text).keyboardType(decimal ? .decimalPad:.numberPad)}
    }
    private func sizeText(_ count:Int)->String {String(format:"%.1f KB",Double(count)/1000)}
    private func clearBatch(){outputs=[];archive=nil}
    private func invalidatePortrait(){preview=nil;portraitOutput=nil}
    private func reset(){items=[];photoItems=[];clearBatch();invalidatePortrait();message=""}
    private func accept(_ input:[ITInput]) throws {
        guard !input.isEmpty,input.count <= (mode == .batch ? ITLocal.maximum:1),input.reduce(0,{$0+$1.bytes.count})<=ITLocal.totalLimit else {throw ITFailure.message("最多 16 张、共 60 MB；人像模式只能选一张。")}
        items=input;clearBatch();invalidatePortrait();message="已选择 \(input.count) 张图片。"
    }
    private func importFiles(_ urls:[URL]) {
        guard !busy else{return}
        busy=true;message=""
        Task { defer{busy=false}
            do{
                guard urls.count <= (mode == .batch ? ITLocal.maximum:1) else {throw ITFailure.message("选择的图片数量过多。")}
                let input=try await Task.detached(priority:.userInitiated){
                    var list:[ITInput]=[], total=0
                    for url in urls { let i=try ITLocal.read(url);total+=i.bytes.count;guard total<=ITLocal.totalLimit else{throw ITFailure.message("图片总大小超过 60 MB。")};list.append(i) }
                    return list
                }.value
                try accept(input)
            }catch{message=error.localizedDescription}
        }
    }
    private func importPhotos(_ selected:[PhotosPickerItem]) {
        guard !busy else{return}
        busy=true;message=""
        Task { defer{busy=false;photoItems=[]}
            do {
                var list:[ITInput]=[],total=0
                for (i,photo) in selected.enumerated() {
                    guard let data=try await photo.loadTransferable(type:Data.self) else {throw ITFailure.message("相册图片不可读取。")}
                    let ext=photo.supportedContentTypes.first?.preferredFilenameExtension ?? "image"
                    let item=try ITLocal.checked(name:"相册-"+String(i+1)+"."+ext,bytes:data)
                    total+=data.count;guard total<=ITLocal.totalLimit else{throw ITFailure.message("图片总大小超过 60 MB。")};list.append(item)
                }
                try accept(list)
            }catch{message=error.localizedDescription}
        }
    }
    private func optionalNumber(_ raw:String,_ range:ClosedRange<Int>,_ label:String)throws->Int? {
        let s=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        if s.isEmpty{return nil}
        guard let n=Int(s),range.contains(n) else{throw ITFailure.message(label+"超出范围（"+String(range.lowerBound)+"–"+String(range.upperBound)+"）。")}
        return n
    }
    private func runBatch(){
        do{
            let config=ITBatchSettings(format:format,kb:try optionalNumber(limit,5...20000,"大小上限"),width:try optionalNumber(width,1...8000,"最大宽度"),height:try optionalNumber(height,1...8000,"最大高度"))
            let input=items;clearBatch();busy=true;message=""
            Task{defer{busy=false};do{
                let (out,errors,zip)=try await Task.detached(priority:.userInitiated){try ITLocal.batch(input,config)}.value
                outputs=out;archive=out.isEmpty ? nil : zip
                message="成功 \(out.count)/\(input.count) 张。"+(errors.isEmpty ? "" : "\n"+errors.joined(separator:"\n"))
            }catch{message=error.localizedDescription}}
        }catch{message=error.localizedDescription}
    }
    private func portraitSettings()throws->ITPortraitSettings {
        var mm=preset.mm
        if preset == .custom {
            guard let w=Double(mmW),let h=Double(mmH),w.isFinite,h.isFinite,(10...150).contains(w),(10...220).contains(h) else{throw ITFailure.message("自定义尺寸：宽 10–150 mm，高 10–220 mm。")}
            mm=CGSize(width:w,height:h)
        }
        return ITPortraitSettings(mm:mm,background:background,zoom:zoom,horizontal:horizontal,vertical:vertical,kb:try optionalNumber(portraitKB,5...20000,"大小上限"),copies:copies)
    }
    private func makePreview(){
        guard let item=items.first else{return}
        do{
            let settings=try portraitSettings();invalidatePortrait();busy=true;message=""
            Task{defer{busy=false};do{preview=try await Task.detached(priority:.userInitiated){try ITLocal.portrait(item,settings)}.value;message="预览已生成，请确认构图。"}catch{message=error.localizedDescription}}
        }catch{message=error.localizedDescription}
    }
    private func exportPortrait(pdf:Bool){
        guard let preview else{return}
        do{
            let settings=try portraitSettings();portraitOutput=nil;busy=true;message=""
            Task{defer{busy=false};do{
                portraitOutput=try await Task.detached(priority:.userInitiated){if pdf {return try ITLocal.printPDF(preview,settings)};return try ITLocal.portraitFile(preview,settings)}.value
                message="文件已在本机生成。"
            }catch{message=error.localizedDescription}}
        }catch{message=error.localizedDescription}
    }
}
