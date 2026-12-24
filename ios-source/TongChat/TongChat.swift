import SwiftUI
import Security
import PhotosUI
import UIKit
import PDFKit
import UniformTypeIdentifiers
import CryptoKit
import TongASR
import AVFoundation

struct Account: Codable { let username: String; let nickname: String; let role: String?; let balance_cents: Int?; let member: Bool?; let permanent_member: Bool?; let history:[CoinEntry]?; let balance_quanta:String?; let wallet_history:[PreciseCoinEntry]? }
struct ChatThread: Codable, Identifiable, Hashable {
    let id: String; let username: String; let nickname: String?
    let status: String?; let direction: String?; let updated_at: String?; let unread: Int?; let can_send: Bool?; let blocked_by_me: Bool?; let online: Bool?
    var name: String { nickname?.isEmpty == false ? nickname! : username }
    var subtitle: String { blocked_by_me == true ? "已屏蔽" : status == "pending" ? (direction == "incoming" ? "收到聊天请求" : "等待对方同意") : online == true ? "在线" : "@" + username }
}
struct Message: Codable, Identifiable { let id: String; let body: String; let mine: Bool; let created_at: String; let reply_preview: String?; let recalled_at: String?; let edited_at: String?; let reply_to_id:String?;let kind:String? }
struct MessageChange:Codable{let id:String;let body:String?;let reply_preview:String?;let recalled_at:String?;let edited_at:String?}
struct Inbox: Codable { let items: [ChatThread]; let has_more: Bool? }
struct ThreadPage: Codable { let thread: ChatThread; let messages: [Message]; let has_more: Bool?;let changes:[MessageChange]? }
struct Contact: Codable, Identifiable { var id: String { username }; let username: String; let nickname: String; let thread_id: String }
struct Contacts: Codable { let items: [Contact]; let has_more: Bool? }
struct Refresh: Codable { let refresh_token: String }
struct AuthResponse: Codable { let access_token: String; let refresh_token: String }
struct Config: Codable { let host: String; let key: String }
struct ActionResult: Codable { let id: String?; let message: Message? }
struct ServerError: Codable { let error: String? }
struct APIError: LocalizedError {
    let code: Int; let detail: String
    var errorDescription: String? { detail }
}
enum TokenVault {
    static let service = "com.duyuetong.tongchat.session"
    static var query: [String: Any] { [kSecClass as String:kSecClassGenericPassword, kSecAttrService as String:service, kSecAttrAccount as String:"refresh"] }
    static func load() -> String? {
        var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?; guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func save(_ token: String) throws {
        let value = Data(token.utf8)
        let code = SecItemUpdate(query as CFDictionary, [kSecValueData as String:value] as CFDictionary)
        if code == errSecItemNotFound {
            var q = query; q[kSecValueData as String] = value; q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw APIError(code: 0, detail:"无法安全保存登录状态。") }
        } else if code != errSecSuccess { throw APIError(code:0, detail:"无法安全保存登录状态。") }
    }
    static func clear() { SecItemDelete(query as CFDictionary) }
}
enum DiskCache {
    static func hash(_ value:String)->String{SHA256.hash(data:Data(value.utf8)).map{String(format:"%02x",$0)}.joined()}
    static func location(_ scope:String,_ key:String,persistent:Bool=false)->URL?{guard !scope.isEmpty else{return nil};let fm=FileManager.default;let base=persistent ? FileManager.SearchPathDirectory.applicationSupportDirectory:.cachesDirectory;guard let root=fm.urls(for:base,in:.userDomainMask).first else{return nil};let folder=root.appendingPathComponent("TongChat",isDirectory:true).appendingPathComponent(hash(scope.lowercased()),isDirectory:true);try? fm.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.completeUntilFirstUserAuthentication]);return folder.appendingPathComponent(hash(key)+".data")}
    static func data(_ scope:String,_ key:String,persistent:Bool=false)->Data?{guard let file=location(scope,key,persistent:persistent)else{return nil};return try? Data(contentsOf:file)}
    static func read<T:Decodable>(_ type:T.Type,_ scope:String,_ key:String,persistent:Bool=false)->T?{guard let bytes=data(scope,key,persistent:persistent) else{return nil};return try? JSONDecoder().decode(type,from:bytes)}
    static func write(_ data:Data,_ scope:String,_ key:String,persistent:Bool=false){guard let file=location(scope,key,persistent:persistent)else{return};try? data.write(to:file,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication]);if persistent{var path=file;var v=URLResourceValues();v.isExcludedFromBackup=true;try? path.setResourceValues(v)}}
    static func save<T:Encodable>(_ value:T,_ scope:String,_ key:String,persistent:Bool=false){if let bytes=try? JSONEncoder().encode(value){write(bytes,scope,key,persistent:persistent)}}
    static func remove(_ scope:String,_ key:String,persistent:Bool=false){if let file=location(scope,key,persistent:persistent){try? FileManager.default.removeItem(at:file)}}
}
@MainActor final class TongAPI {
    static let site = "https://duyuetong.com"
    private var session: URLSession = TongAPI.newSession()
    private var refreshToken: String?
    private var renewedAt = Date.distantPast
    private var renewTask: Task<Void, Error>?
    private var config: Config?
    var cacheScope = ""
    static func newSession() -> URLSession {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpShouldSetCookies = true
        cfg.timeoutIntervalForRequest = 18
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }
    func raw(_ url: String, method: String = "GET", body: [String: Any]? = nil, headers: [String:String] = [:]) async throws -> Data {
        guard let endpoint = URL(string:url), endpoint.scheme == "https" else { throw APIError(code:0,detail:"服务器地址无效。") }
        var req = URLRequest(url:endpoint); req.httpMethod = method
        if endpoint.host == "duyuetong.com" { req.setValue(Self.site, forHTTPHeaderField:"Origin") }
        for (k,v) in headers { req.setValue(v, forHTTPHeaderField:k) }
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject:body); req.setValue("application/json", forHTTPHeaderField:"Content-Type") }
        let (data, resp) = try await session.data(for:req)
        guard let http = resp as? HTTPURLResponse else { throw APIError(code:0,detail:"服务器暂时无法连接。") }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ServerError.self,from:data))?.error
            throw APIError(code:http.statusCode,detail:message ?? "请求失败（\(http.statusCode)），请稍后重试。")
        }
        return data
    }
    // Insert inside TongAPI, alongside raw(), to share its existing authenticated URLSession.
    // This endpoint accepts audio bytes or JSON; never send a provider key or file name.
    func subtitleRequest(path:String,id:String,quote:String?,json:[String:Any]?,binary:Data?,timeout:Double)async throws->Data {
        guard let components=URLComponents(string:path),
              ["/api/subtitle-baidu","/api/subtitle-translate"].contains(components.path),
              components.scheme==nil,components.host==nil,
              let endpoint=URL(string:Self.site+path),endpoint.scheme=="https",endpoint.host=="duyuetong.com",
              UUID(uuidString:id) != nil,
              (json == nil) != (binary == nil) else{throw APIError(code:0,detail:"无效字幕任务。")}
        if Date().timeIntervalSince(renewedAt)>3000{try await renew()}
        let scope=cacheScope
        func request()async throws->Data {
            guard scope==cacheScope,!scope.isEmpty else{throw APIError(code:401,detail:"请重新登录。")}
            var req=URLRequest(url:endpoint)
            req.httpMethod="POST";req.timeoutInterval=timeout;req.cachePolicy = .reloadIgnoringLocalCacheData
            req.setValue(Self.site,forHTTPHeaderField:"Origin")
            req.setValue(id,forHTTPHeaderField:"X-Bowen-Request")
            if let quote{req.setValue(quote,forHTTPHeaderField:"X-Bowen-Quote")}
            if let binary{req.httpBody=binary;req.setValue("application/octet-stream",forHTTPHeaderField:"Content-Type")}
            else if let json{req.httpBody=try JSONSerialization.data(withJSONObject:json);req.setValue("application/json",forHTTPHeaderField:"Content-Type")}
            let (data,response)=try await session.data(for:req,delegate:SubtitleNoRedirect())
            guard scope==cacheScope else{throw APIError(code:401,detail:"账号已改变。")}
            guard let http=response as? HTTPURLResponse,http.url?.host=="duyuetong.com",http.url?.scheme=="https" else{throw APIError(code:0,detail:"字幕服务地址不正确。")}
            guard (200...299).contains(http.statusCode) else{
                let detail=(try? JSONDecoder().decode(ServerError.self,from:data))?.error
                throw APIError(code:http.statusCode,detail:detail ?? "字幕服务暂时不可用（\(http.statusCode)）。")
            }
            return data
        }
        do{return try await request()}
        catch let e as APIError where e.code==401 && scope==cacheScope{
            try await renew();return try await request()
        }
    }
    func decoded<T:Decodable>(_ type:T.Type,_ data:Data) throws -> T { try JSONDecoder().decode(type,from:data) }
    func authConfig() async throws -> Config {
        if let config { return config }
        let d = try await raw(Self.site+"/api/account-config")
        let c = try decoded(Config.self,d)
        guard let url = URL(string:c.host),url.scheme == "https",url.host?.hasSuffix(".supabase.co") == true else { throw APIError(code:0,detail:"账号服务配置无效。") }
        config = c; return c
    }
    func install(_ auth:AuthResponse) async throws {
        try TokenVault.save(auth.refresh_token); refreshToken = auth.refresh_token
        _ = try await raw(Self.site+"/api/cloud-session",method:"POST",body:["refresh_token":auth.refresh_token],headers:["Authorization":"Bearer "+auth.access_token])
        renewedAt = Date()
    }
    func signIn(identity:String,password:String,email:Bool) async throws {
        if email {
            let c = try await authConfig()
            let d = try await raw(c.host+"/auth/v1/token?grant_type=password",method:"POST",body:["email":identity,"password":password],headers:["apikey":c.key])
            try await install(decoded(AuthResponse.self,d))
        } else {
            let d = try await raw(Self.site+"/api/account-login",method:"POST",body:["username":identity,"password":password],headers:["x-bowen-native-session":"1"])
            let r = try decoded(Refresh.self,d)
            try TokenVault.save(r.refresh_token); refreshToken = r.refresh_token; renewedAt = Date()
        }
    }
    func restore() async throws -> Bool {
        guard let token = TokenVault.load() else { return false }
        refreshToken = token; try await renew(); return true
    }
    func renew() async throws {
        if let renewTask { try await renewTask.value; return }
        guard let token = refreshToken else { throw APIError(code:401,detail:"请重新登录。") }
        let task = Task { @MainActor in
            let c = try await self.authConfig()
            let data = try await self.raw(c.host+"/auth/v1/token?grant_type=refresh_token",method:"POST",body:["refresh_token":token],headers:["apikey":c.key])
            try await self.install(self.decoded(AuthResponse.self,data))
        }
        renewTask = task; defer { renewTask = nil }; try await task.value
    }
    func call<T:Decodable>(_ type:T.Type,_ path:String, method:String = "GET", body:[String:Any]? = nil,cacheKey:String?=nil) async throws -> T {
        let scope=cacheScope
        if Date().timeIntervalSince(renewedAt) > 3000 { try await renew() }
        func request()async throws->T{let data=try await raw(Self.site+path,method:method,body:body);let decoded=try self.decoded(type,data);if let key=cacheKey,scope==cacheScope{DiskCache.write(data,scope,key,persistent: key=="inbox" || key=="contacts")};return decoded}
        do { return try await request() }
        catch let e as APIError where e.code == 401 {
            try await renew();return try await request()
        }
    }
    func account() async throws -> Account { try await call(Account.self,"/api/cloud-session",method:"PUT",body:["action":"bowen_account","args":[:]]) }
    func inbox() async throws -> Inbox { try await call(Inbox.self,"/api/direct-messages",cacheKey:"inbox") }
    func thread(_ id:String,before:Message?=nil) async throws -> ThreadPage {var c=URLComponents();c.path="/api/direct-messages";c.queryItems=[.init(name:"thread",value:id)]+(before.map{[URLQueryItem(name:"before",value:$0.created_at),URLQueryItem(name:"prior",value:$0.id)]} ?? []);return try await call(ThreadPage.self,c.string ?? "/api/direct-messages?thread="+id,cacheKey:before==nil ? "thread/"+id:nil)}
    func contacts() async throws -> Contacts { try await call(Contacts.self,"/api/social-profile?network=1&view=friends",cacheKey:"contacts") }
    func dm(_ body:[String:Any]) async throws -> ActionResult { try await call(ActionResult.self,"/api/direct-messages",method:"POST",body:body) }
    func logout() async {
        _ = try? await raw(Self.site+"/api/cloud-session",method:"DELETE")
        renewTask?.cancel(); renewTask=nil; refreshToken=nil; cacheScope=""; renewedAt = .distantPast; TokenVault.clear(); session.invalidateAndCancel(); session=Self.newSession()
    }
}
@MainActor final class Store: ObservableObject {
    @Published var account: Account?
    @Published var threads:[ChatThread] = []
    @Published var contacts:[Contact] = []
    @Published var busy = false
    @Published var started = false
    @Published var error = ""
    @Published var tab = 0
    @Published var avatarRevision = 0
    @Published var selectedID: String?
    let api = TongAPI()
    private var aiStates:[String:AIChatState]=[:]
    var scope:String{account?.username ?? ""}
    func aiState(_ avatar:Bool)->AIChatState{let key=scope+"/"+(avatar ? "avatar":"helper");if let model=aiStates[key]{return model};let model=AIChatState(scope:scope,avatar:avatar);aiStates[key]=model;return model}
    func rememberAccount(_ a:Account){account=a;api.cacheScope=a.username;UserDefaults.standard.set(a.username,forKey:"tongchat.lastAccount");DiskCache.save(a,a.username,"account",persistent:true);if let inbox=DiskCache.read(Inbox.self,a.username,"inbox",persistent:true) ?? DiskCache.read(Inbox.self,a.username,"inbox"){threads=inbox.items};if let friends=DiskCache.read(Contacts.self,a.username,"contacts",persistent:true) ?? DiskCache.read(Contacts.self,a.username,"contacts"){contacts=friends.items}}
    func cached<T:Decodable>(_ type:T.Type,_ key:String)->T?{DiskCache.read(type,scope,key)}
    func durable<T:Decodable>(_ type:T.Type,_ key:String)->T?{DiskCache.read(type,scope,key,persistent:true) ?? cached(type,key)}
    func restore() async {
        guard !started else { return }; started=true;busy=true;defer{busy=false}
        guard TokenVault.load() != nil else{UserDefaults.standard.removeObject(forKey:"tongchat.lastAccount");return}
        if let saved=UserDefaults.standard.string(forKey:"tongchat.lastAccount"),let cached=DiskCache.read(Account.self,saved,"account",persistent:true) ?? DiskCache.read(Account.self,saved,"account"){rememberAccount(cached)}
        do { if try await api.restore() {let a=try await api.account();if account?.username != a.username{threads=[];contacts=[];selectedID=nil};rememberAccount(a);await refresh()} }
        catch { if let e=error as? APIError,[400,401,403].contains(e.code){await logout();self.error="登录已失效，请重新登录。"}else {self.error="暂未联网同步，显示上次缓存。"} }
    }
    func login(_ name:String,_ password:String,_ email:Bool) async {
        guard !busy else {return}; busy=true;error="";defer{busy=false}
        do { try await api.signIn(identity:name,password:password,email:email);rememberAccount(try await api.account());await refresh() }
        catch { self.error=error.localizedDescription;await api.logout() }
    }
    func refresh() async {
        guard account != nil else {return};let original=scope
        do { let list = try await api.inbox(); guard scope==original else{return};threads=list.items;error="" }
        catch { if scope==original{self.error="暂未同步，可继续查看缓存。"} }
        do { let list=try await api.contacts();guard scope==original else{return};contacts=list.items } catch {if scope==original{self.error="暂未同步，可继续查看缓存。"}}
    }
    func logout() async { await api.logout();UserDefaults.standard.removeObject(forKey:"tongchat.lastAccount");account=nil;threads=[];contacts=[];selectedID=nil;tab=0;error="";aiStates.removeAll() }

}
// Shared native palette. Dynamic UIColor keeps the same design language in
// system light and dark mode without reducing text contrast or altering status colors.
private func brandUIColor(_ hex:UInt32)->UIColor {
    UIColor(red:CGFloat((hex >> 16) & 255)/255,green:CGFloat((hex >> 8) & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1)
}
private func brandColor(_ light:UInt32,_ dark:UInt32)->Color {
    let day=brandUIColor(light), night=brandUIColor(dark)
    return Color(uiColor:UIColor { traits in traits.userInterfaceStyle == .dark ? night:day })
}
let themeRose=brandColor(0xFFF5FC,0x34243C)
let themeLavender=brandColor(0xF2EAFE,0x2E2843)
let themeSky=brandColor(0xE2ECFF,0x24334B)
let themeSurface=brandColor(0xFFFBFF,0x3A2D49)
let themeInk=brandColor(0x30213E,0xF7ECFF)
let themeMuted=brandColor(0x6B557A,0xCFBFD9)
let themeOutline=brandColor(0xDEC9F3,0x6C5889)
let themeAction=brandColor(0x7550B8,0x7550B8)
let themeActionDeep=brandColor(0x613AA8,0x613AA8)
let themeOrchid=brandColor(0xA35CE0,0xD6B3F9)
let themePink=brandColor(0x9B4686,0xF1ADD9)
let themeBlue=brandColor(0x436AAB,0xA9CCFF)
let themeBubbleMine=brandColor(0xF5DDF5,0x533657)
let themeBubbleOther=brandColor(0xE2ECFF,0x34435E)
let themeCredit=brandColor(0xFFF0CF,0x564124)
let themeWarning=brandColor(0x98520D,0xFFD098)
let themeDanger=brandColor(0xA52E53,0xFF9EB6)
let themeSuccess=brandColor(0x276A50,0xA0E5C0)
let themeCardPicked=Color(uiColor:brandUIColor(0xF5DDF5))
let themeCardBorder=Color(uiColor:brandUIColor(0xA35CE0))
// Gold remains reserved for game victories, landlord badges and monetary meaning.
let gold=Color(red:1,green:0.82,blue:0.36)
let plum=brandColor(0x7550B8,0xD7BAFF)
let paper=themeLavender
var themeCanvas:LinearGradient{LinearGradient(colors:[themeRose,themeLavender,themeSky],startPoint:.topLeading,endPoint:.bottomTrailing)}
var themeButton:LinearGradient{LinearGradient(colors:[themeAction,themeActionDeep],startPoint:.topLeading,endPoint:.bottomTrailing)}
extension View{
    func tongThemeScreen()->some View{
        self.background(themeCanvas).tint(plum)
            .toolbarBackground(themeSurface,for:.navigationBar)
            .toolbarBackground(themeSurface,for:.tabBar)
    }
    func tongThemeList()->some View{
        self.scrollContentBackground(.hidden).tongThemeScreen()
    }
}
struct Avatar: View {
    var name:String;var username:String?=nil;var size:CGFloat=48
    var body:some View { ZStack{RoundedRectangle(cornerRadius:size*0.31).fill(plum.opacity(0.13));Text(String(name.prefix(1))).font(.title3.bold()).foregroundStyle(plum);if let username,username.range(of:"^[a-zA-Z0-9_]{3,32}$",options:.regularExpression) != nil{CachedRemoteImage(url: avatarURL(username),fit:false)}}.frame(width:size,height:size).clipShape(RoundedRectangle(cornerRadius:size*0.31)) }
    func avatarURL(_ handle:String)->URL?{var c=URLComponents(string:TongAPI.site+"/api/user-avatar");c?.queryItems=[.init(name:"user",value:handle)];return c?.url}
}
struct CachedRemoteImage:View{
    @EnvironmentObject var store:Store;let url:URL?;let fit:Bool;@State private var current:UIImage?
    var body:some View{Group{if let current{if fit{Image(uiImage:current).resizable().scaledToFit()}else{Image(uiImage:current).resizable().scaledToFill()}}else{Color.clear}}.task(id:store.scope+"|"+(url?.absoluteString ?? "")+"|"+String(url?.path=="/api/user-avatar" ? store.avatarRevision:0)){await reload()}}
    func reload()async{guard let url,url.scheme=="https",url.host=="duyuetong.com",!store.scope.isEmpty else{current=nil;return};let scope=store.scope,key="image/"+url.absoluteString;let persist=url.path=="/api/user-avatar" || (url.path=="/api/friend-media" && url.query?.contains("thumb=1")==true);current=(DiskCache.data(scope,key,persistent:persist) ?? DiskCache.data(scope,key)).flatMap(UIImage.init(data:));do{let data=try await store.api.raw(url.absoluteString);guard !Task.isCancelled,store.scope==scope,let image=UIImage(data:data),data.count<12_000_000 else{return};DiskCache.write(data,scope,key,persistent:persist);current=image}catch let e as APIError where [403,404,410].contains(e.code){DiskCache.remove(scope,key);DiskCache.remove(scope,key,persistent:persist);current=nil}catch{}}
}
struct LoginView: View {
    @ObservedObject var store:Store
    @State private var identity=""
    @State private var password=""
    @State private var email=false
    var body:some View {
        ScrollView { VStack(spacing:24) {
            VStack(spacing:10) { Image("BrandLogo").resizable().scaledToFit().frame(width:104,height:104).clipShape(RoundedRectangle(cornerRadius:25,style:.continuous)).accessibilityLabel("潼Chat 图标");Text("潼Chat").font(.system(size:34,weight:.heavy));Text("用熟悉的账号，继续每一次相遇").font(.subheadline).foregroundStyle(.secondary) }.padding(.top,48)
            VStack(spacing:16) {
                Picker("登录方式",selection:$email){Text("账号 ID").tag(false);Text("邮箱").tag(true)}.pickerStyle(.segmented)
                TextField(email ? "电子邮箱":"账号 ID",text:$identity).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(email ? .emailAddress:.default).textContentType(.username).padding(15).background(paper,in:RoundedRectangle(cornerRadius:13))
                SecureField("密码",text:$password).textContentType(.password).padding(15).background(paper,in:RoundedRectangle(cornerRadius:13))
                Button {let p=password;password="";Task{await store.login(identity.trimmingCharacters(in:.whitespacesAndNewlines),p,email)}} label:{ HStack{Spacer();if store.busy{ProgressView().tint(.white)}else{Text("登录").fontWeight(.semibold)};Spacer()}.padding(15).foregroundStyle(.white).background(themeButton,in:RoundedRectangle(cornerRadius:14)) }.disabled(identity.isEmpty || password.isEmpty || store.busy)
                if !store.error.isEmpty{Text(store.error).font(.footnote).foregroundStyle(themeDanger)}
                Link("注册新账号 / 找回密码",destination:URL(string:"https://duyuetong.com/account.html")!).font(.footnote).foregroundStyle(plum)
            }.padding(23).background(themeSurface,in:RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).stroke(themeOutline,lineWidth:1)).shadow(color:themeAction.opacity(0.10),radius:18,x:0,y:10)
            Text("现有潼Chat账号通用 · 原生 iOS 客户端").font(.caption).foregroundStyle(.secondary)
        }.padding(22).frame(maxWidth:440).frame(maxWidth:.infinity) }.background(themeCanvas.ignoresSafeArea())
    }
}
struct ThreadsView: View {
    @ObservedObject var store:Store
    @State private var search=""
    @State private var requestHandle=""
    @State private var requestOpen=false
    @State private var note=""
    var filtered:[ChatThread]{store.threads.filter{search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.username.localizedCaseInsensitiveContains(search)}}
    var body:some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing:10) {
                        Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                        TextField("搜索对话",text:$search).textInputAutocapitalization(.never).autocorrectionDisabled()
                        if !search.isEmpty {Button{search=""}label:{Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary)}.buttonStyle(.plain).accessibilityLabel("清除搜索")}
                    }.padding(.vertical,4).listRowBackground(themeSurface)
                }
                if !store.error.isEmpty {Text(store.error).font(.caption).foregroundStyle(themeDanger)}
                Section("AI 聊天"){NavigationLink{AIConversation(store:store,isAvatar:true).toolbar(.hidden,for:.tabBar)}label:{AIEntryRow(model:store.aiState(true),title:"AI Bowen 分身",symbol:"person.crop.circle.fill",color:themePink)}.listRowBackground(themeSurface);NavigationLink{AIConversation(store:store,isAvatar:false).toolbar(.hidden,for:.tabBar)}label:{AIEntryRow(model:store.aiState(false),title:"AI 小助手",symbol:"sparkles",color:plum)}.listRowBackground(themeSurface)}
                Section("普通消息"){if filtered.isEmpty {ContentUnavailableView("暂无会话",systemImage:"bubble.left.and.bubble.right",description:Text("在通讯录找到好友，或者发起聊天请求。"))}
                ForEach(filtered){t in Button {store.selectedID=t.id} label:{HStack(spacing:12){Avatar(name:t.name,username:t.username);VStack(alignment:.leading,spacing:5){Text(t.name).font(.headline).foregroundStyle(themeInk);Text(t.subtitle).font(.subheadline).foregroundStyle(.secondary)};Spacer();if let unread=t.unread,unread>0{Text("\(unread)").font(.caption.bold()).padding(7).foregroundStyle(.white).background(themeAction,in:Capsule())}}.padding(.vertical,5)}.buttonStyle(.plain).listRowBackground(themeSurface)}}
            }.listStyle(.insetGrouped).tongThemeList().navigationTitle("消息")
            .toolbar{ToolbarItem(placement:.topBarTrailing){Button{requestHandle="";note="";requestOpen=true}label:{Image(systemName:"plus.circle.fill").font(.title2)}}}
            .refreshable{await store.refresh()}
            .navigationDestination(item:$store.selectedID){id in ChatView(store:store,id:id).toolbar(.hidden,for:.tabBar)}
            .sheet(isPresented:$requestOpen){NavigationStack{Form{TextField("对方账号 ID",text:$requestHandle).textInputAutocapitalization(.never).autocorrectionDisabled();if !note.isEmpty{Text(note).foregroundStyle(.secondary)};Button("发起聊天请求"){Task{do {let r=try await store.api.dm(["action":"request","handle":requestHandle]);await store.refresh();requestOpen=false;if let id=r.id{store.selectedID=id}}catch{note=error.localizedDescription}}}.disabled(requestHandle.trimmingCharacters(in:.whitespaces).isEmpty)}.tongThemeList().navigationTitle("新聊天").toolbar{ToolbarItem(placement:.cancellationAction){Button("取消"){requestOpen=false}}}}.presentationDetents([.medium])}
        }.task{while !Task.isCancelled{await store.refresh();try? await Task.sleep(for:.seconds(20))}}
    }
}
enum ContactDirectoryOrder {
    private static let locale = Locale(identifier: "zh_Hans_CN")
    static func key(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed.applyingTransform(.toLatin, reverse: false) ?? trimmed)
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: locale)
            .uppercased(with: locale)
    }
    static func section(_ name: String) -> String {
        guard let first = key(name).unicodeScalars.first, (65...90).contains(first.value) else { return "#" }
        return String(first)
    }
    static func matches(nickname: String, username: String, query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return true }
        if nickname.localizedCaseInsensitiveContains(q) || username.localizedCaseInsensitiveContains(q) { return true }
        return key(nickname).replacingOccurrences(of: " ", with: "").contains(key(q).replacingOccurrences(of: " ", with: ""))
    }
    static func precedes(_ lhs: Contact, _ rhs: Contact) -> Bool {
        let a = key(lhs.nickname), b = key(rhs.nickname)
        if a != b { return a < b }
        return lhs.username < rhs.username
    }
}
struct ContactsView: View {
    @ObservedObject var store: Store
    @State private var search = ""
    private var filtered: [Contact] {
        store.contacts.filter { ContactDirectoryOrder.matches(nickname: $0.nickname, username: $0.username, query: search) }
            .sorted(by: ContactDirectoryOrder.precedes)
    }
    private var sections: [(letter: String, contacts: [Contact])] {
        let groups = Dictionary(grouping: filtered) { ContactDirectoryOrder.section($0.nickname) }
        return groups.keys.sorted { a, b in
            if a == "#" { return false }
            if b == "#" { return true }
            return a < b
        }.map { (letter: $0, contacts: groups[$0] ?? []) }
    }
    private var showHelper: Bool { ContactDirectoryOrder.matches(nickname: "AI 小助手", username: "AI helper", query: search) }
    private var showBowen: Bool { ContactDirectoryOrder.matches(nickname: "AI Bowen 分身", username: "Bowen", query: search) }
    var body: some View {
        NavigationStack {
            List {
                if showHelper || showBowen {
                    Section("AI 置顶") {
                        if showHelper {
                            NavigationLink {
                                AIConversation(store: store, isAvatar: false).toolbar(.hidden, for: .tabBar)
                            } label: {
                                AIEntryRow(model: store.aiState(false), title: "AI 小助手", symbol: "sparkles", color: plum)
                            }.listRowBackground(themeSurface)
                        }
                        if showBowen {
                            NavigationLink {
                                AIConversation(store: store, isAvatar: true).toolbar(.hidden, for: .tabBar)
                            } label: {
                                AIEntryRow(model: store.aiState(true), title: "AI Bowen 分身", symbol: "person.crop.circle.fill", color: themePink)
                            }.listRowBackground(themeSurface)
                        }
                    }
                }
                if sections.isEmpty {
                    Section("好友") {
                        if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            ContentUnavailableView("暂无好友", systemImage: "person.2", description: Text("好友与其他端同步。"))
                        } else if !showHelper && !showBowen {
                            ContentUnavailableView.search(text: search)
                        }
                    }.listRowBackground(themeSurface)
                }
                ForEach(sections, id: \.letter) { group in
                    Section(group.letter) {
                        ForEach(group.contacts) { c in
                            NavigationLink {
                                NativeProfile(store: store, handle: c.username)
                            } label: {
                                HStack {
                                    Avatar(name: c.nickname, username: c.username)
                                    VStack(alignment: .leading) {
                                        Text(c.nickname).foregroundStyle(themeInk).font(.headline)
                                        Text("@" + c.username).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }.padding(.vertical, 4)
                            }.listRowBackground(themeSurface)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped).tongThemeList().navigationTitle("通讯录")
            .searchable(text: $search, prompt: "搜索好友或 AI")
            .refreshable { await store.refresh() }
        }
    }
}
struct RootView:View{
    @StateObject private var store=Store()
    var body:some View{Group{if store.account==nil{LoginView(store:store)}else{TabView(selection:$store.tab){ThreadsView(store:store).tabItem{Label("消息",systemImage:"bubble.left.and.bubble.right")}.tag(0);ContactsView(store:store).tabItem{Label("通讯录",systemImage:"person.2")}.tag(1);DiscoveryView(store:store).tabItem{Label("发现",systemImage:"safari")}.tag(2);MeView(store:store).tabItem{Label("我",systemImage:"person.crop.circle")}.tag(3)}}}.foregroundStyle(themeInk).tint(plum).background(themeCanvas.ignoresSafeArea()).environmentObject(store).task{await store.restore()}}
}
@main struct TongChatApp: App{var body:some Scene{WindowGroup{RootView()}}}

// 0.2.0: native Discovery, Moments and both AI conversations.
struct EmptyResult: Decodable {}
struct MomentPhoto: Codable,Identifiable { let id:String }
struct Moment: Codable,Identifiable { let id:String;let nickname:String;let username:String?;let body:String;let created_at:String;var likes:Int;var liked:Bool;let replies:Int;let photos:[MomentPhoto]? }
struct MomentsPage: Codable {let items:[Moment];let has_more:Bool;let signed_in:Bool;let media_complete:Bool?}
struct MomentLike: Decodable {let likes:Int;let liked:Bool}
struct MomentSaved: Decodable {let status:String?}
struct CalendarNote: Decodable {let date:String;let title:String;let body:String;let time:String?;let remind:Bool?}
struct CalendarContents: Decodable {let notes:[CalendarNote]?}
struct CloudCalendar: Decodable {let status:String;let active:Bool?;let data:CalendarContents?}
struct AssistantAnswer: Decodable {let answer:String?;let reply:String?}
struct AIMessage: Identifiable,Codable {var id=UUID();let role:String;let content:String}

struct DiscoveryView:View {
    @ObservedObject var store:Store
    var body:some View {
        NavigationStack{ScrollView{VStack(alignment:.leading,spacing:18){
            section("社交"){
                NavigationLink{MomentsView(store:store)}label:{row("朋友圈","动态 · 点赞 · 回复", "person.crop.circle.badge.plus", plum)}
            }
            section("生活") {
                NavigationLink{TripsView(store:store)}label:{row("旅行行程","手动创建、一键 AI 生成和编辑", "map", themeBlue)}
                Divider().padding(.leading,64)
                NavigationLink{CalendarLocal(store:store)}label:{row("日历","备忘、节假日与农历", "calendar", themePink)}
            }
            section("处理文件") {
                NavigationLink{ImageToolsNative()}label:{row("图片工具","压缩、尺寸、格式、证件照", "photo", themePink)}
                Divider().padding(.leading,64)
                NavigationLink{PDFToolsView(store:store)}label:{row("PDF 工具","合并、提取、照片转 PDF、PDF 转 Word 免费预览", "doc.text", plum)}
                Divider().padding(.leading,64)
                NavigationLink{NativeDocumentScan()}label:{row("证件扫描","自动找边、四角矫正、JPG/PDF 导出", "doc.viewfinder", themeBlue)}
            }
            section("音视频") {
                NavigationLink{VideoSubtitlesView(store:store)}label:{row("视频转字幕","百度语音识别 · DeepSeek 翻译 · SRT", "film", themePink)}
                Divider().padding(.leading,64)
                NavigationLink{MeetingMinutesView(store:store)}label:{row("转写会议纪要","录音转写、核对逐字稿、AI整理", "list.clipboard", themeBlue)}
            }
            section("休闲") {
                NavigationLink{ArcadeCatalog(store:store)}label:{row("单机小游戏","六款离线街机 · 本地游玩", "gamecontroller", themePink)}
                Divider().padding(.leading,64)
                NavigationLink{GameCatalog(store:store,online:true)}label:{row("联机小游戏","人机练习、好友房、在线匹配", "person.2.wave.2", plum)}
            }
            section("其他") {
                NavigationLink{LightAppsNativeView(store:store)}label:{row("轻应用","查看当前版本可用的小工具", "square.grid.2x2", themeBlue)}
            }
        }.padding(16)}.tongThemeScreen().navigationTitle("发现")}
    }
    func row(_ title:String,_ subtitle:String,_ symbol:String,_ color:Color)->some View{HStack(spacing:13){Image(systemName:symbol).font(.title2.weight(.semibold)).foregroundStyle(color).frame(width:46,height:46).background(color.opacity(0.12),in:RoundedRectangle(cornerRadius:13));VStack(alignment:.leading,spacing:4){Text(title).font(.headline).foregroundStyle(themeInk);Text(subtitle).font(.caption).foregroundStyle(.secondary)};Spacer();Image(systemName:"chevron.right").font(.footnote).foregroundStyle(.tertiary)}.padding(12)}
    func section<C:View>(_ title:String,@ViewBuilder content:()->C)->some View{VStack(alignment:.leading,spacing:7){Text(title).font(.caption.bold()).foregroundStyle(themeMuted).padding(.leading,8);VStack(spacing:0,content:content).background(themeSurface,in:RoundedRectangle(cornerRadius:18)).overlay(RoundedRectangle(cornerRadius:18).stroke(themeOutline,lineWidth:1))}}
}

struct MomentsView:View{
    @ObservedObject var store:Store
    var parent:Moment?=nil
    var author:String?=nil
    @State private var rows:[Moment]=[];@State private var hasMore=false;@State private var busy=false;@State private var message="";@State private var compose=false;@State private var likeBusy:Set<String>=[];@State private var signedIn=true
    var body:some View{ScrollView{LazyVStack(alignment:.leading,spacing:16){
        if parent==nil {VStack(alignment:.leading,spacing:7){if author==nil,let a=store.account{NavigationLink{NativeProfile(store:store,handle:a.username)}label:{HStack{Avatar(name:a.nickname,username:a.username,size:58);VStack(alignment:.leading){Text(a.nickname).font(.title2.bold());Text("我的朋友圈主页").font(.caption).foregroundStyle(.secondary)};Spacer();Image(systemName:"chevron.right")}.foregroundStyle(themeInk)}}else{Text(author.map{"@"+$0+" 的动态"} ?? "朋友圈").font(.largeTitle.bold())};Text(author==nil ? "路过就看看，也可以留句话。":"浏览已加载的公开动态，可继续加载更早记录。").font(.subheadline).foregroundStyle(.secondary)}.frame(maxWidth:.infinity,alignment:.leading).padding(20).background(themeCanvas,in:RoundedRectangle(cornerRadius:22))}
        if let p=parent{card(p,primary:true)}
        if !message.isEmpty{Text(message).font(.footnote).foregroundStyle(.secondary).padding(.horizontal,4)}
        if busy && rows.isEmpty {ProgressView("正在加载…").frame(maxWidth:.infinity).padding()}
        if !busy && visibleRows.isEmpty {ContentUnavailableView(parent==nil ? (author==nil ? "暂无动态":"已加载范围内暂无动态"):"暂无回复",systemImage:"text.bubble",description:Text("下拉刷新，或发布一条新内容。"))}
        ForEach(visibleRows){p in card(p,primary:false)}
        if hasMore{Button("加载更多"){Task{await load(append:true)}}.buttonStyle(.bordered).frame(maxWidth:.infinity).disabled(busy)}
    }.padding(14)}.tongThemeScreen().navigationTitle(parent==nil ? (author==nil ? "朋友圈":"个人动态"):"动态回复").navigationBarTitleDisplayMode(.inline).toolbar{ToolbarItem(placement:.topBarTrailing){Button{compose=true}label:{Label(parent==nil ? "发动态":"回复",systemImage:"square.and.pencil")}.disabled(!signedIn || (author != nil && author != store.scope))}}.refreshable{await load()}.task{await load()}.sheet(isPresented:$compose){MomentComposer(store:store,parent:parent){status in compose=false;Task{await load();if status=="pending"{message="已提交审核，通过后才公开。"}}}}}
    func card(_ p:Moment,primary:Bool)->some View{VStack(alignment:.leading,spacing:12){HStack(alignment:.center,spacing:11){if let handle=p.username{NavigationLink{NativeProfile(store:store,handle:handle)}label:{Avatar(name:p.nickname,username:handle)}}else{Avatar(name:p.nickname)};VStack(alignment:.leading,spacing:4){Text(p.nickname).font(.headline);Text(format(p.created_at)).font(.caption).foregroundStyle(.secondary)};Spacer()};Text(p.body).font(.body).textSelection(.enabled).fixedSize(horizontal:false,vertical:true);if let photos=p.photos,!photos.isEmpty{LazyVGrid(columns:[GridItem(.adaptive(minimum:88))],spacing:6){ForEach(photos){photo in MomentImage(photo:photo)}}};HStack(spacing:18){Button{Task{await like(p)}}label:{Label("\(p.likes)",systemImage:p.liked ? "heart.fill":"heart").foregroundStyle(p.liked ? .pink : .secondary)}.disabled(!signedIn || likeBusy.contains(p.id));if parent==nil{NavigationLink{MomentsView(store:store,parent:p)}label:{Label("\(p.replies)",systemImage:"text.bubble").foregroundStyle(.secondary)}};Spacer()}.font(.subheadline).buttonStyle(.plain)}.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(themeSurface,in:RoundedRectangle(cornerRadius:18))}
    var visibleRows:[Moment]{guard let author else{return rows};return rows.filter{$0.username?.lowercased()==author.lowercased()}}
    var cacheKey:String{"moments/"+(parent?.id ?? "feed")}
    func format(_ value:String)->String{let iso=ISO8601DateFormatter();iso.formatOptions=[.withInternetDateTime,.withFractionalSeconds];let d=iso.date(from:value) ?? ISO8601DateFormatter().date(from:value);return d?.formatted(date:.abbreviated,time:.shortened) ?? String(value.prefix(16))}
    func load(append:Bool=false)async{
        guard !busy else{return};busy=true;defer{busy=false};let scope=store.scope
        if !append,rows.isEmpty,let old=store.durable(MomentsPage.self,cacheKey){rows=old.items;hasMore=old.has_more;signedIn=old.signed_in}
        var query:[URLQueryItem]=[];if let parent{query.append(.init(name:"parent",value:parent.id))}
        if append,let last=rows.last{query.append(.init(name:"before",value:last.created_at));query.append(.init(name:"prior",value:last.id))}
        var components=URLComponents();components.path="/api/friends";if !query.isEmpty{components.queryItems=query}
        do{
            let d=try await store.api.call(MomentsPage.self,components.string ?? "/api/friends")
            guard !Task.isCancelled,store.scope==scope else{return}
            guard d.signed_in else{signedIn=false;message="登录状态尚未确认，暂时显示本机记录。";return}
            let previous=Dictionary(uniqueKeysWithValues:rows.map{($0.id,$0)})
            let fresh=d.items.map{m -> Moment in
                guard d.media_complete==false,let old=previous[m.id] else{return m}
                return Moment(id:m.id,nickname:m.nickname,username:m.username,body:m.body,created_at:m.created_at,likes:m.likes,liked:m.liked,replies:m.replies,photos:old.photos)
            }
            if append{let known=Set(rows.map(\.id));rows += fresh.filter{!known.contains($0.id)};hasMore=d.has_more}
            else if d.has_more,let last=fresh.last{
                let known=Set(fresh.map(\.id))
                let tail=rows.filter{!known.contains($0.id) && ($0.created_at<last.created_at || ($0.created_at==last.created_at && $0.id<last.id))}
                let more=hasMore;rows=fresh+tail;hasMore=tail.isEmpty ? d.has_more:more
            }else{rows=fresh;hasMore=d.has_more}
            signedIn=true;message=""
            // Cap the on-disk snapshot; older pages can still be requested.
            let cap=500;DiskCache.save(MomentsPage(items:Array(rows.prefix(cap)),has_more:hasMore || rows.count>cap,signed_in:true,media_complete:d.media_complete),scope,cacheKey,persistent:true)
        }catch{if store.scope==scope{message=rows.isEmpty ? error.localizedDescription:"暂未同步 · 显示上次缓存"}}
    }
    func like(_ p:Moment)async{guard !likeBusy.contains(p.id),signedIn else{return};likeBusy.insert(p.id);defer{likeBusy.remove(p.id)};do{let v=try await store.api.call(MomentLike.self,"/api/friends",method:"POST",body:["action":"like","id":p.id,"on": !p.liked]);if let i=rows.firstIndex(where:{$0.id==p.id}){rows[i].likes=v.likes;rows[i].liked=v.liked;DiskCache.save(MomentsPage(items:Array(rows.prefix(500)),has_more:hasMore || rows.count>500,signed_in:signedIn,media_complete:true),store.scope,cacheKey,persistent:true)}}catch{message=error.localizedDescription}}
}
struct MomentImage:View{let photo:MomentPhoto;@State private var expanded=false
    func url(_ thumb:Bool)->URL?{var c=URLComponents(string:TongAPI.site+"/api/friend-media");c?.queryItems=[URLQueryItem(name:"photo",value:photo.id)]+(thumb ? [URLQueryItem(name:"thumb",value:"1")]:[]);return c?.url}
    var body:some View{Button{expanded=true}label:{CachedRemoteImage(url:url(true),fit:false).background(paper).frame(height:105).clipped().clipShape(RoundedRectangle(cornerRadius:10))}.buttonStyle(.plain).sheet(isPresented:$expanded){NavigationStack{CachedRemoteImage(url:url(false),fit:true).tongThemeScreen().navigationTitle("动态图片").navigationBarTitleDisplayMode(.inline).toolbar{ToolbarItem(placement:.confirmationAction){Button("完成"){expanded=false}}}}}}
}
struct MomentComposer:View{
    @ObservedObject var store:Store;let parent:Moment?;let onSaved:(String?)->Void
    @Environment(\.dismiss) private var dismiss;@State private var bodyText="";@State private var photos:[PhotosPickerItem]=[];@State private var busy=false;@State private var error="";@State private var postID=UUID().uuidString.lowercased()
    var body:some View{NavigationStack{Form{Section(parent==nil ? "动态内容":"回复 \(parent?.nickname ?? "")"){TextEditor(text:$bodyText).frame(minHeight:140);if parent==nil{PhotosPicker(selection:$photos,maxSelectionCount:3,matching:.images){Label(photos.isEmpty ? "添加照片（最多3张）":"已选 \(photos.count) 张照片",systemImage:"photo.on.rectangle.angled")}}};if !error.isEmpty{Text(error).foregroundStyle(themeDanger)};if busy{ProgressView("正在提交…").frame(maxWidth:.infinity)}}.tongThemeList().navigationTitle(parent==nil ? "发条动态":"回复").navigationBarTitleDisplayMode(.inline).toolbar{ToolbarItem(placement:.cancellationAction){Button("取消"){dismiss()}.disabled(busy)};ToolbarItem(placement:.confirmationAction){Button("发布"){Task{await submit()}}.disabled(busy || (bodyText.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && photos.isEmpty))}}}.interactiveDismissDisabled(busy)}
    func submit()async{guard !busy else{return};busy=true;defer{busy=false};error="";let text=bodyText.trimmingCharacters(in:.whitespacesAndNewlines);do{var payload:[String:Any]=["action":"post","id":postID,"body":text];var route="/api/friends";if !photos.isEmpty{var encoded:[String]=[];for selection in photos{guard let data=try await selection.loadTransferable(type:Data.self),data.count<=20_000_000,let image=UIImage(data:data)else{throw APIError(code:0,detail:"照片无法读取或太大。")};guard let result=compress(image) else{throw APIError(code:0,detail:"照片压缩后仍太大。")};encoded.append(result)};payload["photos"]=encoded;route="/api/friend-media"}else{payload["parent"]=parent?.id as Any? ?? NSNull()};let result=try await store.api.call(MomentSaved.self,route,method:"POST",body:payload);onSaved(result.status)}catch{self.error=error.localizedDescription}}
    func compress(_ source:UIImage)->String?{for (maxSide,quality) in [(1280.0,0.68),(1280.0,0.55),(1000.0,0.55),(800.0,0.48)] {let ratio=min(1,maxSide/max(source.size.width,source.size.height));let size=CGSize(width:source.size.width*ratio,height:source.size.height*ratio);let opts=UIGraphicsImageRendererFormat();opts.scale=1;opts.opaque=true;let result=UIGraphicsImageRenderer(size:size,format:opts).image{ctx in UIColor.white.setFill();ctx.fill(CGRect(origin:.zero,size:size));source.draw(in:CGRect(origin:.zero,size:size))};if let jpeg=result.jpegData(compressionQuality:quality),jpeg.count<1_000_000 {let b=jpeg.base64EncodedString();if b.count<=1_000_000{return b}}};return nil}
}
@MainActor final class AIChatState:ObservableObject{
    let scope:String;let avatar:Bool;let key:String
    @Published var messages:[AIMessage]=[];@Published var draft="";@Published var busy=false;@Published var note=""
    init(scope:String,avatar:Bool){self.scope=scope;self.avatar=avatar;key=avatar ? "ai-history-avatar":"ai-history-helper";messages=DiskCache.read([AIMessage].self,scope,key,persistent:true) ?? []}
    func save(){DiskCache.save(messages,scope,key,persistent:true)}
    func clear(){messages=[];note="";save()}
    func send(store:Store)async{let q=draft.trimmingCharacters(in:.whitespacesAndNewlines);guard !busy,!q.isEmpty,store.scope==scope else{return};guard q.count<=1500 else{note="消息太长，请分段发送。";return};let prev=messages.suffix(avatar ? 8:6).map{["role":$0.role,"content":avatar ? $0.content:String($0.content.prefix(360))]};draft="";busy=true;note="";let sent=AIMessage(role:"user",content:q);messages.append(sent);save();defer{busy=false};do{let result:AssistantAnswer;if avatar{result=try await store.api.call(AssistantAnswer.self,"/api/deepseek-avatar",method:"POST",body:["messages":prev+[["role":"user","content":q]]])}else{result=try await store.api.call(AssistantAnswer.self,"/api/site-help",method:"POST",body:["question":q,"history":prev,"page":"/function.html"])};guard let answer=(avatar ? result.reply:result.answer),!answer.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{throw APIError(code:0,detail:"暂时没有收到回复。")};messages.append(AIMessage(role:"assistant",content:answer));save()}catch{note="发送失败："+error.localizedDescription;messages.removeAll{$0.id==sent.id};save();if draft.isEmpty{draft=q}}}
}
struct BowenPortrait:View{var size:CGFloat=48;var body:some View{Image("BowenPortrait").resizable().scaledToFill().frame(width:size,height:size).clipShape(Circle()).accessibilityLabel("Bowen 分身头像")}}
struct AIEntryRow:View{@ObservedObject var model:AIChatState;let title:String;let symbol:String;let color:Color
    var body:some View{HStack(spacing:12){if model.avatar{BowenPortrait()}else{Image("BrandLogo").resizable().scaledToFit().frame(width:48,height:48).clipShape(RoundedRectangle(cornerRadius:15)).accessibilityLabel("潼Chat AI 小助手")};VStack(alignment:.leading,spacing:5){Text(title).font(.headline);Text(model.messages.last?.content ?? "点击开始聊天").lineLimit(1).font(.caption).foregroundStyle(.secondary)};Spacer()}.padding(.vertical,4)}
}
struct AIConversation:View{
    @ObservedObject var store:Store;let isAvatar:Bool;@ObservedObject private var model:AIChatState;@State private var clear=false
    init(store:Store,isAvatar:Bool){self.store=store;self.isAvatar=isAvatar;_model=ObservedObject(wrappedValue:store.aiState(isAvatar))}
    var title:String{isAvatar ? "AI Bowen 分身":"AI 小助手"}
    var body:some View{VStack(spacing:0){ScrollViewReader{proxy in ScrollView{LazyVStack(alignment:.leading,spacing:14){if model.messages.isEmpty{ForEach(isAvatar ? ["你好，介绍一下自己吧","你喜欢什么游戏？"]:["我有多少潼币？","如何使用旅行行程？","怎么使用朋友圈？"],id:\.self){q in Button{model.draft=q}label:{Label(q,systemImage:"bubble.left").padding(10).frame(maxWidth:.infinity,alignment:.leading).background(themeSurface,in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(themeOutline,lineWidth:1))}.buttonStyle(.plain)}};ForEach(model.messages){m in HStack{if m.role=="user"{Spacer(minLength:40)}else if isAvatar{BowenPortrait(size:36)}else{Image("BrandLogo").resizable().scaledToFit().frame(width:36,height:36).clipShape(RoundedRectangle(cornerRadius:10))};Text(m.content).textSelection(.enabled).padding(12).foregroundStyle(themeInk).background(m.role=="user" ? themeBubbleMine:themeBubbleOther,in:RoundedRectangle(cornerRadius:16)).overlay(RoundedRectangle(cornerRadius:16).stroke(themeOutline,lineWidth:0.7));if m.role != "user"{Spacer(minLength:40)}}.id(m.id)};if model.busy{ProgressView("正在思考…").padding(8)};Color.clear.frame(height:1).id("bottom")}.padding(14)}.onChange(of:model.messages.count){_,_ in proxy.scrollTo("bottom",anchor:.bottom)}.onAppear{proxy.scrollTo("bottom",anchor:.bottom)}};if !model.note.isEmpty{Text(model.note).font(.caption).foregroundStyle(themeDanger).padding(6)};HStack(spacing:10){SpeechInputButton{words in model.draft += words};TextField("输入消息",text:$model.draft,axis:.vertical).lineLimit(1...4).padding(10).background(themeSurface,in:RoundedRectangle(cornerRadius:13)).overlay(RoundedRectangle(cornerRadius:13).stroke(themeOutline,lineWidth:1));Button{Task{await model.send(store:store)}}label:{Image(systemName:"arrow.up.circle.fill").font(.system(size:38)).foregroundStyle(plum)}.disabled(model.busy || model.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}.padding(12).background(themeSurface).overlay(alignment:.top){Rectangle().fill(themeOutline).frame(height:1)}}.tongThemeScreen().navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar{ToolbarItem(placement:.topBarTrailing){Button("清空"){clear=true}.disabled(model.busy || model.messages.isEmpty)}}.confirmationDialog("清空本机的这段 AI 聊天记录？",isPresented:$clear){Button("清空",role:.destructive){model.clear()}}}
}


struct TripSummary:Decodable,Identifiable {let id:String;let title:String;let start:String;let end:String;let role:String;var roleLabel:String{role=="owner" ? "创建者":role=="editor" ? "可编辑":"仅查看"}}
struct TripEvent:Decodable,Identifiable {let id:String;let day:String;let at:String;let place:String;let map:String?;let note:String?;let rev:Int?;let photo_id:String?}
struct TripDetail:Decodable {let status:String;let id:String?;let title:String?;let start:String?;let end:String?;let role:String?;let events:[TripEvent]?}
struct TripsResult:Decodable {let status:String;let items:[TripSummary]?}
struct TripOperation:Decodable {let status:String;let id:String?;let code:String?}
func tripDate(_ d:Date)->String{let f=DateFormatter();f.calendar=Calendar(identifier:.gregorian);f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="yyyy-MM-dd";return f.string(from:d)}
func fromTripDate(_ value:String)->Date?{let f=DateFormatter();f.calendar=Calendar(identifier:.gregorian);f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="yyyy-MM-dd";return f.date(from:value)}
func tripTime(_ d:Date)->String{let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="HH:mm";return f.string(from:d)}
extension TongAPI{func tripCall<T:Decodable>(_ type:T.Type,op:String,p:[String:Any]=[:])async throws->T{let key:String?=op=="list" ? "trips":op=="get" ? "trip/"+(p["id"] as? String ?? ""):nil;return try await call(type,"/api/cloud-session",method:"PUT",body:["action":"travel","args":["op":op,"p":p]],cacheKey:key)}}
struct TripsView:View{
 @ObservedObject var store:Store;@State private var rows:[TripSummary]=[];@State private var loading=false;@State private var note="";@State private var create=false;@State private var generate=false;@State private var join=false;@State private var code="";@State private var joining=false
 var body:some View{List{Section{if loading&&rows.isEmpty{ProgressView("正在同步行程…")};if !note.isEmpty{Text(note).foregroundStyle(.secondary).font(.footnote)};if !loading&&rows.isEmpty{ContentUnavailableView("暂无行程",systemImage:"map",description:Text("点击右上角 +，创建新的旅行计划。"))};ForEach(rows){trip in NavigationLink{TripDetailView(store:store,summary:trip)}label:{VStack(alignment:.leading,spacing:7){HStack{Image(systemName:"map.fill").foregroundStyle(plum);Text(trip.title).font(.headline);Spacer();Text(trip.roleLabel).font(.caption).foregroundStyle(.secondary)};Text(trip.start+" 至 "+trip.end).font(.subheadline).foregroundStyle(.secondary)}.padding(.vertical,8)}}}}.tongThemeList().navigationTitle("旅行行程").toolbar{ToolbarItem(placement:.topBarTrailing){Menu{Button("一键生成行程",systemImage:"sparkles"){generate=true};Button("创建行程",systemImage:"plus"){create=true};Button("使用邀请码加入",systemImage:"person.badge.plus"){join=true}}label:{Image(systemName:"plus.circle.fill").font(.title2)}}}.task{await load()}.refreshable{await load()}.sheet(isPresented:$create){TripCreateView(store:store){create=false;Task{await load()}}}.sheet(isPresented:$generate){NativeTripGenerationView(store:store){generate=false;Task{await load()}}}.alert("输入行程邀请码",isPresented:$join){TextField("六位邀请码",text:$code).keyboardType(.numberPad);Button("取消",role:.cancel){code=""};Button("加入"){Task{await joinTrip()}}.disabled(code.count != 6 || joining)}message:{Text("加入前请确认邀请码来自你认识的好友。")}}
 func load()async{guard !loading else{return};loading=true;defer{loading=false};if rows.isEmpty,let old=store.cached(TripsResult.self,"trips"){rows=old.items ?? []};do{let d=try await store.api.tripCall(TripsResult.self,op:"list");guard d.status=="ok" else{throw APIError(code:0,detail:"无法读取行程："+d.status)};rows=d.items ?? [];note=""}catch{note=error.localizedDescription}}
 func joinTrip()async{guard !joining,code.count==6,code.allSatisfy(\.isNumber)else{return};joining=true;defer{joining=false};do{let d=try await store.api.tripCall(TripOperation.self,op:"join",p:["code":code]);guard d.status=="ok" else{throw APIError(code:0,detail:"邀请码无效或无法加入。")};code="";await load()}catch{note=error.localizedDescription}}
}

// Native AI trip generation. Integrate into TongChat.swift (existing imports).
// The quote token and draft job are account-scoped, durable idempotency credentials.
private struct AITineraryQuote: Codable, Equatable {
    let status: String
    let price_cents: Int?
    let token: String?
    let expires_at: String?
    var valid: Bool {
        status == "quoted" && (token?.isEmpty == false) && (token?.count ?? 0) <= 6000 &&
        (10...130).contains(price_cents ?? 0) && (price_cents ?? 0) % 10 == 0
    }
    var priceText: String { String(format: "%.1f 潼币", Double(price_cents ?? 0) / 100) }
}
private struct AITineraryDraft: Codable, Equatable {
    struct Event: Codable, Equatable {
        var day: String
        var at: String
        var place: String
        var note: String
        var map: String
        var query: String?
        var keep: Bool? = true
        var originalPlace: String?
        var safeMap: String {
            guard originalPlace == nil || originalPlace == place.trimmingCharacters(in: .whitespacesAndNewlines),
                  map.count <= 2048, let u = URLComponents(string: map), u.scheme == "https",
                  u.user == nil, u.password == nil, u.port == nil,
                  ["ditu.amap.com","map.baidu.com","apis.map.qq.com","maps.apple.com"].contains(u.host ?? "") else { return "" }
            return map
        }
        var valid: Bool {
            guard let d = fromTripDate(day), tripDate(d) == day else { return false }
            return at.range(of: "^([01][0-9]|2[0-3]):[0-5][0-9]$", options: .regularExpression) != nil &&
                !place.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && place.count <= 100 && note.count <= 500
        }
        var payload: [String:Any] { ["day":day,"at":at,"place":place.trimmingCharacters(in:.whitespacesAndNewlines),"note":note.trimmingCharacters(in:.whitespacesAndNewlines),"map":safeMap] }
    }
    var title: String
    let start: String
    let end: String
    var events: [Event]
    var active: [Event] { events.filter { $0.keep != false } }
    var valid: Bool {
        guard let a = fromTripDate(start), let b = fromTripDate(end), tripDate(a) == start, tripDate(b) == end,
              a <= b, Calendar.current.dateComponents([.day], from:a,to:b).day.map({ $0 < 14 }) == true else { return false }
        let selected = active
        return !title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && title.count <= 60 &&
            (1...56).contains(events.count) && !selected.isEmpty &&
            selected.allSatisfy { $0.valid && $0.day >= start && $0.day <= end } &&
            Set(selected.map { $0.day + " " + $0.at }).count == selected.count
    }
    func payload(job:String) -> [String:Any] {
        ["job":job,"title":title.trimmingCharacters(in:.whitespacesAndNewlines),"start":start,"end":end,"events":active.map { $0.payload }]
    }
}
private struct AITineraryResult: Decodable {
    let status: String
    let price_cents: Int?
    let draft: AITineraryDraft?
}
private struct AITineraryPending: Codable, Equatable {
    let quote: AITineraryQuote
    let job: String
    var draft: AITineraryDraft?
    var saving: Bool = false
}
struct NativeTripGenerationView: View {
    @ObservedObject var store: Store
    let done: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var accountScope = ""
    @State private var destinations = ""
    @State private var start = Date()
    @State private var end = Date()
    @State private var preferences = ""
    @State private var mapProvider = "amap"
    @State private var quote: AITineraryQuote?
    @State private var pending: AITineraryPending?
    @State private var draft: AITineraryDraft?
    @State private var busy = false
    @State private var message = ""
    @State private var loaded = false
    @State private var discardAlert = false
    private let cacheKey = "travel/ai-pending-v1"
    private var ownerValid: Bool { !accountScope.isEmpty && store.scope == accountScope }
    private var places: [String] { destinations.components(separatedBy:CharacterSet(charactersIn:"、，,；;\n")).map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty} }
    private var inputValid: Bool {
        let days = Calendar.current.dateComponents([.day], from:Calendar.current.startOfDay(for:start),to:Calendar.current.startOfDay(for:end)).day ?? -1
        return (0...13).contains(days) && (1...4).contains(places.count) && places.allSatisfy{$0.count <= 32} &&
            Set(places.map{$0.precomposedStringWithCompatibilityMapping.lowercased()}).count == places.count && preferences.count <= 300
    }
    private func persist(_ value: AITineraryPending) -> Bool {
        guard ownerValid else { return false }
        DiskCache.save(value, accountScope, cacheKey, persistent:true)
        // Never submit a payment or save until the exact credentials survive a read-back.
        guard DiskCache.read(AITineraryPending.self,accountScope,cacheKey,persistent:true) == value else {return false}
        pending = value
        return true
    }
    private func clearPending() { DiskCache.remove(accountScope,cacheKey,persistent:true); pending=nil;quote=nil;draft=nil }
    var body: some View {
        NavigationStack {
            Form {
                if !loaded { ProgressView("正在恢复行程…") }
                else if draft != nil { draftForm }
                else if let q = pending?.quote ?? quote { quoteForm(q) }
                else { inputForm }
                if busy { ProgressView("正在处理，请稍候…") }
                if !message.isEmpty { Text(message).foregroundStyle(themeDanger).font(.footnote) }
            }
            .tongThemeList()
            .navigationTitle(draft != nil ? "核对行程草稿" : "一键生成行程")
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button(pending == nil ? "关闭" : "稍后继续") { dismiss() }.disabled(busy) } }
            .task { restore() }
            .onChange(of:start) { _,d in if d > end {end=d} }
            .onChange(of:store.scope) { _,_ in if !ownerValid {dismiss()} }
            .onChange(of:draft) { _,value in
                guard let value, var p=pending, !p.saving, p.draft != value else{return}
                p.draft=value
                if !persist(p) {message="暂时无法保存本地编辑，请在保存前重试。"}
            }
            .confirmationDialog("放弃已经生成的草稿？已发生的扣费不会退还。",isPresented:$discardAlert,titleVisibility:.visible) {
                Button("放弃草稿",role:.destructive){clearPending()}
                Button("取消",role:.cancel){}
            }
        }
        .interactiveDismissDisabled(busy)
    }
    private var inputForm: some View {
        Group {
            Section { Text("先查看最终价格，再确认生成可编辑草稿。请勿输入证件号、密码或私人联系方式。").font(.footnote) }
            Section("行程需求") {
                TextField("例如：深圳、香港",text:$destinations)
                Text("最多 4 个不同目的地，以顿号分隔。").font(.caption).foregroundStyle(.secondary)
                DatePicker("出发日期",selection:$start,displayedComponents:.date)
                DatePicker("结束日期",selection:$end,in:Calendar.current.startOfDay(for:start)...,displayedComponents:.date)
                TextField("特殊说明（可选，最多 300 字）",text:$preferences,axis:.vertical).lineLimit(3...5)
                Picker("默认地图",selection:$mapProvider) {
                    Text("高德地图").tag("amap"); Text("百度地图").tag("baidu");Text("腾讯地图").tag("tencent");Text("Apple 地图").tag("apple");Text("不添加").tag("")
                }
            }.disabled(busy)
            Section { Button("查看价格"){Task{await fetchQuote()}}.disabled(busy || !inputValid || !ownerValid) }
        }
    }
    private func quoteForm(_ q:AITineraryQuote)->some View {
        Group {
            Section("最终价格") {
                Text(q.priceText).font(.title2.bold()).foregroundStyle(themeAction)
                Text("成功生成后才扣费。草稿可以先核对、编辑，再决定是否保存。")
                if pending != nil { Text("本次生成请求已确认。核对结果将使用原凭据，不会发起新的购买。").font(.footnote).foregroundStyle(.secondary) }
            }
            Section {
                Button(pending == nil ? "确认并生成" : "核对生成结果"){Task{await generate()}}.disabled(busy || !ownerValid)
                if pending == nil { Button("返回修改"){quote=nil;message=""}.disabled(busy) }
            }
        }
    }
    private var draftForm: some View {
        Group {
            Section {Text("地点和时间为建议；请自行核对营业时间、交通和费用。地图链接仅提供搜索。").font(.footnote)}
            if let value=draft {
                Section("行程名称") {
                    TextField("名称",text:Binding(get:{draft?.title ?? ""},set:{draft?.title=$0})).disabled(busy || pending?.saving == true)
                }
                ForEach(value.events.indices,id:\.self) { i in
                    Section("安排 \(i+1)") {
                        Toggle("保留此项",isOn:Binding(get:{draft?.events[i].keep != false},set:{draft?.events[i].keep=$0}))
                        TextField("日期 YYYY-MM-DD",text:eventBinding(i,\.day))
                        TextField("时间 HH:mm",text:eventBinding(i,\.at))
                        TextField("地点",text:eventBinding(i,\.place))
                        TextField("备注",text:eventBinding(i,\.note),axis:.vertical)
                        if let url=URL(string:value.events[i].safeMap), !value.events[i].safeMap.isEmpty { Link("在地图搜索 ↗",destination:url) }
                    }.disabled(busy || pending?.saving == true)
                }
                Section {
                    Button(pending?.saving == true ? "核对保存结果" : "保存到我的旅行"){Task{await saveDraft()}}.disabled(busy || !value.valid || !ownerValid)
                    if !value.valid {Text("请保留至少一项完整安排，日期必须在行程范围内，每个时间不能重复。").font(.footnote).foregroundStyle(.secondary)}
                    if pending?.saving != true {Button("放弃草稿",role:.destructive){discardAlert=true}.disabled(busy)}
                }
            }
        }
    }
    private func eventBinding(_ i:Int,_ key:WritableKeyPath<AITineraryDraft.Event,String>)->Binding<String> {
        Binding(get:{guard let d=draft,d.events.indices.contains(i)else{return ""};return d.events[i][keyPath:key]},set:{v in guard draft?.events.indices.contains(i)==true else{return};draft?.events[i][keyPath:key]=v})
    }
    private func restore() {
        guard !loaded else{return}
        accountScope=store.scope
        guard ownerValid else{loaded=true;message="请先登录账号。";return}
        if let p=DiskCache.read(AITineraryPending.self,accountScope,cacheKey,persistent:true) {
            pending=p;quote=p.quote;draft=p.draft
        }
        if let m=DiskCache.read(String.self,accountScope,"travel/ai-map-v1",persistent:true),["amap","baidu","tencent","apple",""].contains(m){mapProvider=m}
        loaded=true
    }
    private func fetchQuote() async {
        guard !busy, ownerValid, inputValid,pending == nil else{return}
        busy=true;defer{busy=false};message=""
        do {
            let q=try await store.api.call(AITineraryQuote.self,"/api/cloud-session",method:"PUT",body:["action":"travel_generate_quote","args":["destinations":places,"start":tripDate(start),"end":tripDate(end),"preferences":preferences.trimmingCharacters(in:.whitespacesAndNewlines),"map_provider":mapProvider]])
            guard ownerValid else{return}
            guard q.valid else {message="暂时无法核对最终价格，请修改需求或稍后再试。";return}
            DiskCache.save(mapProvider,accountScope,"travel/ai-map-v1",persistent:true)
            quote=q
        } catch {message="无法取得报价，请检查行程信息及网络后重试。"}
    }
    private func generate() async {
        guard !busy,ownerValid,let q=pending?.quote ?? quote,q.valid,let token=q.token else{return}
        busy=true;defer{busy=false};message=""
        let credential=pending ?? AITineraryPending(quote:q,job:UUID().uuidString.lowercased(),draft:nil)
        guard persist(credential) else {message="无法保留请求凭据，未发送生成请求。";return}
        do {
            let response=try await store.api.call(AITineraryResult.self,"/api/cloud-session",method:"PUT",body:["action":"travel_generate","args":["token":token,"confirm":true]])
            guard ownerValid else{return}
            if response.status=="generated", response.price_cents==q.price_cents,var value=response.draft,value.valid {
                for i in value.events.indices {value.events[i].originalPlace=value.events[i].place;value.events[i].keep=true}
                var record=credential;record.draft=value
                guard persist(record) else {message="生成结果尚未能保存到本机，请核对同一请求。";return}
                draft=value;return
            }
            if ["failed","insufficient","expired","invalid"].contains(response.status) {
                clearPending()
                message = response.status=="insufficient" ? "潼币不足，目前没有充值渠道。如需潼币请联系站长，然后重新报价。" : "本次请求无法继续，请重新报价。"
            } else { message="暂时无法核对生成结果，请稍后核对同一请求。" }
        } catch {message="网络或服务暂时异常。请使用「核对生成结果」，不要重新购买。"}
    }
    private func saveDraft() async {
        guard !busy,ownerValid,var p=pending,let d=draft,d.valid else{return}
        busy=true;defer{busy=false};message=""
        p.draft=d;p.saving=true
        guard persist(p) else {message="本地凭据写入失败，未发起保存。";return}
        do {
            let response=try await store.api.tripCall(TripOperation.self,op:"save_draft",p:d.payload(job:p.job))
            guard ownerValid else{return}
            guard response.status=="ok",let id=response.id,UUID(uuidString:id) != nil else {message="暂时无法核对保存结果，请重试同一请求。";return}
            clearPending();done()
        } catch {message="保存结果暂时无法核对。请重试，不会重复创建行程。"}
    }
}

struct TripCreateView:View{
 @ObservedObject var store:Store;let done:()->Void;@Environment(\.dismiss) private var dismiss;@State private var title="";@State private var start=Date();@State private var end=Date();@State private var busy=false;@State private var note=""
 var body:some View{NavigationStack{Form{Section("行程信息"){TextField("旅行名称",text:$title);DatePicker("开始日期",selection:$start,displayedComponents:.date);DatePicker("结束日期",selection:$end,in:Calendar.current.startOfDay(for:start)...,displayedComponents:.date)};if !note.isEmpty{Text(note).foregroundStyle(themeDanger)};if busy{ProgressView()}}.tongThemeList().navigationTitle("新建行程").onChange(of:start){_,d in if d>end{end=d}}.toolbar{ToolbarItem(placement:.cancellationAction){Button("取消"){dismiss()}.disabled(busy)};ToolbarItem(placement:.confirmationAction){Button("创建"){Task{await save()}}.disabled(busy||title.trimmingCharacters(in:.whitespaces).isEmpty)}}}.interactiveDismissDisabled(busy)}
 func save()async{guard !busy else{return};busy=true;defer{busy=false};do{let d=try await store.api.tripCall(TripOperation.self,op:"create",p:["title":title.trimmingCharacters(in:.whitespacesAndNewlines),"start":tripDate(start),"end":tripDate(end)]);guard d.status=="ok" else{throw APIError(code:0,detail:"无法创建："+d.status)};done()}catch{note=error.localizedDescription}}
}
struct TripDetailView:View{
 @ObservedObject var store:Store;let summary:TripSummary;@State private var current:TripDetail?;@State private var note="";@State private var busy=false;@State private var adding=false;@State private var editing:TripEvent?;@State private var invite=""
 var canEdit:Bool{(current?.role ?? summary.role) != "viewer"}
 var groups:[String]{Array(Set((current?.events ?? []).map(\.day))).sorted()}
 var body:some View{List{Section{VStack(alignment:.leading,spacing:7){Text(current?.title ?? summary.title).font(.title2.bold());Text(summary.start+" 至 "+summary.end+" · "+summary.roleLabel).font(.caption).foregroundStyle(.secondary)}.padding(.vertical,8);if busy{ProgressView()};if !note.isEmpty{Text(note).foregroundStyle(.secondary)};if !invite.isEmpty{ShareLink(item:invite){Label("分享邀请码："+invite,systemImage:"square.and.arrow.up")}}};if groups.isEmpty && !busy{ContentUnavailableView("暂无安排",systemImage:"calendar.badge.plus",description:Text(canEdit ? "点击右上角添加安排。":"此行程暂无安排。"))};ForEach(groups,id:\.self){day in Section(day){ForEach((current?.events ?? []).filter{$0.day==day}.sorted{$0.at<$1.at}){event in VStack(alignment:.leading,spacing:7){HStack{Text(event.at).font(.subheadline.bold()).foregroundStyle(plum);Text(event.place).font(.headline);Spacer();if canEdit{Button{editing=event}label:{Image(systemName:"pencil.circle")}.buttonStyle(.plain)}};if let note=event.note,!note.isEmpty{Text(note).font(.subheadline).foregroundStyle(.secondary)};if let map=event.map,let url=URL(string:map),["https","http"].contains(url.scheme ?? ""){Link("打开地图",destination:url).font(.footnote)}}.padding(.vertical,5)}}}}.tongThemeList().navigationTitle("旅行计划").navigationBarTitleDisplayMode(.inline).toolbar{if canEdit{ToolbarItem(placement:.topBarTrailing){Menu{Button("添加安排",systemImage:"plus"){adding=true};if summary.role=="owner"{Button("生成邀请码",systemImage:"person.badge.plus"){Task{await generateCode()}}}}label:{Image(systemName:"plus.circle.fill").font(.title2)}}}}.task{await load()}.refreshable{await load()}.sheet(isPresented:$adding){TripEventEditor(store:store,summary:summary,event:nil){adding=false;Task{await load()}}}.sheet(item:$editing){event in TripEventEditor(store:store,summary:summary,event:event){editing=nil;Task{await load()}}}}
 func load()async{guard !busy else{return};busy=true;defer{busy=false};if current==nil{current=store.cached(TripDetail.self,"trip/"+summary.id)};do{let d=try await store.api.tripCall(TripDetail.self,op:"get",p:["id":summary.id]);guard d.status=="ok" else{throw APIError(code:0,detail:"无法读取此行程："+d.status)};current=d;note=""}catch{note=error.localizedDescription}}
 func generateCode()async{do{let d=try await store.api.tripCall(TripOperation.self,op:"code",p:["id":summary.id]);guard d.status=="ok",let c=d.code,c.count==6 else{throw APIError(code:0,detail:"无法生成邀请码。")};invite=c}catch{note=error.localizedDescription}}
}
struct TripEventEditor:View{
 @ObservedObject var store:Store;let summary:TripSummary;let event:TripEvent?;let done:()->Void;@Environment(\.dismiss) private var dismiss;@State private var day=Date();@State private var time=Date();@State private var place="";@State private var map="";@State private var text="";@State private var busy=false;@State private var note=""
 var body:some View{NavigationStack{Form{Section("安排"){DatePicker("日期",selection:$day,in:(fromTripDate(summary.start) ?? .distantPast)...(fromTripDate(summary.end) ?? .distantFuture),displayedComponents:.date);DatePicker("时间",selection:$time,displayedComponents:.hourAndMinute);TextField("目的地",text:$place);TextField("地图分享链接（选填）",text:$map).keyboardType(.URL).textInputAutocapitalization(.never);TextField("备注（选填）",text:$text,axis:.vertical).lineLimit(2...5)};if !note.isEmpty{Text(note).foregroundStyle(themeDanger)};if busy{ProgressView()}}.tongThemeList().navigationTitle(event==nil ? "添加安排":"编辑安排").toolbar{ToolbarItem(placement:.cancellationAction){Button("取消"){dismiss()}.disabled(busy)};ToolbarItem(placement:.confirmationAction){Button("保存"){Task{await save()}}.disabled(busy||place.trimmingCharacters(in:.whitespaces).isEmpty)}}.onAppear{day=fromTripDate(event?.day ?? summary.start) ?? Date();if let e=event{place=e.place;map=e.map ?? "";text=e.note ?? "";let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="HH:mm";time=f.date(from:e.at) ?? Date()}}}.interactiveDismissDisabled(busy)}
 func save()async{guard !busy else{return};if !map.isEmpty{guard let u=URL(string:map),["https","http"].contains(u.scheme ?? ""),u.host != nil else{note="请输入有效的地图链接。";return}};busy=true;defer{busy=false};do{var p:[String:Any]=["id":summary.id,"day":tripDate(day),"at":tripTime(time),"place":place.trimmingCharacters(in:.whitespacesAndNewlines),"map":map.trimmingCharacters(in:.whitespacesAndNewlines),"note":text];if let e=event,let rev=e.rev{p["event"]=e.id;p["rev"]=rev};let d=try await store.api.tripCall(TripOperation.self,op:"save",p:p);guard d.status=="ok" else{throw APIError(code:0,detail:"保存未成功："+d.status)};done()}catch{note=error.localizedDescription}}
}
struct AlbumCategory:Decodable,Identifiable{let id:String;let title:String;let visibility:String?}
struct AlbumPhoto:Decodable,Identifiable{let id:String;let album_id:String;let title:String;let caption:String?;let status:String?}
struct AlbumResult:Decodable{let albums:[AlbumCategory];let photos:[AlbumPhoto]}
struct AlbumNativeView:View{
 @ObservedObject var store:Store;@State private var result:AlbumResult?;@State private var category="all";@State private var search="";@State private var loading=false;@State private var note="";@State private var selected:AlbumPhoto?
 var filtered:[AlbumPhoto]{(result?.photos ?? []).filter{($0.status=="published" || $0.status==nil) && (category=="all" || $0.album_id==category) && (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || ($0.caption ?? "").localizedCaseInsensitiveContains(search))}}
 var body:some View{ScrollView{VStack(alignment:.leading,spacing:12){ScrollView(.horizontal,showsIndicators:false){HStack{ForEach([AlbumCategory(id:"all",title:"全部",visibility:nil)]+(result?.albums ?? [])){a in Button{category=a.id}label:{Text(a.title).font(.subheadline).padding(10).foregroundStyle(category==a.id ? Color.white:themeInk).background(category==a.id ? themeAction:themeSurface,in:Capsule())}.buttonStyle(.plain)}}};if loading{ProgressView("加载相册…").frame(maxWidth:.infinity).padding()};if !note.isEmpty{Text(note).font(.footnote).foregroundStyle(.secondary)};if filtered.isEmpty && !loading{ContentUnavailableView("没有匹配照片",systemImage:"photo.on.rectangle")};LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:12){ForEach(filtered){p in Button{selected=p}label:{VStack(alignment:.leading,spacing:6){CachedRemoteImage(url:albumURL(p.id,true),fit:false).background(paper).frame(height:135).clipped().clipShape(RoundedRectangle(cornerRadius:12));Text(p.title).font(.subheadline.bold()).lineLimit(2).foregroundStyle(themeInk);if let c=p.caption{Text(c).font(.caption).lineLimit(2).foregroundStyle(.secondary)}}.frame(maxWidth:.infinity,alignment:.leading).padding(9).background(themeSurface,in:RoundedRectangle(cornerRadius:16))}.buttonStyle(.plain)}}}.padding(14)}.tongThemeScreen().navigationTitle("相册").searchable(text:$search,prompt:"搜索照片").refreshable{await load()}.task{await load()}.sheet(item:$selected){p in NavigationStack{VStack{CachedRemoteImage(url:albumURL(p.id,false),fit:true);Text(p.caption ?? "").font(.subheadline).padding()}.navigationTitle(p.title).navigationBarTitleDisplayMode(.inline).toolbar{ToolbarItem(placement:.confirmationAction){Button("完成"){selected=nil}}}}}}
 func albumURL(_ id:String,_ thumb:Bool)->URL?{var c=URLComponents(string:TongAPI.site+"/api/album");c?.queryItems=[URLQueryItem(name:"photo",value:id)]+(thumb ? [URLQueryItem(name:"thumb",value:"1")]:[]);return c?.url}
 func load()async{guard !loading else{return};loading=true;defer{loading=false};if result==nil{result=store.cached(AlbumResult.self,"album")};do{result=try await store.api.call(AlbumResult.self,"/api/album",cacheKey:"album");note=""}catch{note=error.localizedDescription}}
}

struct CoinEntry:Codable{let kind:String;let delta:Int;let created_at:String}
struct PreciseCoinEntry:Codable{let kind:String;let delta_quanta:String;let created_at:String}
private struct WalletDisplayRow{let kind:String;let created_at:String;let amount:String;let positive:Bool}
private func coinQuanta(_ value:String, signed:Bool=false)->String?{
    guard value.range(of:"^[-+]?\\d{1,24}$",options:.regularExpression) != nil,
          let exact=Decimal(string:value,locale:Locale(identifier:"en_US_POSIX")) else{return nil}
    let negative=exact < 0
    guard signed || !negative else{return nil}
    let absolute=negative ? -exact:exact
    var scaled=absolute / Decimal(36_000_000_000_000 as Int64)
    var rounded=Decimal(); NSDecimalRound(&rounded,&scaled,4,.down)
    let formatter=NumberFormatter();formatter.locale=Locale(identifier:"zh_CN");formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator=true;formatter.minimumFractionDigits=0;formatter.maximumFractionDigits=4
    let shown=formatter.string(from:NSDecimalNumber(decimal:rounded)) ?? NSDecimalNumber(decimal:rounded).stringValue
    let sign=signed && exact != 0 ? (negative ? "-":"+"):""
    return sign + (signed && absolute > 0 && rounded==0 ? "<0.0001":shown)
}
private func preciseBalance(_ a:Account)->String?{
    if let q=a.balance_quanta,let value=coinQuanta(q){return value}
    if let c=a.balance_cents{return coins(c)}
    return nil
}
private func preciseHistory(_ a:Account)->[WalletDisplayRow]{
    if let rows=a.wallet_history{return rows.compactMap{r in guard let value=coinQuanta(r.delta_quanta,signed:true)else{return nil};return WalletDisplayRow(kind:r.kind,created_at:r.created_at,amount:value,positive:!value.hasPrefix("-"))}}
    return (a.history ?? []).map{r in WalletDisplayRow(kind:r.kind,created_at:r.created_at,amount:(r.delta>0 ? "+":"")+coins(r.delta),positive:r.delta>=0)}
}
struct CheckinResult:Decodable{let status:String;let award_cents:Int?;let streak:Int?;let bonus_cents:Int?;let day:String?}
func coins(_ v:Int)->String{String(format:"%.2f",Double(v)/100)}
struct MeView:View{
 @ObservedObject var store:Store;@State private var confirm=false;@State private var checking=false;@State private var note=""
 var body:some View{NavigationStack{List{if let a=store.account{Section{NavigationLink{NativeProfile(store:store,handle:a.username)}label:{HStack(spacing:15){Avatar(name:a.nickname,username:a.username);VStack(alignment:.leading){Text(a.nickname).font(.title2.bold());Text("@"+a.username).foregroundStyle(.secondary)}}.padding(.vertical,8)};HStack{Label("会员",systemImage:"crown");Spacer();Text(a.permanent_member==true ? "永久会员":a.member==true ? "会员":"普通用户").foregroundStyle(.secondary)};HStack{Label("潼币",systemImage:"circle.hexagongrid");Spacer();if let balance=preciseBalance(a){Text(balance).fontWeight(.semibold)}else{Text("暂未取得").foregroundStyle(.secondary)}};Button{Task{await checkin()}}label:{HStack{Label("每日签到",systemImage:"calendar.badge.checkmark");Spacer();if checking{ProgressView()}}}.disabled(checking);if !note.isEmpty{Text(note).font(.footnote).foregroundStyle(.secondary)}};Section("潼币流水"){if !preciseHistory(a).isEmpty{ForEach(Array(preciseHistory(a).enumerated()),id:\.offset){_,entry in HStack{VStack(alignment:.leading,spacing:4){Text(kind(entry.kind));Text(String(entry.created_at.prefix(10))).font(.caption).foregroundStyle(.secondary)};Spacer();Text(entry.amount).foregroundStyle(entry.positive ? themeSuccess:themeInk).monospacedDigit()}}}else{Text("暂无记录").foregroundStyle(.secondary)}}};Section{Button("退出登录",role:.destructive){confirm=true}};Section{Text("潼Chat iOS · 开发预览 "+(Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "—")+" · Build "+(Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "—")).foregroundStyle(.secondary)}}.tongThemeList().navigationTitle("我").refreshable{await refresh()}.confirmationDialog("确认退出当前账号？",isPresented:$confirm){Button("退出登录",role:.destructive){Task{await store.logout()}}}}}
 func refresh()async{do{store.rememberAccount(try await store.api.account())}catch{note=error.localizedDescription}}
 func checkin()async{guard !checking else{return};checking=true;defer{checking=false};do{let r=try await store.api.call(CheckinResult.self,"/api/cloud-session",method:"PUT",body:["action":"bowen_daily_checkin","args":[:]]);if r.status=="claimed",let n=r.award_cents,let count=r.streak{note="签到成功 +\(coins(n)) 潼币，连续 \(count) 天。"}else{note="签到状态："+(r.status=="already_claimed" || r.status=="already" ? "今日已签到":r.status)};await refresh()}catch{note=error.localizedDescription}}
 func kind(_ k:String)->String{["transfer_in":"收到潼币转账","transfer_out":"潼币转账","daily_checkin":"每日签到","welcome":"注册赠送","owner_set":"站长调整","cloud_asr":"云端语音识别","cloud_translation":"云端翻译","refund":"用量退回","calendar_sync":"日历备忘云同步","pdf_word":"PDF 转 Word","travel_generation":"一键生成行程","referral_verified_visit":"分享访问奖励","travel_share_save":"行程分享保存","referral_share_proof":"分享截图奖励","referral_registration_inviter":"邀请注册奖励","referral_registration_new":"受邀注册奖励"][k] ?? "潼币变动"}
}

enum PDFTool: String, CaseIterable, Identifiable, Sendable {
    case merge = "合并 PDF", extract = "提取 PDF 页码", photos = "照片转 PDF", word = "PDF 转 Word"
    var id: String { rawValue }
}

struct PDFWordPagePreview: Sendable {
    let text: String?
    let image: Data?
    let width: Int
    let height: Int
    var isImage: Bool { image != nil }
}

struct PDFWordDraft: Sendable {
    let url: URL
    let digest: String
    let sourceDigest: String
    let previews: [PDFWordPagePreview]
    let sourceName: String
    var pages: Int { previews.count }
    var imagePages: Int { previews.filter(\.isImage).count }
    var manyImages: Bool { imagePages >= 5 }
    // This native DOCX preserves editable paragraphs and picture-only pages,
    // not reconstructed tables or multi-column structures; do not charge that surcharge.
    var structured: Bool { false }
    func arguments(job: String, price: Int) -> [String: Any] {
        ["job": job, "pages": pages, "many_images": manyImages,
         "structured": structured, "expected_cents": price]
    }
}

struct PDFWordQuote: Decodable {
    let status: String
    let actor: String?
    let cost_cents: Int?
    let replayed: Bool?
    static func valid(_ cents: Int) -> Bool { (20...240).contains(cents) && cents % 20 == 0 }
}

struct PDFWordTicket: Codable, Equatable, Sendable {
    enum State: String, Codable, Sendable { case pending, paid, unpaid, priceChanged }
    let owner: String
    let actor: String
    let job: String
    let expectedCents: Int
    let pages: Int
    let manyImages: Bool
    let structured: Bool
    let digest: String
    let sourceName: String
    var state: State
    var arguments: [String: Any] {
        ["job": job, "pages": pages, "many_images": manyImages, "structured": structured,
         "expected_cents": expectedCents, "actor": actor]
    }
}

enum PDFWordJournal {
    // Pending transactions and their already-built result are private to the account.
    // Do not use the evictable cache for transactions; do not expose output to Files.
    static func root(_ owner: String) throws -> URL {
        guard !owner.isEmpty else { throw PDFLocal.error("请先登录。") }
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
                       in: .userDomainMask, appropriateFor: nil, create: true)
        var folder = base.appendingPathComponent("TongChat", isDirectory: true)
            .appendingPathComponent("PDFWord", isDirectory: true)
            .appendingPathComponent(DiskCache.hash(owner.lowercased()), isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                  attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        var values = URLResourceValues(); values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        return folder
    }
    static func recordURL(_ owner: String) throws -> URL {
        try root(owner).appendingPathComponent("pending.json")
    }
    static func outputURL(_ ticket: PDFWordTicket) throws -> URL {
        guard UUID(uuidString: ticket.job)?.uuidString.lowercased() == ticket.job
        else { throw PDFLocal.error("支付凭据无效。") }
        return try root(ticket.owner).appendingPathComponent("潼Chat-" + ticket.job.prefix(8) + ".docx")
    }
    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    static func validateFile(_ ticket: PDFWordTicket) throws -> URL {
        let file = try outputURL(ticket)
        let bytes = try Data(contentsOf: file, options: .mappedIfSafe)
        guard bytes.starts(with: [UInt8(0x50), 0x4b, 0x03, 0x04]), hash(bytes) == ticket.digest else {
            throw PDFLocal.error("本地成品校验失败。请联系站长核对交易，勿重复付款。")
        }
        return file
    }
    static func read(_ owner: String) throws -> PDFWordTicket? {
        guard !owner.isEmpty else { return nil }
        let file = try recordURL(owner)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        let ticket = try JSONDecoder().decode(PDFWordTicket.self, from: Data(contentsOf: file))
        guard ticket.owner == owner, UUID(uuidString: ticket.actor) != nil,
              PDFWordQuote.valid(ticket.expectedCents), (1...100).contains(ticket.pages)
        else { throw PDFLocal.error("本地交易记录不完整，暂不能发起新付款。") }
        return ticket
    }
    static func store(_ ticket: PDFWordTicket) throws {
        let data = try JSONEncoder().encode(ticket)
        let file = try recordURL(ticket.owner)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        guard try read(ticket.owner) == ticket else { throw PDFLocal.error("无法安全保存交易凭据。") }
    }
    static func stableJob(actor: String, draft: PDFWordDraft) -> String {
        let key = "tongchat.ios.pdf-word.v1." + actor.lowercased() + "." + draft.sourceDigest
            + "." + String(draft.pages) + "." + String(draft.manyImages) + "." + String(draft.structured)
        let h = Array(DiskCache.hash(key))
        return String(h[0..<8]) + "-" + String(h[8..<12]) + "-4" + String(h[13..<16])
            + "-8" + String(h[17..<20]) + "-" + String(h[20..<32])
    }
    static func stage(_ draft: PDFWordDraft, owner: String, actor: String, cents: Int) throws -> PDFWordTicket {
        guard try read(owner) == nil else { throw PDFLocal.error("请先处理已有的 Word 下载交易。") }
        let ticket = PDFWordTicket(owner: owner, actor: actor, job: stableJob(actor: actor, draft: draft),
                    expectedCents: cents, pages: draft.pages, manyImages: draft.manyImages,
                    structured: draft.structured, digest: draft.digest, sourceName: draft.sourceName, state: .pending)
        let data = try Data(contentsOf: draft.url, options: .mappedIfSafe)
        guard hash(data) == draft.digest else { throw PDFLocal.error("本地预览成品已失效，请重新生成。") }
        let file = try outputURL(ticket)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        do {
            _ = try validateFile(ticket)
            try store(ticket)
        } catch {
            // No network payment has been started yet.
            try? FileManager.default.removeItem(at: file)
            throw error
        }
        return ticket
    }
    static func clear(_ ticket: PDFWordTicket) throws {
        // An uncertain payment must remain recoverable. It cannot silently be discarded.
        guard ticket.state != .pending, try read(ticket.owner) == ticket else {
            throw PDFLocal.error("交易还需核对，暂不能删除。")
        }
        try FileManager.default.removeItem(at: recordURL(ticket.owner))
        try? FileManager.default.removeItem(at: outputURL(ticket))
    }
}

struct PDFToolsView: View {
    @ObservedObject var store: Store
    @State private var mode: PDFTool = .merge
    @State private var importer = false
    @State private var inputs: [URL] = []
    @State private var photos: [PhotosPickerItem] = []
    @State private var pages = ""
    @State private var busy = false
    @State private var note = ""
    @State private var output: URL?
    @State private var draft: PDFWordDraft?
    @State private var quoted: PDFWordQuote?
    @State private var ticket: PDFWordTicket?
    @State private var previewIndex = 0
    @State private var confirm = false
    @State private var clearConfirm = false
    @State private var journalBlocked = false

    var body: some View {
        Form {
            Section("选择功能") {
                Picker("功能", selection: $mode) {
                    ForEach(PDFTool.allCases) { Text($0.rawValue).tag($0) }
                }
                .disabled(busy)
                .onChange(of: mode) { _, _ in resetInputs(); if mode == .word { restoreTicket() } }
            }
            if mode == .word {
                wordSection
            } else {
                fileSection
                Section {
                    Button { Task { await processFree() } } label: {
                        HStack { Text("开始处理"); Spacer(); if busy { ProgressView() } }
                    }
                    .disabled(busy || (mode == .photos ? photos.isEmpty : inputs.isEmpty))
                    if let output { ShareLink(item: output) { Label("保存或分享成品", systemImage: "square.and.arrow.up") } }
                    Text("全部在设备上离线处理，不上传文件、不扣潼币。").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if !note.isEmpty {
                Section { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .tongThemeList()
        .navigationTitle("PDF 工具")
        .fileImporter(isPresented: $importer, allowedContentTypes: [.pdf], allowsMultipleSelection: mode == .merge) { result in
            do {
                guard !busy, mode != .word || (ticket == nil && !journalBlocked) else { return }
                inputs = try result.get(); clearDraft(); output = nil; note = ""
            } catch { note = error.localizedDescription }
        }
        .task { restoreTicket() }
        .onChange(of: store.scope) { _, _ in
            clearDraft(); inputs = []; output = nil; note = ""; restoreTicket()
        }
        .confirmationDialog("确认支付后导出 Word？", isPresented: $confirm, titleVisibility: .visible) {
            if let cents = ticket?.expectedCents ?? quoted?.cost_cents {
                Button("确认支付 \(coins(cents)) 潼币") { Task { await beginPurchase() } }
            }
            Button("取消", role: .cancel) {}
        } message: { Text("本次按最终价格扣费，同一笔交易只核对一次；已经扣费的任务可重复下载。") }
        .confirmationDialog("清除本机下载记录？", isPresented: $clearConfirm, titleVisibility: .visible) {
            Button("清除", role: .destructive) {
                do {
                    if let ticket { try PDFWordJournal.clear(ticket) }
                    ticket = nil; output = nil; clearDraft(); inputs = []; note = ""
                } catch { note = error.localizedDescription }
            }
            Button("取消", role: .cancel) {}
        } message: { Text("仅删除本机暂存的 Word 文件与已核对记录，不会改变账户余额。请先保存需要的文件。") }
    }

    var fileSection: some View {
        Section("文件") {
            if mode == .photos {
                PhotosPicker(selection: $photos, maxSelectionCount: 30, matching: .images) {
                    Label("选择照片（\(photos.count)）", systemImage: "photo.on.rectangle")
                }.disabled(busy)
            } else {
                Button { importer = true } label: {
                    Label(mode == .merge ? "选择多个 PDF 文件" : "选择 PDF 文件", systemImage: "doc.badge.plus")
                }.disabled(busy)
                ForEach(inputs, id: \.self) { Text($0.lastPathComponent).font(.subheadline) }
                if mode == .extract {
                    TextField("页码，例如 1,3-5", text: $pages).textInputAutocapitalization(.never).disabled(busy)
                }
            }
        }
    }

    @ViewBuilder var wordSection: some View {
        if let ticket {
            Section("Word 下载记录") {
                Text(ticket.sourceName).font(.headline)
                Text("最终价格：\(coins(ticket.expectedCents)) 潼币")
                if ticket.state == .paid {
                    Label("支付已确认，可重复保存，不会重复扣费。", systemImage: "checkmark.circle")
                        .foregroundStyle(themeSuccess)
                    if let file = try? PDFWordJournal.validateFile(ticket) {
                        ShareLink(item: file) { Label("保存或分享 Word", systemImage: "square.and.arrow.up") }
                    } else {
                        Text("本地 Word 文件已失效，请联系站长核对交易。").foregroundStyle(.secondary)
                    }
                    Button("清除已完成记录") { clearConfirm = true }.disabled(busy)
                } else if ticket.state == .priceChanged {
                    Text("价格已变化，本次未扣费，请清除这条记录后重新预览报价。").foregroundStyle(.secondary)
                    Button("清除未支付记录") { clearConfirm = true }.disabled(busy)
                } else if ticket.state == .unpaid {
                    Label("本次未扣费。", systemImage: "info.circle")
                    Button("再次确认支付 \(coins(ticket.expectedCents)) 潼币") { confirm = true }.disabled(busy)
                    Button("清除未支付记录") { clearConfirm = true }.disabled(busy)
                } else {
                    Text("支付结果待核对。使用同一笔交易重试，不会重复扣费。").foregroundStyle(.secondary)
                    Button { Task { await recoverPurchase() } } label: {
                        HStack { Label("重新核对本次支付", systemImage: "arrow.clockwise"); Spacer(); if busy { ProgressView() } }
                    }.disabled(busy)
                }
            }
        } else if journalBlocked {
            Section { Text("本机有无法读取的交易记录。为防重复扣费，暂时禁止新付款；其他离线 PDF 工具仍可用。") }
        } else {
            fileSection
            Section("免费预览") {
                Button { Task { await prepareWord() } } label: {
                    HStack { Text("生成免费 Word 预览"); Spacer(); if busy { ProgressView() } }
                }.disabled(busy || inputs.isEmpty)
                if let draft {
                    Text("共 \(draft.pages) 页 · \(draft.pages - draft.imagePages) 页可编辑文字 · \(draft.imagePages) 页保留原图")
                        .font(.subheadline)
                    Picker("预览页", selection: $previewIndex) {
                        ForEach(0..<draft.pages, id: \.self) { index in Text("第 \(index + 1) 页").tag(index) }
                    }
                    if draft.previews.indices.contains(previewIndex) {
                        let page = draft.previews[previewIndex]
                        if let data = page.image, let img = UIImage(data: data) {
                            Image(uiImage: img).resizable().scaledToFit().frame(maxHeight: 420)
                            Text("本页按原图保留，不做 OCR。").font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text(String((page.text ?? "").prefix(4000))).font(.body).frame(maxWidth: .infinity, alignment: .leading)
                            if (page.text?.count ?? 0) > 4000 { Text("此页预览已截断，导出的 Word 保留完整文字。").font(.caption).foregroundStyle(.secondary) }
                            Text("预览文字可编辑，Word 分页与字体可能重新排版。").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if let cents = quoted?.cost_cents, quoted?.status == "quoted" {
                        Text("最终价格：\(coins(cents)) 潼币").font(.headline)
                        Button("确认支付并导出 Word") { confirm = true }.disabled(busy)
                    } else {
                        Button("查看最终价格（不扣费）") { Task { await requestQuote() } }.disabled(busy || store.scope.isEmpty)
                        if store.scope.isEmpty { Text("预览免费；登录后才可查询最终价格和确认下载。").font(.footnote) }
                    }
                }
                Text("支持 1–100 页、30 MB 内 PDF。混合 PDF 的文字页可编辑、图片页保留原样；纯图片 PDF 不支持 OCR，不扣费。文件全部在本机处理；确认付款后才提供 Word 下载。复杂表格、多栏及文字页中的嵌入图片暂不保证完整保留。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    func clearDraft() {
        if let draft { try? FileManager.default.removeItem(at: draft.url) }
        draft = nil; quoted = nil; previewIndex = 0
    }

    func resetInputs() {
        inputs = []; photos = []; pages = ""; output = nil; note = ""; clearDraft()
    }

    func restoreTicket() {
        ticket = nil; journalBlocked = false
        do { ticket = try PDFWordJournal.read(store.scope) }
        catch { journalBlocked = true; note = error.localizedDescription }
    }

    func processFree() async {
        guard !busy, mode != .word else { return }
        busy = true; defer { busy = false }; output = nil; note = ""
        do {
            let selected = mode
            if selected == .photos {
                var imageData: [Data] = []
                for p in photos {
                    guard let bytes = try await p.loadTransferable(type: Data.self) else { throw PDFLocal.error("图片无法读取。") }
                    imageData.append(bytes)
                }
                let bytes = imageData
                output = try await Task.detached { try PDFLocal.photos(bytes) }.value
            } else {
                let paths = inputs, selection = pages
                output = try await Task.detached { try PDFLocal.process(paths, mode: selected, selection: selection) }.value
            }
            note = "已生成，可保存到文件或分享。"
        } catch { note = error.localizedDescription }
    }

    func prepareWord() async {
        guard !busy, mode == .word, ticket == nil, !journalBlocked, let url = inputs.first else { return }
        busy = true; defer { busy = false }; clearDraft(); note = "正在本机读取文字并保留图片页…"
        let scope = store.scope
        do {
            let made = try await Task.detached { try PDFLocal.prepareWord(url) }.value
            guard store.scope == scope, mode == .word else { try? FileManager.default.removeItem(at: made.url); return }
            draft = made; previewIndex = 0; note = "预览已完成，尚未扣费。"
        } catch { note = error.localizedDescription + " 尚未扣费。" }
    }

    func requestQuote() async {
        guard !busy, let draft, !store.scope.isEmpty, ticket == nil, !journalBlocked else { return }
        busy = true; defer { busy = false }; quoted = nil
        let scope = store.scope
        do {
            let readiness = try await store.api.call(PDFWordQuote.self, "/api/cloud-session", method: "PUT",
                                body: ["action": "pdf_word_status", "args": [:]])
            guard readiness.status == "ready", store.scope == scope else {
                note = "付费下载暂未开放，预览不会扣费。"; return
            }
            let result = try await store.api.call(PDFWordQuote.self, "/api/cloud-session", method: "PUT",
                        body: ["action": "pdf_word_quote",
                               "args": draft.arguments(job: UUID().uuidString.lowercased(), price: 20)])
            guard store.scope == scope, self.draft?.digest == draft.digest else { return }
            guard result.status == "quoted", let actor = result.actor, UUID(uuidString: actor) != nil,
                  let cents = result.cost_cents, PDFWordQuote.valid(cents) else {
                note = "暂时无法查看最终价格，不会扣费。"; return
            }
            quoted = result; note = "已取得最终价格，请确认后支付。"
        } catch { note = "暂时无法查看最终价格，不会扣费。" }
    }

    func beginPurchase() async {
        guard !busy, !journalBlocked else { return }
        if var record = ticket, record.state == .unpaid {
            do { record.state = .pending; try PDFWordJournal.store(record); ticket = record; await charge(record) }
            catch { note = "无法保存凭据，未发起付款。" }
            return
        }
        guard ticket == nil, let draft, let quote = quoted, quote.status == "quoted",
              let actor = quote.actor, let price = quote.cost_cents, PDFWordQuote.valid(price),
              !store.scope.isEmpty, store.api.cacheScope == store.scope else { return }
        do {
            let staged = try PDFWordJournal.stage(draft, owner: store.scope, actor: actor, cents: price)
            ticket = staged; clearDraft(); await charge(staged)
        } catch { note = "无法保存本机 Word 或交易凭据，未扣费。" }
    }

    func recoverPurchase() async {
        guard !busy, let record = ticket, record.state == .pending else { return }
        await charge(record)
    }

    func charge(_ record: PDFWordTicket) async {
        guard !busy, record.owner == store.scope, store.api.cacheScope == record.owner, record.state == .pending else {
            note = "请登录原账号核对本次支付。"; return
        }
        busy = true; defer { busy = false }; note = "正在核对本次支付…"
        do {
            _ = try PDFWordJournal.validateFile(record)
            // The backend web_charge variant additionally enforces the actor UUID from the quote.
            // It uses the same idempotent native PDF Word ledger RPC; no document bytes are sent.
            let result = try await store.api.call(PDFWordQuote.self, "/api/cloud-session", method: "PUT",
                       body: ["action": "pdf_word_web_charge", "args": record.arguments])
            var next = record
            if result.status == "paid", result.cost_cents == record.expectedCents {
                next.state = .paid
                try PDFWordJournal.store(next)
                if store.scope == record.owner {
                    ticket = next; note = "支付已核对成功，可以保存或分享 Word。"
                    if let a = try? await store.api.account(), store.scope == record.owner, a.username == record.owner {
                        store.rememberAccount(a)
                    }
                }
                return
            }
            // A terminal insufficient/quote_changed reply for the exact idempotency key
            // indicates no payment for that request. Never treat timeouts or 401 as failure.
            if ["insufficient", "quote_changed"].contains(result.status) {
                next.state = result.status == "quote_changed" ? .priceChanged : .unpaid; try PDFWordJournal.store(next)
                if store.scope == record.owner {
                    ticket = next
                    note = result.status == "insufficient" ? "潼币余额不足，未扣费。" : "价格已变化，本次未扣费；请清除这条记录后重新查看报价。"
                }
                return
            }
            if store.scope == record.owner {
                note = result.status == "account_changed" || result.status == "login"
                     ? "请登录原账号核对本次支付。"
                     : "支付结果待核对。保留同一笔交易，不会重复扣费。"
            }
        } catch {
            if store.scope == record.owner {
                note = "支付结果待核对，或本地文件无法读取。保留交易凭据，请核对同一笔交易；不会重复扣费。"
            }
        }
    }
}

enum PDFLocal {
    static func error(_ text: String) -> APIError { APIError(code: 0, detail: text) }
    static func temp(_ ext: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("潼Chat-" + UUID().uuidString.prefix(8) + "." + ext)
    }
    static func open(_ url: URL) throws -> PDFDocument {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let doc = PDFDocument(data: try Data(contentsOf: url)), !doc.isLocked, doc.pageCount > 0
        else { throw error("无法读取文件，可能受密码保护。") }
        return doc
    }
    static func indexes(_ s: String, count: Int) throws -> [Int] {
        var out: [Int] = []
        let parts = s.replacingOccurrences(of: "，", with: ",").split(separator: ",")
        guard !parts.isEmpty else { throw error("请输入页码，例如 1,3-5。") }
        for part in parts {
            let list = part.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "-")
            guard (1...2).contains(list.count), let low = Int(list[0]), let high = Int(list.last ?? ""),
                  low >= 1, high >= low, high <= count else { throw error("页码范围超出文件或格式错误。") }
            for n in low...high where !out.contains(n - 1) { out.append(n - 1) }
        }
        return out
    }
    static func process(_ urls: [URL], mode: PDFTool, selection: String) throws -> URL {
        guard !urls.isEmpty else { throw error("请选择文件。") }
        // Word export is intentionally not exposed through the free PDF utility path.
        guard mode == .merge || mode == .extract else { throw error("请选择对应处理方式。") }
        let out = PDFDocument()
        for url in urls {
            let src = try open(url)
            let selected = mode == .extract ? try indexes(selection, count: src.pageCount) : Array(0..<src.pageCount)
            for i in selected { if let page = src.page(at: i)?.copy() as? PDFPage { out.insert(page, at: out.pageCount) } }
        }
        guard out.pageCount > 0 else { throw error("输出没有页面。") }
        let url = temp("pdf")
        guard out.write(to: url) else { throw error("无法写出 PDF 文件。") }
        return url
    }
    static func photos(_ photos: [Data]) throws -> URL {
        let images = photos.compactMap { UIImage(data: $0) }
        guard images.count == photos.count, !images.isEmpty else { throw error("部分照片无法读取。") }
        let bounds = CGRect(x: 0, y: 0, width: 595.28, height: 841.89), url = temp("pdf")
        try UIGraphicsPDFRenderer(bounds: bounds).writePDF(to: url) { context in
            for image in images {
                context.beginPage()
                let area = bounds.insetBy(dx: 20, dy: 20)
                let ratio = min(area.width / image.size.width, area.height / image.size.height)
                let rect = CGRect(x: (bounds.width - image.size.width * ratio) / 2,
                                   y: (bounds.height - image.size.height * ratio) / 2,
                                   width: image.size.width * ratio, height: image.size.height * ratio)
                image.draw(in: rect)
            }
        }
        return url
    }
    static func prepareWord(_ url: URL) throws -> PDFWordDraft {
        let scope = url.startAccessingSecurityScopedResource()
        defer { if scope { url.stopAccessingSecurityScopedResource() } }
        let info = try url.resourceValues(forKeys: [.fileSizeKey])
        if let size = info.fileSize, size > 30_000_000 { throw error("文件超过 30 MB。") }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count <= 30_000_000 else { throw error("文件超过 30 MB。") }
        guard let doc = PDFDocument(data: data), !doc.isLocked else { throw error("不支持加密或损坏的 PDF。") }
        guard (1...100).contains(doc.pageCount) else { throw error("目前仅支持 1 至 100 页的 PDF。") }

        // First read all text. Fully picture-only documents must be rejected before producing a payable draft.
        var textPages: [String?] = []
        var totalText = 0
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { throw error("第 \(i + 1) 页无法读取。") }
            let raw = page.string ?? ""
            totalText += raw.utf16.count
            guard totalText <= 2_000_000 else { throw error("文字内容过长。") }
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let visible = clean.unicodeScalars.contains {
                !CharacterSet.controlCharacters.contains($0) && !CharacterSet.whitespacesAndNewlines.contains($0)
                    && ![0x200B, 0x200C, 0x200D, 0xFEFF].contains(Int($0.value))
            }
            textPages.append(visible ? raw : nil)
        }
        guard textPages.contains(where: { $0 != nil }) else {
            throw error("这是图片 PDF，没有可编辑文字层。当前不支持 OCR。")
        }

        var pages: [PDFWordPagePreview] = []
        var pictureBytes = 0
        for i in textPages.indices {
            if let text = textPages[i] {
                pages.append(.init(text: text, image: nil, width: 0, height: 0))
            } else {
                guard let page = doc.page(at: i) else { throw error("图片页无法读取。") }
                let bounds = page.bounds(for: .cropBox)
                guard bounds.width.isFinite, bounds.height.isFinite, bounds.width > 0, bounds.height > 0
                else { throw error("图片页的页面尺寸无效。") }
                let scale = min(2, 1280 / bounds.width, 1680 / bounds.height)
                let size = CGSize(width: max(1, bounds.width * scale), height: max(1, bounds.height * scale))
                let jpg: Data = try autoreleasepool {
                    let thumb = page.thumbnail(of: size, for: .cropBox)
                    let renderer = UIGraphicsImageRenderer(size: thumb.size, format: {
                        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true; return format
                    }())
                    let white = renderer.image { context in
                        UIColor.white.setFill(); context.fill(CGRect(origin: .zero, size: thumb.size))
                        thumb.draw(in: CGRect(origin: .zero, size: thumb.size))
                    }
                    guard let bytes = white.jpegData(compressionQuality: 0.92) else { throw error("图片页无法生成。") }
                    return bytes
                }
                pictureBytes += jpg.count
                guard pictureBytes <= 64_000_000 else { throw error("图片页过大，请拆分 PDF 后再试。") }
                guard let image = UIImage(data: jpg) else { throw error("图片页无法读取。") }
                pages.append(.init(text: nil, image: jpg, width: Int(image.size.width), height: Int(image.size.height)))
            }
        }
        let output = temp("docx")
        try WordFile.write(pages: pages, to: output)
        let bytes = try Data(contentsOf: output, options: .mappedIfSafe)
        guard bytes.starts(with: [UInt8(0x50), 0x4b, 0x03, 0x04]) else { throw error("本地 Word 成品校验失败。") }
        return PDFWordDraft(url: output, digest: PDFWordJournal.hash(bytes), sourceDigest: PDFWordJournal.hash(data),
                            previews: pages, sourceName: url.lastPathComponent)
    }
}

// Standard uncompressed ZIP containing editable paragraphs and real Word image relationships.
enum WordFile {
    static func esc(_ s: String) -> String {
        let clean = String(s.unicodeScalars.filter { u in
            u.value == 9 || u.value == 10 || u.value == 13 ||
            (u.value >= 32 && u.value <= 0xD7FF) || (u.value >= 0xE000 && u.value <= 0xFFFD) ||
            (u.value >= 0x10000 && u.value <= 0x10FFFF)
        })
        return clean.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
    static let header = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
    static func paragraph(_ s: String) -> String {
        // Explicit tabs rather than invisible raw XML tabs in Word.
        let pieces = s.components(separatedBy: "\t").map { "<w:t xml:space=\"preserve\">" + esc($0) + "</w:t>" }
        return "<w:p><w:r>" + pieces.joined(separator: "<w:tab/>") + "</w:r></w:p>"
    }
    static func write(pages: [PDFWordPagePreview], to url: URL) throws {
        let types = header + "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Default Extension=\"jpeg\" ContentType=\"image/jpeg\"/><Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/></Types>"
        let root = header + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/></Relationships>"
        var body = "", relationships = "", media: [(String, Data)] = []
        for (index, page) in pages.enumerated() {
            if index > 0 { body += "<w:p><w:r><w:br w:type=\"page\"/></w:r></w:p>" }
            if let text = page.text {
                body += text.components(separatedBy: .newlines).map(paragraph).joined()
            } else if let image = page.image {
                guard page.width > 0, page.height > 0 else { throw PDFLocal.error("图片页的尺寸无效。") }
                let id = index + 1, item = "image\(id).jpeg", relation = "rId\(id)"
                media.append(("word/media/" + item, image))
                relationships += "<Relationship Id=\"\(relation)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image\" Target=\"media/\(item)\"/>"
                let ratio = min(5_740_000.0 / Double(page.width), 9_000_000.0 / Double(page.height))
                let cx = Int(Double(page.width) * ratio), cy = Int(Double(page.height) * ratio)
                body += """
                <w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="0"/></w:pPr><w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="\(cx)" cy="\(cy)"/><wp:effectExtent l="0" t="0" r="0" b="0"/><wp:docPr id="\(id)" name="PDF page \(id)"/><wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr><a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic><pic:nvPicPr><pic:cNvPr id="\(id)" name="PDF page \(id)"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="\(relation)"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="\(cx)" cy="\(cy)"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>
                """
            } else { throw PDFLocal.error("存在无法转换的 PDF 页。") }
        }
        let doc = header + """
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><w:body>
        """ + body + "<w:sectPr><w:pgSz w:w=\"11906\" w:h=\"16838\"/><w:pgMar w:top=\"1080\" w:right=\"1080\" w:bottom=\"1080\" w:left=\"1080\" w:header=\"720\" w:footer=\"720\"/></w:sectPr></w:body></w:document>"
        let rels = header + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">" + relationships + "</Relationships>"
        let items: [(String, Data)] = [("[Content_Types].xml", Data(types.utf8)), ("_rels/.rels", Data(root.utf8)),
            ("word/document.xml", Data(doc.utf8)), ("word/_rels/document.xml.rels", Data(rels.utf8))]
        try zip(items + media).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    static let crcTable: [UInt32] = (0..<256).map { i in
        var c = UInt32(i)
        for _ in 0..<8 { c = (c & 1 != 0) ? (c >> 1) ^ 0xedb88320 : c >> 1 }
        return c
    }
    static func crc(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xffffffff
        for b in data { c = crcTable[Int((c ^ UInt32(b)) & 255)] ^ (c >> 8) }
        return c ^ 0xffffffff
    }
    static func zip(_ items: [(String, Data)]) -> Data {
        var result = Data(), directory = Data()
        for (name, data) in items {
            let filename = Data(name.utf8), checksum = crc(data), offset = UInt32(result.count), len = UInt32(data.count)
            result.le32(0x04034b50); result.le16(20); result.le16(0); result.le16(0); result.le16(0); result.le16(0)
            result.le32(checksum); result.le32(len); result.le32(len); result.le16(UInt16(filename.count)); result.le16(0)
            result.append(filename); result.append(data)
            directory.le32(0x02014b50); directory.le16(20); directory.le16(20); directory.le16(0); directory.le16(0)
            directory.le16(0); directory.le16(0); directory.le32(checksum); directory.le32(len); directory.le32(len)
            directory.le16(UInt16(filename.count)); directory.le16(0); directory.le16(0); directory.le16(0)
            directory.le16(0); directory.le32(0); directory.le32(offset); directory.append(filename)
        }
        let start = UInt32(result.count); result.append(directory)
        result.le32(0x06054b50); result.le16(0); result.le16(0); result.le16(UInt16(items.count)); result.le16(UInt16(items.count))
        result.le32(UInt32(directory.count)); result.le32(start); result.le16(0); return result
    }
}
extension Data {
    mutating func le16(_ v: UInt16) { var n = v.littleEndian; Swift.withUnsafeBytes(of: &n) { append(contentsOf: $0) } }
    mutating func le32(_ v: UInt32) { var n = v.littleEndian; Swift.withUnsafeBytes(of: &n) { append(contentsOf: $0) } }
}


struct ProfileData:Codable{let username:String;let nickname:String;let selfProfile:Bool?;let is_site_owner:Bool?;let is_member:Bool?;let posts:Int?;let likes:Int?;let liked:Bool?;enum CodingKeys:String,CodingKey{case username,nickname,is_site_owner,is_member,posts,likes,liked;case selfProfile="self"}}
struct ProfileNetwork:Codable{let username:String;let following_count:Int?;let follower_count:Int?;let following:Bool?;let follows_you:Bool?;let friend:Bool?;let blocked:Bool?;let thread_id:String?}
struct NativeProfile:View{
 @ObservedObject var store:Store;let handle:String;@State private var profile:ProfileData?;@State private var network:ProfileNetwork?;@State private var busy=false;@State private var mutating=false;@State private var note="";@State private var showRequest=false;@State private var chatID:String?;@State private var editAvatar=false;@State private var previewPosts:[Moment]=[]
 var body:some View{ScrollView{VStack(spacing:16){VStack(spacing:12){Avatar(name:profile?.nickname ?? handle,username:handle,size:104);Text(profile?.nickname ?? handle).font(.largeTitle.bold());Text("@"+handle).font(.subheadline).foregroundStyle(.secondary);if handle==store.scope{Button("更换头像"){editAvatar=true}.font(.caption).buttonStyle(.bordered)};if profile?.is_member==true{Label("会员",systemImage:"crown.fill").font(.caption.bold()).foregroundStyle(themeWarning)};HStack(spacing:22){metric("动态",profile?.posts);metric("获赞",profile?.likes);metric("关注",network?.following_count);metric("粉丝",network?.follower_count)}}.frame(maxWidth:.infinity).padding(24).background(themeCanvas,in:RoundedRectangle(cornerRadius:24));if handle != store.account?.username{HStack{Button{Task{await toggleLike()}}label:{Label(profile?.liked==true ? "已赞主页":"点赞主页",systemImage:profile?.liked==true ? "heart.fill":"heart")}.buttonStyle(.bordered).disabled(mutating || profile==nil);Button{Task{await toggleFollow()}}label:{Label(network?.following==true ? "已关注":"关注",systemImage:"person.badge.plus")}.buttonStyle(.borderedProminent).tint(themeAction).disabled(mutating || network==nil || network?.blocked==true)};if network?.blocked != true{Button{if let id=network?.thread_id,network?.friend==true{chatID=id}else{showRequest=true}}label:{Label("发消息",systemImage:"bubble.left").frame(maxWidth:.infinity)}.buttonStyle(.bordered).padding(.horizontal,16)}};NavigationLink{MomentsView(store:store,author:handle)}label:{HStack{Label("朋友圈",systemImage:"photo.on.rectangle");Spacer();Text("查看动态").font(.caption);Image(systemName:"chevron.right")}.padding(16).background(themeSurface,in:RoundedRectangle(cornerRadius:15))};if !previewPosts.isEmpty{VStack(alignment:.leading,spacing:12){Text("最近动态").font(.headline);ForEach(previewPosts){post in NavigationLink{MomentsView(store:store,parent:post)}label:{VStack(alignment:.leading,spacing:6){Text(post.body.isEmpty ? "图片动态":post.body).lineLimit(3).foregroundStyle(themeInk);if let photos=post.photos,!photos.isEmpty{Label("\(photos.count) 张图片",systemImage:"photo").font(.caption).foregroundStyle(.secondary)};Text(String(post.created_at.prefix(10))).font(.caption).foregroundStyle(.secondary)}.frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(.plain);Divider()}}.padding(16).background(themeSurface,in:RoundedRectangle(cornerRadius:15))};if busy&&profile==nil{ProgressView("正在加载主页…")};if !note.isEmpty{Text(note).font(.caption).foregroundStyle(.secondary)};Spacer()}.padding(16)}.tongThemeScreen().navigationTitle("个人主页").navigationBarTitleDisplayMode(.inline).task{await load()}.refreshable{await load()}.sheet(isPresented:$editAvatar){NavigationStack{AvatarEditor(store:store)}}.navigationDestination(item:$chatID){id in ChatView(store:store,id:id).toolbar(.hidden,for:.tabBar)}.confirmationDialog("发起聊天请求？",isPresented:$showRequest){Button("发送请求"){Task{do{let r=try await store.api.dm(["action":"request","handle":handle]);if let id=r.id{chatID=id}}catch{note=error.localizedDescription}}}}}
 func metric(_ name:String,_ value:Int?)->some View{VStack(spacing:5){Text(value.map(String.init) ?? "—").font(.title3.bold());Text(name).font(.caption).foregroundStyle(.secondary)}}
 func url(_ network:Bool)->String{var c=URLComponents();c.path="/api/social-profile";c.queryItems=[URLQueryItem(name:"user",value:handle)]+(network ? [URLQueryItem(name:"network",value:"1")]:[]);return c.string ?? "/api/social-profile"}
 func load()async{guard !busy else{return};busy=true;defer{busy=false};let scope=store.scope;let key="profile/"+handle,nkey="network/"+handle;previewPosts=Array((store.durable(MomentsPage.self,"moments/feed")?.items ?? []).filter{$0.username?.lowercased()==handle.lowercased()}.prefix(3));if profile==nil{profile=store.durable(ProfileData.self,key)};if network==nil{network=store.durable(ProfileNetwork.self,nkey)};do{let fresh=try await store.api.call(ProfileData.self,url(false),cacheKey:key);guard !Task.isCancelled,store.scope==scope else{return};profile=fresh;DiskCache.save(fresh,scope,key,persistent:true);note=""}catch let e as APIError where [401,403,404].contains(e.code){DiskCache.remove(store.scope,key);DiskCache.remove(store.scope,key,persistent:true);profile=nil;note=e.localizedDescription;return}catch{note="暂未同步 · 显示上次缓存"};do{let fresh=try await store.api.call(ProfileNetwork.self,url(true),cacheKey:nkey);guard !Task.isCancelled,store.scope==scope else{return};network=fresh;DiskCache.save(fresh,scope,nkey,persistent:true)}catch let e as APIError where [401,403,404].contains(e.code){DiskCache.remove(store.scope,nkey);DiskCache.remove(store.scope,nkey,persistent:true);network=nil}catch{}}
 func toggleLike()async{guard let p=profile,!mutating else{return};mutating=true;defer{mutating=false};do{let _:ProfileData=try await store.api.call(ProfileData.self,url(false),method:"POST",body:["user":handle,"like": !(p.liked ?? false)]);await load()}catch{note=error.localizedDescription}}
 func toggleFollow()async{guard let n=network,!mutating else{return};mutating=true;defer{mutating=false};do{let _:ProfileNetwork=try await store.api.call(ProfileNetwork.self,"/api/social-profile?network=1",method:"POST",body:["user":handle,"follow": !(n.following ?? false)]);await load()}catch{note=error.localizedDescription}}
}

actor LocalVoiceEngine {
    static let shared=LocalVoiceEngine()
    private var engine:TongASR?
    private let modelHash="68c9c943840f7d9cf3e8a4970ba50f404feb5277f611fa82b7e72267786fa84a"
    private let tokenHash="6fed8c6c248516f38e7faa19404b57413e8ce259f1cbc1fa4aebc86eac32fdfd"
    private func verified(_ file:URL,length:Int,hash:String)->Bool{
        guard let bytes=try? Data(contentsOf:file,options:.mappedIfSafe),bytes.count==length else{return false}
        return SHA256.hash(data:bytes).map{String(format:"%02x",$0)}.joined()==hash
    }
    func prepare()async throws{
        if engine != nil{return}
        guard let tokens=Bundle.main.url(forResource:"tokens",withExtension:"txt",subdirectory:"LocalSpeechModel"),verified(tokens,length:13366,hash:tokenHash) else{throw APIError(code:0,detail:"本地词表缺失或校验失败。")}
        let bundled=Bundle.main.url(forResource:"model.int8",withExtension:"onnx",subdirectory:"LocalSpeechModel")
        let file:URL
        if let bundled,verified(bundled,length:26342340,hash:modelHash){file=bundled}
        else{
            let fm=FileManager.default
            let root=try fm.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true).appendingPathComponent("LocalSpeechModel",isDirectory:true)
            try fm.createDirectory(at:root,withIntermediateDirectories:true)
            var destination=root.appendingPathComponent("zipformer-ctc-zh-int8-20250401.onnx")
            if !verified(destination,length:26342340,hash:modelHash){
                if fm.fileExists(atPath:destination.path){try fm.removeItem(at:destination)}
                // The only network request is the published, pinned model. Never send recorded audio.
                let cfg=URLSessionConfiguration.ephemeral
                cfg.urlCache=nil;cfg.httpCookieStorage=nil;cfg.timeoutIntervalForRequest=45;cfg.timeoutIntervalForResource=180
                let session=URLSession(configuration:cfg);defer{session.finishTasksAndInvalidate()}
                guard let url=URL(string:"https://huggingface.co/csukuangfj/sherpa-onnx-streaming-zipformer-small-ctc-zh-int8-2025-04-01/resolve/8ff62f1/model.int8.onnx")else{throw APIError(code:0,detail:"模型地址不正确。")}
                let (temp,res)=try await session.download(from:url)
                guard let http=res as? HTTPURLResponse,(200...299).contains(http.statusCode),verified(temp,length:26342340,hash:modelHash) else{throw APIError(code:0,detail:"本地模型下载不完整，请联网重试。")}
                try Task.checkCancellation()
                try fm.moveItem(at:temp,to:destination)
                var values=URLResourceValues();values.isExcludedFromBackup=true;try? destination.setResourceValues(values)
            }
            file=destination
        }
        try Task.checkCancellation()
        engine=try TongASR(model:file.path,tokens:tokens.path)
    }
    func recognize(_ url:URL)throws->String{
        defer{try? FileManager.default.removeItem(at:url)}
        guard let engine else{throw APIError(code:0,detail:"本地模型尚未加载。")}
        let file=try AVAudioFile(forReading:url)
        guard file.length>0,file.length<=AVAudioFramePosition(16000*60+16000),let buffer=AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:AVAudioFrameCount(file.length)) else{throw APIError(code:0,detail:"录音太短或太长。")}
        try file.read(into:buffer)
        guard let samples=buffer.floatChannelData?[0],Int(file.processingFormat.sampleRate)==16000,file.processingFormat.channelCount==1 else{throw APIError(code:0,detail:"录音格式不受支持。")}
        return try engine.recognize(Array(UnsafeBufferPointer(start:samples,count:Int(buffer.frameLength))))
    }
}
@MainActor final class SpeechDraft:ObservableObject{
    @Published var text=""
    @Published var note=""
    @Published var recording=false
    @Published var preparing=false
    @Published var finishing=false
    @Published var resultID=UUID()
    private var recorder:AVAudioRecorder?
    private var file:URL?
    private var timeout:Task<Void,Never>?
    private var work:Task<Void,Never>?
    private var generation=UUID()
    func toggle(){
        if recording{stop();return}
        guard !preparing,!finishing else{return}
        let epoch=UUID();generation=epoch;preparing=true;text="";note="正在准备本地模型…"
        work=Task{[weak self] in
            guard let self else{return}
            defer{if self.generation==epoch{self.preparing=false}}
            do {
                try await LocalVoiceEngine.shared.prepare()
                guard !Task.isCancelled,self.generation==epoch else{return}
                let mic=await withCheckedContinuation{(c:CheckedContinuation<Bool,Never>) in AVAudioApplication.requestRecordPermission{c.resume(returning:$0)}}
                guard self.generation==epoch,!Task.isCancelled else{return}
                guard mic else{self.note="请在 iPhone 设置中允许麦克风权限。";return}
                let audio=AVAudioSession.sharedInstance()
                try audio.setCategory(.record,mode:.measurement,options:[])
                try audio.setActive(true)
                let url=FileManager.default.temporaryDirectory.appendingPathComponent("tongchat-voice-"+UUID().uuidString+".wav")
                self.file=url
                let settings:[String:Any]=[AVFormatIDKey:kAudioFormatLinearPCM,AVSampleRateKey:16000,AVNumberOfChannelsKey:1,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false,AVLinearPCMIsBigEndianKey:false]
                let recorder=try AVAudioRecorder(url:url,settings:settings);self.recorder=recorder
                guard recorder.prepareToRecord(),recorder.record(forDuration:60) else{throw APIError(code:0,detail:"麦克风无法开始录音。")}
                self.recording=true;self.note="正在录音 · 再点结束"
                self.timeout=Task{[weak self] in try? await Task.sleep(for:.seconds(60));if !Task.isCancelled,self?.generation==epoch{self?.stop()}}
            }catch{
                guard self.generation==epoch else{return}
                self.note=error.localizedDescription;self.cancel(keepNote:true)
                try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
            }
        }
    }
    func stop(){
        guard recording,let file else{return}
        recording=false;finishing=true;note="本地识别中…";timeout?.cancel()
        recorder?.stop();recorder=nil;self.file=nil
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
        let epoch=generation
        work=Task{[weak self] in
            do{let words=try await LocalVoiceEngine.shared.recognize(file);guard let self,self.generation==epoch,!Task.isCancelled else{return};self.text=words;self.note="";self.finishing=false;self.resultID=UUID()}
            catch{guard let self,self.generation==epoch else{return};self.note=error.localizedDescription;self.finishing=false}
        }
    }
    func cancel(keepNote:Bool=false){
        generation=UUID();timeout?.cancel();work?.cancel();timeout=nil;work=nil
        if recorder != nil{recorder?.stop();try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)}
        recorder=nil;if let file{try? FileManager.default.removeItem(at:file)};file=nil
        preparing=false;recording=false;finishing=false;if !keepNote{note=""}
    }
}
struct SpeechTextScreen:View{
    @StateObject private var model=SpeechDraft()
    @Environment(\.scenePhase) private var phase
    var body:some View{Form{
        Section("本地普通话识别"){
            Text("点一下开始录音，再点一下结束。识别完全在手机本地运行，不上传录音。").font(.footnote).foregroundStyle(.secondary)
            Button{model.toggle()}label:{Label(model.recording ? "正在录音 · 点击结束":model.preparing ? "正在准备本地模型…":model.finishing ? "本地识别中…":"开始录音",systemImage:model.recording ? "stop.circle.fill":"mic.circle.fill").foregroundStyle(model.recording ? themeDanger:plum)}.disabled(model.preparing || model.finishing)
            if !model.note.isEmpty{Text(model.note).font(.caption).foregroundStyle(.secondary)}
        }
        Section("识别结果"){TextEditor(text:$model.text).frame(minHeight:180).disabled(model.recording || model.finishing);Button("复制文字"){UIPasteboard.general.string=model.text}.disabled(model.text.isEmpty)}
    }.tongThemeList().navigationTitle("语音转文字").onDisappear{model.cancel()}.onChange(of:phase){_,new in if new != .active && model.recording{model.cancel()}}}
}
struct SpeechInputButton:View{
    var onResult:(String)->Void
    @StateObject private var model=SpeechDraft()
    @Environment(\.scenePhase) private var phase
    var body:some View{
        Button{model.toggle()}label:{
            Group{if model.preparing || model.finishing{ProgressView().frame(width:30,height:30)}else{Image(systemName:model.recording ? "stop.circle.fill":"mic.circle").font(.system(size:30)).foregroundStyle(model.recording ? themeDanger:plum)}}
        }.disabled(model.preparing || model.finishing)
        .accessibilityLabel(model.recording ? "结束录音":model.note.isEmpty ? "开始本地语音转文字":model.note)
        .overlay(alignment:.topLeading){if !model.note.isEmpty{Text(model.note).font(.caption2).padding(7).background(.regularMaterial,in:RoundedRectangle(cornerRadius:9)).fixedSize(horizontal:false,vertical:true).frame(width:156,alignment:.leading).offset(y:-48).allowsHitTesting(false)}}
        .onChange(of:model.resultID){_,_ in if !model.text.isEmpty{onResult(model.text)}}
        .onDisappear{model.cancel()}.onChange(of:phase){_,new in if new != .active && model.recording{model.cancel()}}
    }
}

struct AvatarSaved:Decodable{let ok:Bool}
struct AvatarEditor:View{
    @ObservedObject var store:Store
    @Environment(\.dismiss) private var dismiss
    @State private var item:PhotosPickerItem?
    @State private var source:UIImage?
    @State private var zoom=1.0
    @State private var horizontal=0.0
    @State private var vertical=0.0
    @State private var note=""
    @State private var busy=false
    @State private var reading=false
    var body:some View{
        Form{
            Section("选择并裁剪头像"){
                if let source{
                    Image(uiImage:crop(source)).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:30)).frame(width:160,height:160).frame(maxWidth:.infinity)
                    Slider(value:$zoom,in:1...3){Text("缩放")};Text("缩放").font(.caption).foregroundStyle(.secondary)
                    Slider(value:$horizontal,in:-1...1){Text("左右")};Text("左右位置").font(.caption).foregroundStyle(.secondary)
                    Slider(value:$vertical,in:-1...1){Text("上下")};Text("上下位置").font(.caption).foregroundStyle(.secondary)
                }else if let account=store.account{Avatar(name:account.nickname,username:account.username,size:128).frame(maxWidth:.infinity)}
                PhotosPicker(selection:$item,matching:.images){Label(source==nil ? "选择照片":"重新选择照片",systemImage:"photo.on.rectangle")}.disabled(busy || reading)
                if reading{ProgressView("读取照片…")}
                Text("仅在点击保存头像后上传裁剪区域，不会上传原图。").font(.footnote).foregroundStyle(.secondary)
                if !note.isEmpty{Text(note).font(.footnote).foregroundStyle(.secondary)}
            }
        }.tongThemeList().navigationTitle("更换头像").navigationBarTitleDisplayMode(.inline)
        .toolbar{ToolbarItem(placement:.cancellationAction){Button("取消"){dismiss()}.disabled(busy)};ToolbarItem(placement:.confirmationAction){Button(busy ? "保存中…":"保存头像"){Task{await save()}}.disabled(source==nil || busy || reading)}}
        .interactiveDismissDisabled(busy)
        .onChange(of:item){_,new in if let new{Task{await read(new)}}}
    }
    func read(_ item:PhotosPickerItem)async{
        reading=true;defer{reading=false};note=""
        do{
            guard let bytes=try await item.loadTransferable(type:Data.self),bytes.count<30_000_000,let im=UIImage(data:bytes),im.size.width>0,im.size.height>0 else{throw APIError(code:0,detail:"照片无法读取或过大。")}
            // Keep a bounded upright working bitmap for live crop preview.
            let r=min(1,1800/max(im.size.width,im.size.height)),size=CGSize(width:im.size.width*r,height:im.size.height*r)
            let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true
            source=UIGraphicsImageRenderer(size:size,format:format).image{ctx in UIColor.white.setFill();ctx.fill(CGRect(origin:.zero,size:size));im.draw(in:CGRect(origin:.zero,size:size))}
            zoom=1;horizontal=0;vertical=0
        }catch{note=error.localizedDescription}
    }
    func crop(_ im:UIImage)->UIImage{
        let n:CGFloat=256,scale=max(n/im.size.width,n/im.size.height)*zoom
        let w=im.size.width*scale,h=im.size.height*scale
        let x=(n-w)/2+CGFloat(horizontal)*(w-n)/2,y=(n-h)/2+CGFloat(vertical)*(h-n)/2
        let fmt=UIGraphicsImageRendererFormat();fmt.scale=1;fmt.opaque=true
        return UIGraphicsImageRenderer(size:CGSize(width:n,height:n),format:fmt).image{ctx in UIColor.white.setFill();ctx.fill(CGRect(x:0,y:0,width:n,height:n));im.draw(in:CGRect(x:x,y:y,width:w,height:h))}
    }
    func save()async{
        guard let source,!busy,!store.scope.isEmpty,let bytes=crop(source).jpegData(compressionQuality:0.80),bytes.count<450_000 else{return}
        let scope=store.scope;busy=true;defer{busy=false};note=""
        do{
            let result=try await store.api.call(AvatarSaved.self,"/api/user-avatar",method:"POST",body:["image":bytes.base64EncodedString()])
            guard result.ok,scope==store.scope else{return}
            var c=URLComponents(string:TongAPI.site+"/api/user-avatar");c?.queryItems=[.init(name:"user",value:scope)]
            if let url=c?.url{DiskCache.write(bytes,scope,"image/"+url.absoluteString,persistent:true)}
            store.avatarRevision += 1;dismiss()
        }catch{note=error.localizedDescription}
    }
}
