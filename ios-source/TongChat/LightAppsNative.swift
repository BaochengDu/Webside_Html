// Native light apps: official JSON metadata only, not arbitrary HTML or executable code.
// Add this module to TongChat.swift (or include it in the target with SwiftUI,
// Foundation and UniformTypeIdentifiers imports).
import SwiftUI
import Foundation
import UniformTypeIdentifiers

private struct LightAppBlock {
    let type: String
    let content: [String:Any]
    func text(_ field:String, max:Int=160)->String {
        String((content[field] as? String ?? "").prefix(max))
    }
    var items:[Any] {content["items"] as? [Any] ?? []}
    var searchable:Bool {content["search"] as? Bool == true}
}
private struct LightAppRow: Identifiable {
    let id:String
    let title:String
    let description:String
    let icon:String
    let blocks:[LightAppBlock]
    let nativeSince:Int?
    var symbol:String {["album":"photo.on.rectangle","list":"list.bullet.rectangle","blocks":"square.grid.2x2"][icon] ?? "square.grid.2x2"}
}
private enum LightAppCatalog {
    static let cacheKey="light-apps/official-catalog-v1"
    static let maxBytes=256*1024
    static let nativeDuplicates:Set<String>=["online-games"]
    static let blockTypes:Set<String>=["intro","section","notice","list","choices","fields","checklist","progress","detail","file"]
    static let bundled=Data("""
    {"schema":1,"features":[{"id":"site-album","icon":"album","title":"站点相册","description":"浏览本站公开的照片、截图和壁纸。","path":"/android-feature-trials/site-album.html","nativeSince":null},{"id":"online-games","icon":"blocks","title":"联机小游戏","description":"玩五子棋、斗地主等六款游戏，支持好友约局和在线匹配。","path":"/android-feature-trials/online-games.html","nativeSince":70}]}
    """.utf8)
    static func integer(_ value:Any?) -> Int? {
        guard let n=value as? NSNumber, String(cString:n.objCType) != "c",
              n.doubleValue.isFinite, n.doubleValue.rounded(.towardZero)==n.doubleValue,
              n.doubleValue>=0,n.doubleValue<=2147483647 else{return nil}
        return n.intValue
    }
    static func parse(_ data:Data)->[LightAppRow]? {
        guard data.count<=maxBytes,
              let root=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],
              integer(root["schema"])==1, let features=root["features"] as? [Any],features.count<=80 else {return nil}
        var result:[LightAppRow]=[],seen=Set<String>()
        for raw in features {
            guard let row=raw as? [String:Any],let id=row["id"] as? String,
                  id.range(of:"^[a-z][a-z0-9-]{0,47}$",options:.regularExpression) != nil,
                  !seen.contains(id), row["path"] as? String == "/android-feature-trials/"+id+".html",
                  let title=row["title"] as? String,!title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,title.utf16.count<=35,
                  let desc=row["description"] as? String,desc.utf16.count<=110,
                  let since=row["nativeSince"], (since is NSNull || (integer(since) ?? 0)>0) else{continue}
            seen.insert(id)
            // nativeSince is an Android build number, never compare it with the iOS build.
            // Remove only known duplicate native destinations. Site album remains a native row here.
            if nativeDuplicates.contains(id){continue}
            var blocks:[LightAppBlock]=[]
            if let rawBlocks=row["blocks"] as? [Any],(1...24).contains(rawBlocks.count) {
                let parsed=rawBlocks.compactMap { value -> LightAppBlock? in
                    guard let b=value as? [String:Any],let type=b["type"] as? String,blockTypes.contains(type) else{return nil}
                    return LightAppBlock(type:type,content:b)
                }
                if parsed.count==rawBlocks.count {blocks=parsed}
            }
            // Do not install, open arbitrary HTML paths or advertise an unfinished feature.
            guard id=="site-album" || !blocks.isEmpty else{continue}
            result.append(.init(id:id,title:title,description:desc,icon:row["icon"] as? String ?? "blocks",blocks:blocks,nativeSince:integer(since)))
        }
        return result
    }
}
private final class LightAppNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void){completionHandler(nil)}
}
struct LightAppsNativeView:View {
    @ObservedObject var store:Store
    @State private var rows:[LightAppRow]=LightAppCatalog.parse(LightAppCatalog.bundled) ?? []
    @State private var loading=false
    @State private var loaded=false
    @State private var note=""
    var body:some View {
        List {
            Section {
                Text("轻应用").font(.title2.bold()).foregroundStyle(themeInk)
                Text("发现可在当前版本使用的小工具。已内置的联机小游戏仍在休闲区。").font(.footnote).foregroundStyle(.secondary)
            }
            Section("可用轻应用") {
                ForEach(rows) {row in
                    NavigationLink {
                        if row.id=="site-album" {AlbumNativeView(store:store)}
                        else {LightAppComponentPage(row:row)}
                    } label:{
                        HStack(spacing:12) {
                            Image(systemName:row.symbol).font(.title2).foregroundStyle(themeAction).frame(width:44,height:44).background(themeLavender,in:RoundedRectangle(cornerRadius:12))
                            VStack(alignment:.leading,spacing:4) {
                                Text(row.title).font(.headline).foregroundStyle(themeInk)
                                Text(row.description).font(.caption).foregroundStyle(.secondary)
                            }
                        }.padding(.vertical,5)
                    }
                }
                if rows.isEmpty && !loading {ContentUnavailableView("暂无额外轻应用",systemImage:"square.grid.2x2",description:Text("当前版本没有可直接使用的轻应用。"))}
                if loading {ProgressView("正在查看可用工具…")}
                if !note.isEmpty {Text(note).font(.footnote).foregroundStyle(.secondary)}
            }
        }.tongThemeList().navigationTitle("轻应用").navigationBarTitleDisplayMode(.inline)
            .task {if !loaded {await load()}}
            .refreshable {await load()}
    }
    private func load() async {
        guard !loading else{return}
        loading=true;defer{loading=false;loaded=true}
        let scope=store.scope
        if let cached=DiskCache.data(scope,LightAppCatalog.cacheKey,persistent:true),let old=LightAppCatalog.parse(cached){rows=old}
        do {
            guard let endpoint=URL(string:TongAPI.site+"/android-feature-trials/catalog.json"),endpoint.scheme=="https" else{throw URLError(.badURL)}
            let cfg=URLSessionConfiguration.ephemeral
            cfg.httpShouldSetCookies=false;cfg.httpCookieStorage=nil;cfg.urlCredentialStorage=nil
            cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
            cfg.timeoutIntervalForRequest=5;cfg.timeoutIntervalForResource=8
            let session=URLSession(configuration:cfg,delegate:LightAppNoRedirect(),delegateQueue:nil)
            defer{session.invalidateAndCancel()}
            var req=URLRequest(url:endpoint);req.setValue("application/json",forHTTPHeaderField:"Accept")
            let (bytes,response)=try await session.bytes(for:req)
            guard let http=response as? HTTPURLResponse,http.statusCode==200,http.url==endpoint,
                  http.mimeType=="application/json",http.expectedContentLength<=Int64(LightAppCatalog.maxBytes) else{throw URLError(.badServerResponse)}
            var data=Data()
            for try await byte in bytes {
                guard data.count<LightAppCatalog.maxBytes else {throw URLError(.dataLengthExceedsMaximum)}
                data.append(byte)
            }
            guard let validated=LightAppCatalog.parse(data) else {throw URLError(.cannotParseResponse)}
            guard store.scope==scope else{return}
            DiskCache.write(data,scope,LightAppCatalog.cacheKey,persistent:true)
            rows=validated;note=""
        } catch {
            if store.scope==scope {note="暂时无法同步轻应用目录，已显示上次目录或内置目录。"}
        }
    }
}
private struct LightAppComponentPage:View {
    let row:LightAppRow
    var body:some View {
        List {
            Section {Text(row.title).font(.title2.bold()).foregroundStyle(themeInk);Text(row.description);Text("以下内容仅在本机交互，不提交表单、不上传文件。").font(.caption).foregroundStyle(.secondary)}
            ForEach(Array(row.blocks.enumerated()),id:\.offset){_,block in
                LightAppBlockView(block:block)
            }
        }.tongThemeList().navigationTitle(row.title).navigationBarTitleDisplayMode(.inline)
    }
}
private struct LightAppBlockView:View {
    let block:LightAppBlock
    @State private var search=""
    @State private var selected=0
    @State private var checked:Set<Int>=[]
    @State private var inputs:[Int:String]=[:]
    @State private var dates:[Int:Date]=[:]
    @State private var details=false
    @State private var pickFile=false
    @State private var fileName=""
    private var title:String{block.text("title",max:48)}
    private var copy:String{block.text("text")}
    private var kinds:[UTType] {
        switch block.text("kind"){case "image":return [.image];case "audio":return [.audio];case "video":return [.movie];case "pdf":return [.pdf];default:return [.item]}
    }
    private var noticeColor:Color {
        switch block.text("tone"){case "success":return themeSuccess;case "warning":return themeWarning;case "error":return themeDanger;default:return themeMuted}
    }
    var body:some View {
        Section {
            switch block.type {
            case "intro","section": Text(copy).font(.body)
            case "notice": Text(copy).foregroundStyle(noticeColor)
            case "list":
                if block.searchable {TextField("搜索",text:$search).onChange(of:search){_,v in if v.count>80 {search=String(v.prefix(80))}}}
                let items=Array(block.items.prefix(40)).compactMap{$0 as? [String:Any]}.map{(String(($0["label"] as? String ?? "").prefix(60)),String(($0["text"] as? String ?? "").prefix(160)))}.filter{search.isEmpty || ($0.0+" "+$0.1).localizedCaseInsensitiveContains(search)}
                ForEach(Array(items.enumerated()),id:\.offset){_,row in VStack(alignment:.leading,spacing:4){Text(row.0).font(.headline);Text(row.1).font(.subheadline).foregroundStyle(.secondary)}}
                if items.isEmpty {Text("没有符合条件的项目。").foregroundStyle(.secondary)}
            case "choices":
                ForEach(Array(block.items.prefix(12).enumerated()),id:\.offset){i,value in
                    if let value=value as? String,!value.isEmpty {
                        Button {selected=i} label:{HStack{Text(String(value.prefix(32))).foregroundStyle(themeInk);Spacer();if selected==i{Image(systemName:"checkmark.circle.fill").foregroundStyle(themeAction)}}}
                    }
                }
            case "fields":
                ForEach(Array(block.items.prefix(10).enumerated()),id:\.offset){i,value in
                    if let f=value as? [String:Any] {field(f,i)}
                }
            case "checklist":
                ForEach(Array(block.items.prefix(16).enumerated()),id:\.offset){i,value in
                    if let s=value as? String {Toggle(String(s.prefix(60)),isOn:Binding(get:{checked.contains(i)},set:{if $0{checked.insert(i)}else{checked.remove(i)}}))}
                }
            case "progress":
                if let n=block.content["value"] as? NSNumber,n.doubleValue.isFinite {ProgressView(value:max(0,min(100,n.doubleValue)),total:100).accessibilityLabel(title.isEmpty ? "进度":title)}
                else {ProgressView().accessibilityLabel(title.isEmpty ? "进度":title)}
                if !copy.isEmpty {Text(copy)}
            case "detail":
                if !copy.isEmpty {Text(copy)}
                let button=block.text("button",max:16)
                Button(button.isEmpty ? "查看详情":button){details=true}
                    .alert(title.isEmpty ? "详情":title,isPresented:$details){Button("关闭",role:.cancel){}}message:{Text(block.text("body",max:500))}
            case "file":
                Button(block.text("label",max:48).isEmpty ? "选择文件":block.text("label",max:48)){pickFile=true}
                Text(fileName.isEmpty ? "尚未选择文件。":fileName).font(.footnote).foregroundStyle(.secondary)
                Text("仅显示文件名称，不读取或上传文件内容。").font(.caption).foregroundStyle(.secondary)
                    .fileImporter(isPresented:$pickFile,allowedContentTypes:kinds){result in
                        if case .success(let url)=result {fileName=String(url.lastPathComponent.prefix(160))}
                    }
            default: EmptyView()
            }
        } header: {if !title.isEmpty {Text(title)}}
    }
    @ViewBuilder private func field(_ f:[String:Any],_ i:Int)->some View {
        let label=String((f["label"] as? String ?? "").prefix(48))
        let placeholder=String((f["placeholder"] as? String ?? "").prefix(80))
        let kind=f["kind"] as? String ?? "text"
        if kind=="date" || kind=="time" {
            DatePicker(label,selection:Binding(get:{dates[i] ?? Date()},set:{dates[i]=$0}),displayedComponents:kind=="date" ? .date:.hourAndMinute)
        } else {
            VStack(alignment:.leading,spacing:4) {
                if !label.isEmpty{Text(label).font(.caption).foregroundStyle(.secondary)}
                TextField(placeholder.isEmpty ? label:placeholder,text:Binding(get:{inputs[i] ?? ""},set:{inputs[i]=String($0.prefix(120))})).keyboardType(kind=="number" ? .decimalPad:.default)
            }
        }
    }
}
