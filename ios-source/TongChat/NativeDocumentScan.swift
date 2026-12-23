import SwiftUI
import UIKit
import Vision
import VisionKit
import CoreImage
import ImageIO
import PhotosUI
import UniformTypeIdentifiers
import AVFoundation

// All images, geometry and rendered files stay on this device. No networking.
enum NativeScanFilter:String,CaseIterable,Identifiable,Sendable{
 case original,gray,blackWhite,enhanced
 var id:String{rawValue}
 var title:String{switch self{case .original:return "原色";case .gray:return "灰度";case .blackWhite:return "黑白";case .enhanced:return "增强"}}
}
struct NativeScanCorners:Sendable{
 // Upright image coordinates: upper-left origin, TL/TR/BR/BL order.
 var points:[CGPoint]
 static var full:Self{Self(points:[CGPoint(x:0,y:0),CGPoint(x:1,y:0),CGPoint(x:1,y:1),CGPoint(x:0,y:1)])}
 var area:CGFloat{
  guard points.count==4 else{return 0}
  return abs((0..<4).reduce(CGFloat.zero){sum,i in let a=points[i],b=points[(i+1)%4];return sum+a.x*b.y-b.x*a.y})/2
 }
 var valid:Bool{
  guard points.count==4,area>=0.015,points.allSatisfy({$0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y)}) else{return false}
  // Strictly convex and correctly ordered: prevents twisted or degenerate crops.
  for i in 0..<4{
   let a=points[i],b=points[(i+1)%4],c=points[(i+2)%4]
   let cross=(b.x-a.x)*(c.y-b.y)-(b.y-a.y)*(c.x-b.x)
   if cross<0.001{return false}
  }
  return true
 }
 mutating func set(_ index:Int,_ p:CGPoint){
  guard points.indices.contains(index) else{return}
  points[index]=CGPoint(x:min(1,max(0,p.x)),y:min(1,max(0,p.y)))
 }
}
struct NativeScanPage:Identifiable,Sendable{
 let id:UUID;let original:Data
 var corners:NativeScanCorners
 var filter:NativeScanFilter
 var preview:Data
 var detected:Bool
}
enum NativeScanFailure:LocalizedError{
 case unreadable,tooLarge,invalidCorners,renderFailed,empty
 var errorDescription:String?{switch self{case .unreadable:return "无法读取这张图片。";case .tooLarge:return "图片过大，单张文件最多 40 MB。";case .invalidCorners:return "四个角必须围成有效的文档区域，请调整位置。";case .renderFailed:return "文档处理失败，请尝试重新调整四角或更换图片。";case .empty:return "请先添加至少一页。"}}
}
enum NativeScanExportKind:Sendable{
 case jpg,pdf
}
struct NativeScanExport:Identifiable,Sendable{
 let id=UUID();let directory:URL;let files:[URL]
}

// Bounded, upright image data and real Vision/Core Image processing.
enum NativeScanPipeline{
 static let maxPages=20
 static let maxBytes=40_000_000
 static let maxSide:CGFloat=2400
 private static let ciContext=CIContext(options:[.cacheIntermediates:false])

 static func upright(_ image:UIImage,maxSide:CGFloat)->UIImage?{
  guard image.size.width>0,image.size.height>0,image.size.width.isFinite,image.size.height.isFinite else{return nil}
  let pixels=CGSize(width:image.size.width*image.scale,height:image.size.height*image.scale)
  let ratio=min(1,maxSide/max(pixels.width,pixels.height))
  let size=CGSize(width:max(1,round(pixels.width*ratio)),height:max(1,round(pixels.height*ratio)))
  let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true
  return UIGraphicsImageRenderer(size:size,format:format).image{ctx in
   UIColor.white.setFill();ctx.fill(CGRect(origin:.zero,size:size));image.draw(in:CGRect(origin:.zero,size:size))
  }
 }
 static func normalizedJPEG(_ image:UIImage)throws->Data{
  guard let upright=upright(image,maxSide:maxSide),let data=upright.jpegData(compressionQuality:0.91)else{throw NativeScanFailure.unreadable}
  return data
 }
 static func makePage(_ input:Data,detect:Bool=true)throws->NativeScanPage{
  guard !input.isEmpty,input.count<=maxBytes else{throw NativeScanFailure.tooLarge}
  // Downsample using ImageIO before decoding a potentially huge camera/import file.
  // Applying the transform flattens EXIF rotation and mirroring to upright pixels.
  guard let source=CGImageSourceCreateWithData(input as CFData,nil),
        let cg=CGImageSourceCreateThumbnailAtIndex(source,0,[
         kCGImageSourceCreateThumbnailFromImageAlways:true,
         kCGImageSourceCreateThumbnailWithTransform:true,
         kCGImageSourceThumbnailMaxPixelSize:Int(maxSide),
         kCGImageSourceShouldCacheImmediately:true
        ] as CFDictionary) else{throw NativeScanFailure.unreadable}
  let normalized=try normalizedJPEG(UIImage(cgImage:cg))
  let found=detect ? detectCorners(normalized):nil
  let corners=found ?? .full
  let thumb=try preview(normalized,corners:corners,filter:.original)
  return NativeScanPage(id:UUID(),original:normalized,corners:corners,filter:.original,preview:thumb,detected:found != nil)
 }
 static func detectCorners(_ normalized:Data)->NativeScanCorners?{
  guard let image=UIImage(data:normalized)?.cgImage else{return nil}
  let request=VNDetectRectanglesRequest()
  request.minimumConfidence=0.45
  request.minimumAspectRatio=0.2
  request.maximumAspectRatio=1
  request.minimumSize=0.15
  request.quadratureTolerance=30
  request.maximumObservations=8
  do{
   try VNImageRequestHandler(cgImage:image,orientation:.up,options:[:]).perform([request])
   let candidates=(request.results ?? []).compactMap{observation -> (NativeScanCorners,CGFloat)? in
    func convert(_ p:CGPoint)->CGPoint{CGPoint(x:min(1,max(0,p.x)),y:min(1,max(0,1-p.y)))}
    let corners=NativeScanCorners(points:[convert(observation.topLeft),convert(observation.topRight),convert(observation.bottomRight),convert(observation.bottomLeft)])
    // Prefer the most prominent confident document over a small inner rectangle.
    guard corners.valid else{return nil}
    return(corners,corners.area*CGFloat(observation.confidence))
   }
   return candidates.max(by:{$0.1<$1.1})?.0
  }catch{return nil}
 }
 static func ciFilter(_ name:String,image:CIImage,values:[String:Any]=[:])->CIImage?{
  guard let filter=CIFilter(name:name)else{return nil}
  filter.setValue(image,forKey:kCIInputImageKey)
  for (key,value) in values{filter.setValue(value,forKey:key)}
  return filter.outputImage
 }
 static func render(_ data:Data,corners:NativeScanCorners,filter:NativeScanFilter)throws->UIImage{
  guard corners.valid else{throw NativeScanFailure.invalidCorners}
  guard let cg=UIImage(data:data)?.cgImage else{throw NativeScanFailure.unreadable}
  let source=CIImage(cgImage:cg),extent=source.extent
  let p=corners.points
  func ciPoint(_ point:CGPoint)->CIVector{
   CIVector(x:extent.minX+point.x*extent.width,y:extent.minY+(1-point.y)*extent.height)
  }
  var output:CIImage
  // Skip resampling for an already-cropped VisionKit page or full-image export.
  if p==NativeScanCorners.full.points{output=source}
  else{
   guard let corrected=ciFilter("CIPerspectiveCorrection",image:source,values:[
    "inputTopLeft":ciPoint(p[0]),"inputTopRight":ciPoint(p[1]),
    "inputBottomRight":ciPoint(p[2]),"inputBottomLeft":ciPoint(p[3])
   ])else{throw NativeScanFailure.renderFailed}
   output=corrected
  }
  let documentExtent=output.extent
  switch filter{
  case .original:break
  case .gray:
   guard let gray=ciFilter("CIColorControls",image:output,values:[kCIInputSaturationKey:0])else{throw NativeScanFailure.renderFailed}
   output=gray
  case .blackWhite:
   guard let gray=ciFilter("CIColorControls",image:output,values:[kCIInputSaturationKey:0,kCIInputContrastKey:1.15]),
         let bw=ciFilter("CIColorThreshold",image:gray,values:["inputThreshold":0.56])else{throw NativeScanFailure.renderFailed}
   output=bw
  case .enhanced:
   guard let vivid=ciFilter("CIColorControls",image:output,values:[kCIInputSaturationKey:0.85,kCIInputContrastKey:1.2,kCIInputBrightnessKey:0.035]),
         let sharp=ciFilter("CISharpenLuminance",image:vivid,values:[kCIInputSharpnessKey:0.45])else{throw NativeScanFailure.renderFailed}
   output=sharp
  }
  let target=documentExtent.integral
  guard !target.isInfinite,!target.isNull,target.width.isFinite,target.height.isFinite,target.width>=8,target.height>=8,target.width*target.height<25_000_000,
        let rendered=ciContext.createCGImage(output.cropped(to:target),from:target) else{throw NativeScanFailure.renderFailed}
  guard let flattened=upright(UIImage(cgImage:rendered),maxSide:maxSide)else{throw NativeScanFailure.renderFailed}
  return flattened
 }
 static func preview(_ original:Data,corners:NativeScanCorners,filter:NativeScanFilter)throws->Data{
  let image=try render(original,corners:corners,filter:filter)
  guard let small=upright(image,maxSide:780)?.jpegData(compressionQuality:0.86)else{throw NativeScanFailure.renderFailed}
  return small
 }
 static func export(_ pages:[NativeScanPage],kind:NativeScanExportKind)throws->NativeScanExport{
  guard !pages.isEmpty else{throw NativeScanFailure.empty}
  let folder=FileManager.default.temporaryDirectory.appendingPathComponent("tongchat-scan-"+UUID().uuidString,isDirectory:true)
  try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false)
  do{
   var urls=[URL]()
   switch kind{
   case .jpg:
    for (index,page) in pages.enumerated(){
     let url=folder.appendingPathComponent(String(format:"扫描件-%02d.jpg",index+1))
     try autoreleasepool{
      let image=try render(page.original,corners:page.corners,filter:page.filter)
      guard let jpg=image.jpegData(compressionQuality:0.94)else{throw NativeScanFailure.renderFailed}
      try jpg.write(to:url,options:[.atomic,.completeFileProtection])
     }
     urls.append(url)
    }
   case .pdf:
    let url=folder.appendingPathComponent("扫描件.pdf")
    let portrait=CGRect(x:0,y:0,width:595.28,height:841.89)
    let renderer=UIGraphicsPDFRenderer(bounds:portrait)
    var error:Error?
    try renderer.writePDF(to:url){context in
     for page in pages{
      if error != nil{break}
      autoreleasepool{
       do{
        let image=try render(page.original,corners:page.corners,filter:page.filter)
        let bounds=image.size.width>image.size.height ? CGRect(x:0,y:0,width:portrait.height,height:portrait.width):portrait
        context.beginPage(withBounds:bounds,pageInfo:[:])
        UIColor.white.setFill();context.cgContext.fill(bounds)
        let margin:CGFloat=22
        let available=bounds.insetBy(dx:margin,dy:margin)
        let scale=min(available.width/image.size.width,available.height/image.size.height)
        let width=image.size.width*scale,height=image.size.height*scale
        image.draw(in:CGRect(x:bounds.midX-width/2,y:bounds.midY-height/2,width:width,height:height))
       }catch let e{error=e}
      }
     }
    }
    if let error{throw error}
    try FileManager.default.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:url.path)
    urls=[url]
   }
   return NativeScanExport(directory:folder,files:urls)
  }catch{try? FileManager.default.removeItem(at:folder);throw error}
 }
}

struct NativeDocumentScan:View{
 @State private var pages=[NativeScanPage]();@State private var selected:UUID?
 @State private var camera=false;@State private var photoItems=[PhotosPickerItem]();@State private var filePicker=false
 @State private var editor:NativeScanPage?;@State private var busy=false;@State private var progress="";@State private var note=""
 @State private var exported:NativeScanExport?;@State private var exportDirectory:URL?
 @State private var permissionAlert=false
 var index:Int?{pages.firstIndex(where:{$0.id==selected})}
 var body:some View{
  ScrollView{VStack(spacing:16){
   VStack(alignment:.leading,spacing:7){
    Label("证件扫描",systemImage:"doc.viewfinder").font(.title2.bold()).foregroundStyle(themeInk)
    Text("自动找边 · 四角矫正 · 原色 / 灰度 / 黑白 / 增强 · JPG / PDF").font(.footnote).foregroundStyle(themeMuted)
    Text("所有处理在手机本地完成，不上传证件或照片。最多 20 页。").font(.caption).foregroundStyle(themeMuted)
   }.frame(maxWidth:.infinity,alignment:.leading).padding(16).background(themeSurface,in:RoundedRectangle(cornerRadius:20))
   sourceRow
   if busy{ProgressView(progress.isEmpty ? "正在处理…":progress).frame(maxWidth:.infinity).padding(12)}
   if !note.isEmpty{Text(note).font(.footnote).foregroundStyle(themeMuted).frame(maxWidth:.infinity,alignment:.leading)}
   if pages.isEmpty{
    ContentUnavailableView("暂无扫描页",systemImage:"doc.viewfinder",description:Text("拍摄证件或纸质文档，也可从相册、文件导入图片。")).padding(.vertical,12)
   }else{
    Text("共 \(pages.count) 页 · 按下方顺序导出").font(.subheadline.bold()).frame(maxWidth:.infinity,alignment:.leading)
    thumbnails
    if let i=index{pageDetails(pages[i],i)}
    exportRow
   }
  }.padding(16)}.tongThemeScreen().navigationTitle("证件扫描").navigationBarTitleDisplayMode(.inline)
   .sheet(isPresented:$camera){NativeScanCamera(maxPages:NativeScanPipeline.maxPages-pages.count){data,message in camera=false;if let message{note=message};if !data.isEmpty{Task{await add(data,detect:false)}}}.ignoresSafeArea()}
   .sheet(item:$editor){page in NativeScanEditor(page:page){corners,filter in editor=nil;Task{await apply(page.id,corners,filter)}}}
   .sheet(item:$exported,onDismiss:cleanupExport){result in NativeScanActivity(files:result.files)}
   .fileImporter(isPresented:$filePicker,allowedContentTypes:[.image],allowsMultipleSelection:true){result in
    switch result{case .success(let urls):Task{await importFiles(urls)};case .failure(let error):note=error.localizedDescription}
   }
   .onChange(of:photoItems){_,items in if !items.isEmpty{Task{await importPhotos(items)}}}
   .alert("需要相机权限",isPresented:$permissionAlert){Button("取消",role:.cancel){};Button("前往设置"){if let url=URL(string:UIApplication.openSettingsURLString){UIApplication.shared.open(url)}}}message:{Text("请在系统设置中允许潼Chat使用相机，或直接选择已有照片。")}
   .onDisappear{if exported==nil{cleanupExport()}}
 }
 var sourceRow:some View{
  HStack(spacing:8){
   Button{Task{await openCamera()}}label:{Label("拍照扫描",systemImage:"camera")}.buttonStyle(.borderedProminent).tint(themeAction)
   PhotosPicker(selection:$photoItems,maxSelectionCount:max(1,NativeScanPipeline.maxPages-pages.count),matching:.images){Label("相册",systemImage:"photo.on.rectangle")}.buttonStyle(.bordered)
   Button{filePicker=true}label:{Label("文件",systemImage:"folder")}.buttonStyle(.bordered)
  }.disabled(busy || pages.count>=NativeScanPipeline.maxPages)
 }
 var thumbnails:some View{
  ScrollView(.horizontal){HStack(spacing:9){ForEach(Array(pages.enumerated()),id:\.offset){i,page in
   Button{selected=page.id}label:{VStack(spacing:4){
    if let image=UIImage(data:page.preview){Image(uiImage:image).resizable().scaledToFit().frame(width:66,height:76).background(.white)}
    Text("第 \(i+1) 页").font(.caption)
   }.padding(7).background(selected==page.id ? themeBubbleMine:themeSurface,in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(selected==page.id ? plum:themeOutline,lineWidth:selected==page.id ? 2:1))}.buttonStyle(.plain)
  }}.padding(.vertical,3)}
 }
 func pageDetails(_ p:NativeScanPage,_ i:Int)->some View{
  VStack(spacing:12){
   if let image=UIImage(data:p.preview){Image(uiImage:image).resizable().scaledToFit().frame(maxHeight:310).frame(maxWidth:.infinity).background(.white).clipShape(RoundedRectangle(cornerRadius:10)).overlay(RoundedRectangle(cornerRadius:10).stroke(themeOutline,lineWidth:1))}
   Text("第 \(i+1) 页 · "+p.filter.title+(p.corners.points != NativeScanCorners.full.points ? " · 已设置四角":"")).font(.caption).foregroundStyle(themeMuted)
   Button{editor=p}label:{Label("调整四角与滤镜",systemImage:"crop.rotate")}.buttonStyle(.borderedProminent).tint(themeAction)
   HStack(spacing:6){
    Button{reorder(i,-1)}label:{Label("前移",systemImage:"arrow.left")}.disabled(i==0)
    Button{reorder(i,1)}label:{Label("后移",systemImage:"arrow.right")}.disabled(i==pages.count-1)
    Button(role:.destructive){remove(i)}label:{Label("删除",systemImage:"trash")}
   }.buttonStyle(.bordered)
  }.padding(12).background(themeSurface,in:RoundedRectangle(cornerRadius:18)).disabled(busy)
 }
 var exportRow:some View{
  HStack(spacing:12){
   Button{Task{await makeExport(.jpg)}}label:{Label("导出 JPG",systemImage:"photo")}.buttonStyle(.bordered)
   Button{Task{await makeExport(.pdf)}}label:{Label("导出 PDF",systemImage:"doc.richtext")}.buttonStyle(.borderedProminent).tint(themeAction)
  }.disabled(busy || pages.isEmpty)
 }
 func openCamera()async{
  guard VNDocumentCameraViewController.isSupported else{note="当前设备不支持系统文档相机，请从相册或文件导入图片。";return}
  let auth=AVCaptureDevice.authorizationStatus(for:.video)
  if auth == .denied || auth == .restricted{permissionAlert=true;return}
  if auth == .notDetermined{guard await AVCaptureDevice.requestAccess(for:.video)else{permissionAlert=true;return}}
  camera=true
 }
 func importPhotos(_ items:[PhotosPickerItem])async{
  guard !busy else{photoItems=[];return};busy=true;progress="正在读取相册…";note=""
  defer{busy=false;photoItems=[];progress=""}
  var failed=0
  for item in items.prefix(max(0,NativeScanPipeline.maxPages-pages.count)){
   do{guard let data=try await item.loadTransferable(type:Data.self)else{throw NativeScanFailure.unreadable};try await append(data,detect:true)}
   catch{failed+=1}
  }
  if failed>0{note="有 \(failed) 张图片无法处理，请确认图片格式或文件大小。"}
 }
 func importFiles(_ urls:[URL])async{
  guard !busy else{return};busy=true;progress="正在读取文件…";note=""
  defer{busy=false;progress=""}
  var failed=0
  for url in urls.prefix(max(0,NativeScanPipeline.maxPages-pages.count)){
   let access=url.startAccessingSecurityScopedResource()
   defer{if access{url.stopAccessingSecurityScopedResource()}}
   do{
    let size=(try url.resourceValues(forKeys:[.fileSizeKey])).fileSize ?? 0
    guard size<=NativeScanPipeline.maxBytes else{throw NativeScanFailure.tooLarge}
    let data=try Data(contentsOf:url,options:.mappedIfSafe);try await append(data,detect:true)
   }catch{failed+=1}
  }
  if failed>0{note="有 \(failed) 张图片未能读取或处理。"}
 }
 func add(_ data:[Data],detect:Bool)async{
  guard !busy else{return};busy=true;progress="正在生成扫描页…"
  defer{busy=false;progress=""}
  var failed=0
  for image in data.prefix(max(0,NativeScanPipeline.maxPages-pages.count)){do{try await append(image,detect:detect)}catch{failed+=1}}
  if failed>0{note="有 \(failed) 页处理失败，其余页面已保留。"}
 }
 func append(_ data:Data,detect:Bool)async throws{
  guard pages.count<NativeScanPipeline.maxPages else{return}
  let page=try await Task.detached(priority:.userInitiated){try NativeScanPipeline.makePage(data,detect:detect)}.value
  pages.append(page);selected=page.id
 }
 func apply(_ id:UUID,_ corners:NativeScanCorners,_ filter:NativeScanFilter)async{
  guard !busy,let p=pages.first(where:{$0.id==id}) else{return};busy=true;progress="正在矫正并应用滤镜…";note=""
  defer{busy=false;progress=""}
  do{
   let preview=try await Task.detached(priority:.userInitiated){try NativeScanPipeline.preview(p.original,corners:corners,filter:filter)}.value
   if let i=pages.firstIndex(where:{$0.id==id}){pages[i].corners=corners;pages[i].filter=filter;pages[i].preview=preview}
  }catch{note=error.localizedDescription}
 }
 func reorder(_ i:Int,_ delta:Int){let j=i+delta;guard pages.indices.contains(i),pages.indices.contains(j)else{return};pages.swapAt(i,j)}
 func remove(_ i:Int){guard pages.indices.contains(i)else{return};pages.remove(at:i);selected=pages.isEmpty ? nil:pages[min(i,pages.count-1)].id}
 func makeExport(_ kind:NativeScanExportKind)async{
  guard !busy,!pages.isEmpty else{return};busy=true;progress="正在本地导出…";note=""
  defer{busy=false;progress=""}
  cleanupExport()
  do{let snapshot=pages;let result=try await Task.detached(priority:.userInitiated){try NativeScanPipeline.export(snapshot,kind:kind)}.value;exportDirectory=result.directory;exported=result}
  catch{note=error.localizedDescription}
 }
 func cleanupExport(){if let directory=exportDirectory{try? FileManager.default.removeItem(at:directory)};exportDirectory=nil}
}

private struct NativeScanEditor:View{
 let page:NativeScanPage;let completion:(NativeScanCorners,NativeScanFilter)->Void
 @Environment(\.dismiss) private var dismiss
 @State private var corners:NativeScanCorners;@State private var filter:NativeScanFilter
 @State private var busy=false;@State private var note=""
 @State private var preview:Data;@State private var viewCorrected=false
 init(page:NativeScanPage,completion:@escaping(NativeScanCorners,NativeScanFilter)->Void){self.page=page;self.completion=completion;_corners=State(initialValue:page.corners);_filter=State(initialValue:page.filter);_preview=State(initialValue:page.preview)}
 var body:some View{
  NavigationStack{
   ScrollView{VStack(spacing:14){
    Text("拖动四个圆点对齐文档四角，保存后自动矫正透视。").font(.footnote).foregroundStyle(themeMuted)
    if viewCorrected{
     if let image=UIImage(data:preview){Image(uiImage:image).resizable().scaledToFit().frame(maxHeight:400)}
    }else if let image=UIImage(data:page.original){cropEditor(image)}
    HStack{
     Button("自动找边"){Task{await detect()}}.buttonStyle(.bordered)
     Button("恢复整张"){corners = .full;viewCorrected=false;note=""}.buttonStyle(.bordered)
     Button(viewCorrected ? "编辑四角":"查看矫正效果"){if viewCorrected{viewCorrected=false}else{Task{await showPreview()}}}.buttonStyle(.bordered)
    }.disabled(busy)
    Picker("滤镜",selection:$filter){ForEach(NativeScanFilter.allCases){mode in Text(mode.title).tag(mode)}}.pickerStyle(.segmented).disabled(busy).onChange(of:filter){_,_ in if viewCorrected{Task{await showPreview()}}}
    if busy{ProgressView("正在处理…")}
    if !corners.valid{Text("请让四个角围成不交叉、面积足够的四边形。").font(.caption).foregroundStyle(themeDanger)}
    if !note.isEmpty{Text(note).font(.caption).foregroundStyle(themeMuted)}
   }.padding(15)}.tongThemeScreen().navigationTitle("扫描页编辑").navigationBarTitleDisplayMode(.inline)
    .toolbar{ToolbarItem(placement:.cancellationAction){Button("取消"){dismiss()}};ToolbarItem(placement:.confirmationAction){Button("保存"){completion(corners,filter)}.disabled(busy || !corners.valid)}}
  }
 }
 func cropEditor(_ image:UIImage)->some View{
  GeometryReader{g in
   let aspect=image.size.width/image.size.height
   let w=min(g.size.width,g.size.height*aspect),h=w/aspect
   let rect=CGRect(x:(g.size.width-w)/2,y:(g.size.height-h)/2,width:w,height:h)
   ZStack{
    Color.black.opacity(0.04)
    Image(uiImage:image).resizable().frame(width:w,height:h).position(x:rect.midX,y:rect.midY)
    Path{p in if let first=corners.points.first{p.move(to:point(first,rect));for v in corners.points.dropFirst(){p.addLine(to:point(v,rect))};p.closeSubpath()}}.fill(plum.opacity(0.10))
    Path{p in if let first=corners.points.first{p.move(to:point(first,rect));for v in corners.points.dropFirst(){p.addLine(to:point(v,rect))};p.closeSubpath()}}.stroke(corners.valid ? plum:themeDanger,lineWidth:2)
    ForEach(0..<4,id:\.self){i in
     Circle().fill(.white).overlay(Circle().stroke(plum,lineWidth:3)).frame(width:29,height:29).position(point(corners.points[i],rect))
      .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("scanCrop")).onChanged{v in guard w>0,h>0 else{return};corners.set(i,CGPoint(x:(v.location.x-rect.minX)/w,y:(v.location.y-rect.minY)/h))})
      .accessibilityLabel(["左上角","右上角","右下角","左下角"][i])
      .accessibilityAdjustableAction{direction in let p=corners.points[i];let delta:CGFloat=direction == .increment ? 0.02:-0.02;corners.set(i,CGPoint(x:p.x+delta,y:p.y+delta))}
    }
   }.coordinateSpace(name:"scanCrop")
  }.frame(height:380).clipShape(RoundedRectangle(cornerRadius:12))
 }
 func point(_ p:CGPoint,_ rect:CGRect)->CGPoint{CGPoint(x:rect.minX+p.x*rect.width,y:rect.minY+p.y*rect.height)}
 func detect()async{
  guard !busy else{return};busy=true;defer{busy=false};let data=page.original
  let result=await Task.detached(priority:.userInitiated){NativeScanPipeline.detectCorners(data)}.value
  if let result{corners=result;viewCorrected=false;note="已重新找到文档边缘。"}else{note="没有找到可靠文档边缘，请手动调整四角。"}
 }
 func showPreview()async{
  guard !busy else{return};busy=true;defer{busy=false}
  let data=page.original,crop=corners,mode=filter
  do{preview=try await Task.detached(priority:.userInitiated){try NativeScanPipeline.preview(data,corners:crop,filter:mode)}.value;viewCorrected=true;note=""}catch{note=error.localizedDescription}
 }
}

private struct NativeScanCamera:UIViewControllerRepresentable{
 let maxPages:Int;let completion:([Data],String?)->Void
 func makeUIViewController(context:Context)->VNDocumentCameraViewController{let vc=VNDocumentCameraViewController();vc.delegate=context.coordinator;return vc}
 func updateUIViewController(_ uiViewController:VNDocumentCameraViewController,context:Context){}
 func makeCoordinator()->Coordinator{Coordinator(maxPages:maxPages,completion:completion)}
 final class Coordinator:NSObject,VNDocumentCameraViewControllerDelegate{
  let maxPages:Int;let completion:([Data],String?)->Void
  init(maxPages:Int,completion:@escaping([Data],String?)->Void){self.maxPages=maxPages;self.completion=completion}
  func documentCameraViewControllerDidCancel(_ controller:VNDocumentCameraViewController){completion([],nil)}
  func documentCameraViewController(_ controller:VNDocumentCameraViewController,didFailWithError error:Error){completion([],"拍照扫描失败："+error.localizedDescription)}
  func documentCameraViewController(_ controller:VNDocumentCameraViewController,didFinishWith scan:VNDocumentCameraScan){
   var data=[Data]();var failed=0
   for i in 0..<min(scan.pageCount,maxPages){
    autoreleasepool{do{data.append(try NativeScanPipeline.normalizedJPEG(scan.imageOfPage(at:i)))}catch{failed+=1}}
   }
   let skipped=scan.pageCount-data.count
   completion(data,skipped>0 ? "有 \(skipped) 页超出页数限制或未能读取。":nil)
  }
 }
}
private struct NativeScanActivity:UIViewControllerRepresentable{
 let files:[URL]
 func makeUIViewController(context:Context)->UIActivityViewController{UIActivityViewController(activityItems:files,applicationActivities:nil)}
 func updateUIViewController(_ uiViewController:UIActivityViewController,context:Context){}
}
