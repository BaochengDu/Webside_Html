import SwiftUI
import PhotosUI
import UIKit
import AVFoundation

struct TransferCard:Codable,Identifiable{let id:String;let amount_cents:Int;let mine:Bool;let created_at:String
 var asMessage:Message{Message(id:id,body:String(amount_cents),mine:mine,created_at:created_at,reply_preview:nil,recalled_at:nil,edited_at:nil,reply_to_id:nil,kind:"credit-transfer")}}
struct TransferPage:Codable{let status:String;let items:[TransferCard];let has_more:Bool}
struct TransferHistory:Codable{let items:[TransferCard];let hasMore:Bool}
struct TransferCapability:Decodable{let enabled:Bool;let version:Int?}
struct TransferReceipt:Decodable{let status:String;let request_id:String?;let recipient:String?;let amount_cents:Int?;let balance_cents:Int?;let code:String?;let error:String?}
struct TransferPending:Codable{let requestID:String;let recipient:String;let amount:String;let cents:Int}
extension TongAPI{
 func wallet<T:Decodable>(_ type:T.Type,_ action:String,args:[String:Any]=[:])async throws->T{try await call(type,"/api/cloud-session",method:"PUT",body:["action":action,"args":args])}
}
struct CreditTransferSheet:View{
 @ObservedObject var store:Store;let thread:ChatThread;let onSent:()async->Void
 @Environment(\.dismiss) private var dismiss
 @State private var amount="";@State private var pending:TransferPending?;@State private var note="";@State private var busy=false;@State private var confirm=false;@State private var ready=false
 var cacheKey:String{"dm-transfer-pending/"+thread.id}
 static func parse(_ s:String)->Int?{
  guard s.range(of:"^(0|[1-9][0-9]{0,4})(\\.[0-9]{1,2})?$",options:.regularExpression) != nil else{return nil}
  let parts=s.split(separator:".");guard let w=Int(parts[0]) else{return nil};let frac=parts.count>1 ? String(parts[1]):""
  let cents=w*100+(Int(frac.padding(toLength:2,withPad:"0",startingAt:0)) ?? 0)
  return (1...1_000_000).contains(cents) ? cents:nil
 }
 var body:some View{
  NavigationStack{
   VStack(spacing:20){
    VStack(spacing:9){Avatar(name:thread.name,username:thread.username,size:58);Text("转给 "+thread.name).font(.title2.bold());Text("@"+thread.username).font(.subheadline).foregroundStyle(.secondary)}
    VStack(alignment:.leading,spacing:8){
     Text("转账金额（潼币）").font(.subheadline.bold()).foregroundStyle(.secondary)
     HStack(alignment:.firstTextBaseline){Image(systemName:"circle.hexagongrid.fill").foregroundStyle(plum);TextField("0.00",text:$amount).keyboardType(.decimalPad).font(.system(size:34,weight:.bold,design:.rounded)).disabled(pending != nil || busy).accessibilityLabel("转账金额")}
     if let c=store.account?.balance_cents{Text("当前余额 "+coins(c)+" 潼币").font(.caption).foregroundStyle(.secondary)}
    }.padding(18).background(themeSurface,in:RoundedRectangle(cornerRadius:19)).overlay(RoundedRectangle(cornerRadius:19).stroke(themeOutline,lineWidth:1))
    if let pending{Text("上笔转账 "+coins(pending.cents)+" 潼币尚未确认，先核对结果再发起新转账。").font(.footnote).foregroundStyle(themeWarning)}
    if !note.isEmpty{Text(note).font(.footnote).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)}
    if busy{ProgressView("正在核对…")}
    if pending != nil{
     Button("核对上一笔转账"){Task{await check()}}.buttonStyle(.borderedProminent).tint(themeAction).disabled(busy)
     Button("重试同一笔转账"){confirm=true}.buttonStyle(.bordered).disabled(busy || !ready)
    }else{Button{confirm=true}label:{Text("确认转账").font(.headline).frame(maxWidth:.infinity).padding(8)}.buttonStyle(.borderedProminent).tint(themeAction).disabled(busy || !ready || Self.parse(amount)==nil)}
    Spacer(minLength:0)
   }.padding(24).tongThemeScreen().navigationTitle("潼币转账").navigationBarTitleDisplayMode(.inline)
    .toolbar{ToolbarItem(placement:.cancellationAction){Button("关闭"){dismiss()}.disabled(busy)}}
    .task{let scope=store.scope;pending=DiskCache.read(TransferPending.self,scope,cacheKey,persistent:true);if let pending{amount=pending.amount};do{let c=try await store.api.wallet(TransferCapability.self,"credit_transfer_capabilities");guard scope==store.scope else{return};ready=c.enabled && c.version==1;if !ready{note="好友转账暂未开放。"}}catch{note="暂时无法核对转账功能，请稍后再试。"};if pending != nil{await check()}}
     .interactiveDismissDisabled(busy)
    .alert("确认转账给 "+thread.name+"？",isPresented:$confirm){Button("取消",role:.cancel){};Button("确认发送"){Task{await send()}}}message:{Text("将转出 "+coins(pending?.cents ?? Self.parse(amount) ?? 0)+" 潼币。到账后不可撤回。")}
  }
 }
 func resolve(_ r:TransferReceipt,_ p:TransferPending,_ scope:String)async{
  guard store.scope==scope else{return}
  if r.status=="not_found"{note="尚未查到该笔转账，可点重试同一笔。";return}
  guard r.request_id==p.requestID,r.recipient==p.recipient,r.amount_cents==p.cents else{note="转账结果尚未核对，请勿重复操作。";return}
  if r.status=="sent"{DiskCache.remove(scope,cacheKey,persistent:true);pending=nil;amount="";note="已成功转出 "+coins(p.cents)+" 潼币。";await store.refresh();await onSent()}
  else if r.status=="rejected"{DiskCache.remove(scope,cacheKey,persistent:true);pending=nil;note=r.error ?? "转账未执行。"}
  else{note="结果未确认，请先核对。"}
 }
 func check()async{guard !busy,let p=pending else{return};busy=true;defer{busy=false};let scope=store.scope;do{let r=try await store.api.wallet(TransferReceipt.self,"credit_transfer_status",args:["request_id":p.requestID]);await resolve(r,p,scope)}catch{note="结果未确认："+error.localizedDescription}}
 func send()async{
  guard !busy,ready else{return};let scope=store.scope
  let p:TransferPending
  if let existing=pending{p=existing}else{guard let cents=Self.parse(amount),!scope.isEmpty else{return};p=TransferPending(requestID:UUID().uuidString.lowercased(),recipient:thread.username,amount:amount,cents:cents);DiskCache.save(p,scope,cacheKey,persistent:true)
   guard let saved=DiskCache.read(TransferPending.self,scope,cacheKey,persistent:true),saved.requestID==p.requestID,saved.recipient==p.recipient,saved.cents==p.cents else{note="无法安全保存转账编号，本次尚未发送。";return}
   pending=p}
  busy=true;defer{busy=false}
  do{let r=try await store.api.wallet(TransferReceipt.self,"credit_transfer",args:["recipient":p.recipient,"amount":p.amount,"request_id":p.requestID]);await resolve(r,p,scope)}catch{note="转账结果尚未确认，请先核对同一笔："+error.localizedDescription}
 }
}
struct PhotoCapability:Decodable{let status:String;let enabled:Bool?;let version:Int?;let `protocol`:String?;let owner_id:String?}
struct PhotoReceipt:Decodable{let status:String;let attachment:String?;let relay_status:String?;let code:String?}
struct PhotoResponse:Decodable{let status:String;let `protocol`:String?;let thread:String?;let attachment:String?;let mime:String?;let variant:String?;let data:String?;let expires_at:String?;let code:String?}
struct PhotoPending:Codable{let thread:String;let attachment:String;let bytes:Data}
struct LocalChatHistory:Codable{let thread:ChatThread;let messages:[Message];let hasMore:Bool}
extension TongAPI {func photoCall<T:Decodable>(_ type:T.Type,_ action:String,args:[String:Any]=[:])async throws->T{try await call(type,"/api/direct-messages?photo_relay=2",method:"POST",body:["action":action,"args":args])}}
enum ChatPhotoCodec{
 static func encode(_ data:Data)->String{data.base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")}
 static func decode(_ d:PhotoResponse,thread:String,attachment:String,thumb:Bool)throws->Data{let limit=thumb ? 9999:1_048_576;guard d.status=="ok",d.protocol=="account-private-jpeg-v2",d.thread==thread,d.attachment==attachment,d.mime=="image/jpeg",(!thumb || d.variant=="thumb"),let data=d.data,data.count<=Int(ceil(Double(limit)*4/3)),data.range(of:"^[A-Za-z0-9_-]+$",options:.regularExpression) != nil,data.count%4 != 1,let expiry=d.expires_at else{throw APIError(code:0,detail:"照片数据不可用或已过期。")};let f=ISO8601DateFormatter();f.formatOptions=[.withInternetDateTime,.withFractionalSeconds];guard let date=f.date(from:expiry) ?? ISO8601DateFormatter().date(from:expiry),date>Date()else{throw APIError(code:0,detail:"照片已过期。")};var b=data.replacingOccurrences(of:"-",with:"+").replacingOccurrences(of:"_",with:"/");b+=String(repeating:"=",count:(4-b.count%4)%4);guard let bytes=Data(base64Encoded:b),bytes.count>=64,bytes.count<=limit,bytes.prefix(2)==Data([255,216]),bytes.suffix(2)==Data([255,217])else{throw APIError(code:0,detail:"照片格式不正确。")};return bytes}
 @MainActor static func jpeg(_ image:UIImage,sizes:[(CGFloat,CGFloat)],limit:Int)->Data?{for (maxSide,quality) in sizes{let ratio=min(1,maxSide/max(image.size.width,image.size.height)),size=CGSize(width:round(image.size.width*ratio),height:round(image.size.height*ratio));guard size.width>0,size.height>0 else{continue};let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true;let rendered=UIGraphicsImageRenderer(size:size,format:format).image{ctx in UIColor.white.setFill();ctx.fill(CGRect(origin:.zero,size:size));image.draw(in:CGRect(origin:.zero,size:size))};if let bytes=rendered.jpegData(compressionQuality:quality),bytes.count<=limit{return bytes}};return nil}
}
struct ChatPhotoBubble:View{
 @ObservedObject var store:Store;let thread:String;let attachment:String;@State private var image:UIImage?;@State private var expanded=false;@State private var note="";@State private var original:UIImage?
 var key:String{"dm-photo/"+thread+"/"+attachment};var body:some View{Button{expanded=true;Task{await loadFull()}}label:{Group{if let image{Image(uiImage:image).resizable().scaledToFit().frame(maxWidth:190,maxHeight:230).clipShape(RoundedRectangle(cornerRadius:9))}else{VStack{Image(systemName:"photo").font(.title);Text(note.isEmpty ? "加载照片…":note).font(.caption)}}}.frame(minWidth:100,minHeight:65)}.buttonStyle(.plain).task(id:attachment){await loadThumb()}.sheet(isPresented:$expanded){NavigationStack{VStack{if let original{Image(uiImage:original).resizable().scaledToFit()}else if let image{Image(uiImage:image).resizable().scaledToFit();Text(note.isEmpty ? "正在加载原图…":note).font(.caption)}else{ContentUnavailableView("照片暂不可用",systemImage:"photo",description:Text(note))}}.toolbar{ToolbarItem(placement:.confirmationAction){Button("完成"){expanded=false}}}.navigationTitle("聊天照片").navigationBarTitleDisplayMode(.inline)}}}
 func loadThumb()async{let scope=store.scope;image=DiskCache.data(scope,key,persistent:true).flatMap(UIImage.init(data:)) ?? DiskCache.data(scope,key+"/thumb",persistent:true).flatMap(UIImage.init(data:));if image != nil{return};do{let d=try await store.api.photoCall(PhotoResponse.self,"thumb",args:["thread":thread,"attachment":attachment]);let bytes=try ChatPhotoCodec.decode(d,thread:thread,attachment:attachment,thumb:true);guard scope==store.scope,!Task.isCancelled else{return};DiskCache.write(bytes,scope,key+"/thumb",persistent:true);image=UIImage(data:bytes)}catch{note="照片暂不可用"}}
 func loadFull()async{let scope=store.scope;if let data=DiskCache.data(scope,key,persistent:true){original=UIImage(data:data);return};do{let d=try await store.api.photoCall(PhotoResponse.self,"get",args:["thread":thread,"attachment":attachment]);let bytes=try ChatPhotoCodec.decode(d,thread:thread,attachment:attachment,thumb:false);guard scope==store.scope else{return};DiskCache.write(bytes,scope,key,persistent:true);original=UIImage(data:bytes)}catch{note="原图暂不可用"}}
}
struct GameMessageInvite:View{
 @ObservedObject var store:Store;let bodyText:String;@State private var room:GameRoom?;@State private var error="";@State private var busy=false
 static func parse(_ text:String)->(String,String)?{let parts=text.components(separatedBy:"\n");guard parts.count==3,parts[0].hasPrefix("潼Chat 游戏邀请："),parts[1].hasPrefix("邀请码：")else{return nil};let title=String(parts[0].dropFirst("潼Chat 游戏邀请：".count)),code=String(parts[1].dropFirst("邀请码：".count));guard BoardKind.allCases.contains(where:{$0.title==title}),code.range(of:"^[A-Z0-9]{12}$",options:.regularExpression) != nil,["https://dubaocheng.com","https://duyuetong.com"].contains(where:{parts[2]==$0+"/android-feature-trials/online-games.html?join="+code})else{return nil};return (title,code)}
 var body:some View{if let invite=Self.parse(bodyText){VStack(alignment:.leading,spacing:7){Label("游戏邀请 · "+invite.0,systemImage:"gamecontroller.fill").font(.headline);Text("邀请码："+invite.1).font(.caption).monospaced();Button(busy ? "正在加入…":"加入对局"){Task{await join(invite.1)}}.buttonStyle(.bordered).disabled(busy);if !error.isEmpty{Text(error).font(.caption)}}.padding(6).navigationDestination(isPresented:Binding(get:{room != nil},set:{if !$0{room=nil}})){if let room{OnlineGame(store:store,initial:room)}}}else{Text(bodyText)}}
 func join(_ code:String)async{guard !busy else{return};busy=true;defer{busy=false};do{room=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"join","code":code]);error=""}catch{self.error=error.localizedDescription}}
}
struct ChatCameraPicker:UIViewControllerRepresentable {
 let onPhoto:(UIImage?)->Void
 func makeCoordinator()->Coordinator{Coordinator(parent:self)}
 final class Coordinator:NSObject,UIImagePickerControllerDelegate,UINavigationControllerDelegate{
  let parent:ChatCameraPicker
  init(parent:ChatCameraPicker){self.parent=parent}
  func imagePickerController(_ picker:UIImagePickerController,didFinishPickingMediaWithInfo info:[UIImagePickerController.InfoKey:Any]){parent.onPhoto(info[.originalImage] as? UIImage)}
  func imagePickerControllerDidCancel(_ picker:UIImagePickerController){parent.onPhoto(nil)}
 }
 func makeUIViewController(context:Context)->UIImagePickerController{let picker=UIImagePickerController();picker.sourceType = .camera;picker.cameraCaptureMode = .photo;picker.delegate=context.coordinator;return picker}
 func updateUIViewController(_ uiViewController:UIImagePickerController,context:Context){}
}
struct ChatView: View {
 @ObservedObject var store:Store;let id:String
 @State private var thread:ChatThread?;@State private var messages:[Message]=[];@State private var hasMore=false;@State private var loadingHistory=false;@State private var draft="";@State private var sentDraft="";@State private var retryID="";@State private var note="";@State private var sending=false;@State private var lastRead="";@State private var reply:Message?;@State private var editing:Message?;@State private var recall:Message?;@State private var photo:PhotosPickerItem?;@State private var photoData:Data?;@State private var photoReady=false;@State private var pending:PhotoPending?;@State private var photoBusy=false;@State private var discardPending=false;@State private var photoEnabled=false;@State private var blockDialog=false;@State private var showMore=false;@State private var showPhotoPicker=false;@State private var showCamera=false;@State private var capturedPhoto:UIImage?;@State private var nextPhotoRetry=Date.distantPast;@State private var retryAttempts=0;@FocusState private var composerFocused:Bool;@State private var showTransfer=false;@State private var transferCards:[TransferCard]=[];@State private var transferHasMore=false
 var historyKey:String{"dm-history/"+id}
 var transferKey:String{"dm-transfer-history/"+id}
 var timeline:[Message]{let all=messages+transferCards.map{ $0.asMessage };return Dictionary(grouping:all,by:{ $0.id }).values.compactMap{ $0.last }.sorted{a,b in a.created_at==b.created_at ? a.id<b.id:a.created_at<b.created_at}}
 var pendingKey:String{"dm-pending-photo/"+id}
 var body:some View {VStack(spacing:0){if !note.isEmpty{Text(note).font(.footnote).foregroundStyle(.secondary).padding(6)};ScrollViewReader{proxy in ScrollView{LazyVStack(spacing:13){if hasMore || transferHasMore{Button(loadingHistory ? "正在加载…":"查看更早的消息"){Task{await loadOlder()}}.font(.footnote).disabled(loadingHistory)};if timeline.isEmpty{ContentUnavailableView("开始聊天",systemImage:"bubble.left",description:Text("会话消息将出现在这里。"))};ForEach(timeline){m in bubble(m).id(m.id)};Color.clear.frame(height:1).id("bottom")}.padding(14)}.onChange(of:timeline.last?.id){_,_ in proxy.scrollTo("bottom",anchor:.bottom)}.onAppear{proxy.scrollTo("bottom",anchor:.bottom)}};if thread?.status=="pending",thread?.direction=="incoming"{HStack{Button("同意请求"){Task{await action("accept")}}.buttonStyle(.borderedProminent).tint(themeAction);Button("拒绝"){Task{await action("decline")}}.buttonStyle(.bordered)}.padding()};if thread?.can_send==true{composer}else if thread != nil{Text(thread?.subtitle ?? "暂不能发送").font(.footnote).foregroundStyle(.secondary).padding()}}.tongThemeScreen().navigationTitle(thread?.name ?? "聊天").toolbar(.hidden,for:.tabBar).navigationBarTitleDisplayMode(.inline).toolbar{if let thread{ToolbarItem(placement:.topBarTrailing){NavigationLink{NativeProfile(store:store,handle:thread.username)}label:{Avatar(name:thread.name,username:thread.username,size:34)}};ToolbarItem(placement:.topBarTrailing){Menu{if thread.blocked_by_me==true{Button("取消屏蔽"){Task{await action("unblock")}}}else{Button("屏蔽对方",role:.destructive){blockDialog=true}}}label:{Image(systemName:"ellipsis.circle")}}}}.task(id:id){let scope=store.scope;if let old=DiskCache.read(LocalChatHistory.self,scope,historyKey,persistent:true){thread=old.thread;messages=old.messages;hasMore=old.hasMore}else if let old=store.cached(ThreadPage.self,"thread/"+id){thread=old.thread;messages=Array(old.messages.reversed());hasMore=old.has_more==true};pending=DiskCache.read(PhotoPending.self,scope,pendingKey,persistent:true);if let saved=DiskCache.read(TransferHistory.self,scope,transferKey,persistent:true){transferCards=saved.items;transferHasMore=saved.hasMore};await refresh();await checkPhotos();await retryPendingIfDue();while !Task.isCancelled{try? await Task.sleep(for:.seconds(5));if !Task.isCancelled{await refresh();await retryPendingIfDue()}}}.confirmationDialog("确认撤回这条消息？",isPresented:Binding(get:{recall != nil},set:{if !$0{recall=nil}})){Button("撤回",role:.destructive){if let m=recall{Task{await mutate("recall",message:m)}};recall=nil}}.confirmationDialog("屏蔽对方？",isPresented:$blockDialog){Button("屏蔽",role:.destructive){Task{await action("block")}}}.confirmationDialog("放弃未确认照片？对方仍可能已收到。",isPresented:$discardPending){Button("放弃重试",role:.destructive){DiskCache.remove(store.scope,pendingKey,persistent:true);pending=nil}}.fullScreenCover(isPresented:$showCamera,onDismiss:{if let image=capturedPhoto{capturedPhoto=nil;prepareCapturedPhoto(image)}}){ChatCameraPicker{image in capturedPhoto=image;showCamera=false}.ignoresSafeArea()}.photosPicker(isPresented:$showPhotoPicker,selection:$photo,matching:.images).onChange(of:photo){_,new in if let new{Task{await preparePhoto(new)}}}.sheet(isPresented:$showTransfer){if let thread{CreditTransferSheet(store:store,thread:thread,onSent:{await refresh()})}}.sheet(isPresented:$photoReady){NavigationStack{VStack{if let data=photoData,let image=UIImage(data:data){Image(uiImage:image).resizable().scaledToFit()};Text("照片仅发送给当前会话。")}.padding().tongThemeScreen().navigationTitle("发送照片").toolbar{ToolbarItem(placement:.cancellationAction){Button("取消"){photoReady=false;photoData=nil}};ToolbarItem(placement:.confirmationAction){Button("发送"){photoReady=false;Task{await sendPhoto()}}.disabled(photoBusy)}}}}}
 var composer:some View{
  VStack(alignment:.leading,spacing:6){
   if let q=editing ?? reply{HStack{Text(editing != nil ? "正在编辑消息":"回复："+q.body).lineLimit(1).font(.caption).foregroundStyle(.secondary);Spacer();Button{editing=nil;reply=nil;draft=""}label:{Image(systemName:"xmark.circle.fill")}}.padding(.horizontal,12)}
   if pending != nil{
    HStack{Label(photoBusy ? "正在发送照片…":"照片尚未确认，将自动同步",systemImage:"photo").font(.caption);Spacer();Button("取消待发送"){discardPending=true}.font(.caption).disabled(photoBusy)}.padding(.horizontal,12)
   }
   HStack(spacing:10){
    SpeechInputButton{words in draft += words}
    TextField("输入消息…",text:$draft).focused($composerFocused).submitLabel(.send).onSubmit{Task{await send()}}
     .padding(11).background(themeRose,in:RoundedRectangle(cornerRadius:15)).overlay(RoundedRectangle(cornerRadius:15).stroke(themeOutline))
    Button{composerFocused=false;withAnimation(.easeInOut(duration:0.18)){showMore.toggle()}}label:{
     Image(systemName:showMore ? "xmark":"plus").font(.system(size:22,weight:.medium)).foregroundStyle(plum)
      .frame(width:46,height:46).background(themeSky,in:RoundedRectangle(cornerRadius:15)).overlay(RoundedRectangle(cornerRadius:15).stroke(themeOutline))
    }.buttonStyle(.plain).accessibilityLabel(showMore ? "收起功能":"更多功能")
   }.padding(.horizontal,12).padding(.top,10).padding(.bottom,10)
   if showMore{
    Divider().opacity(0.45)
    HStack(alignment:.top,spacing:12){
     composerTile("相册",symbol:"photo.on.rectangle"){showMore=false;Task{await openPhotoPicker()}}.disabled(photoBusy || pending != nil)
     composerTile("拍摄",symbol:"camera"){showMore=false;Task{await openCamera()}}.disabled(photoBusy || pending != nil)
     composerTile("转潼币",symbol:"arrow.left.arrow.right.circle"){showMore=false;showTransfer=true}
     Spacer(minLength:0)
    }.padding(.horizontal,22).padding(.vertical,16).transition(.move(edge:.bottom).combined(with:.opacity))
   }
  }.background(themeSurface).overlay(alignment:.top){Rectangle().fill(themeOutline).frame(height:1)}.onChange(of:composerFocused){_,focused in if focused{withAnimation(.easeInOut(duration:0.18)){showMore=false}}}
 }
 func composerTile(_ title:String,symbol:String,action:@escaping()->Void)->some View{
  Button(action:action){VStack(spacing:7){Image(systemName:symbol).font(.system(size:24,weight:.semibold)).foregroundStyle(plum).frame(width:65,height:65).background(themeLavender,in:RoundedRectangle(cornerRadius:19)).overlay(RoundedRectangle(cornerRadius:19).stroke(themeOutline));Text(title).font(.footnote).foregroundStyle(plum)}.frame(width:76)}.buttonStyle(.plain).accessibilityLabel(title)
 }
 func openCamera()async{
  guard UIImagePickerController.isSourceTypeAvailable(.camera) else{note="当前设备没有可用相机。";return}
  await checkPhotos();guard photoEnabled else{note="照片功能暂时未连接，请稍后再试。";return}
  let status=AVCaptureDevice.authorizationStatus(for:.video)
  if status == .denied || status == .restricted{note="请在 iPhone 设置中允许潼Chat 使用相机。";return}
  if status == .notDetermined{guard await AVCaptureDevice.requestAccess(for:.video) else{note="未允许相机权限。";return}}
  showCamera=true
 }
 func prepareCapturedPhoto(_ image:UIImage){
  guard let jpeg=ChatPhotoCodec.jpeg(image,sizes:[(1600,0.82),(1280,0.74),(960,0.66),(720,0.60)],limit:1_048_576) else{note="照片无法读取或太大。";return}
  photoData=jpeg;photoReady=true
 }
 func retryPendingIfDue()async{
  guard pending != nil,!photoBusy,thread?.can_send==true,retryAttempts<4,Date()>=nextPhotoRetry else{return}
  await retryPhoto()
 }

 func bubble(_ m:Message)->some View{HStack(alignment:.top){if m.mine{Spacer(minLength:40)}else if let thread{NavigationLink{NativeProfile(store:store,handle:thread.username)}label:{Avatar(name:thread.name,username:thread.username,size:38)}};VStack(alignment:.leading,spacing:4){if let preview=m.reply_preview,m.recalled_at==nil{Text(preview).font(.caption).foregroundStyle(themeMuted).lineLimit(2)};if m.recalled_at != nil{Text("消息已撤回").italic().font(.footnote)}else if m.kind=="credit-transfer"{VStack(alignment:.leading,spacing:9){Label("潼币转账",systemImage:"star.fill").font(.subheadline.weight(.semibold));Text(coins(Int(m.body) ?? 0)+" 潼币").font(.system(size:28,weight:.semibold,design:.rounded));Divider();Text(m.mine ? "已转出 · 完成":"已到账 · 完成").font(.caption)}.frame(minWidth:185,alignment:.leading)}else if m.body=="[照片]"{ChatPhotoBubble(store:store,thread:id,attachment:m.id)}else if GameMessageInvite.parse(m.body) != nil{GameMessageInvite(store:store,bodyText:m.body)}else{Text(m.body).textSelection(.enabled)};HStack(spacing:4){Text(format(m.created_at)).font(.caption2);if m.edited_at != nil{Text("已编辑").font(.caption2)}}.foregroundStyle(themeMuted)}.padding(12).foregroundStyle(themeInk).background(m.kind=="credit-transfer" ? themeCredit : m.mine ? themeBubbleMine:themeBubbleOther,in:RoundedRectangle(cornerRadius:17)).overlay(RoundedRectangle(cornerRadius:17).stroke(m.kind=="credit-transfer" ? gold.opacity(0.8):themeOutline,lineWidth:0.7)).contextMenu{if m.recalled_at==nil&&m.kind != "credit-transfer"{Button("复制",systemImage:"doc.on.doc"){UIPasteboard.general.string=m.body};Button("回复",systemImage:"arrowshape.turn.up.left"){editing=nil;reply=m};if m.mine&&m.body != "[照片]"&&m.kind != "credit-transfer"{Button("编辑",systemImage:"pencil"){reply=nil;editing=m;draft=m.body}};if m.mine&&m.kind != "credit-transfer"{Button("撤回",systemImage:"arrow.uturn.backward",role:.destructive){recall=m}}}};if !m.mine{Spacer(minLength:40)}}}
 func format(_ value:String)->String{let iso=ISO8601DateFormatter();iso.formatOptions=[.withInternetDateTime,.withFractionalSeconds];let d=iso.date(from:value) ?? ISO8601DateFormatter().date(from:value);return d?.formatted(date:.abbreviated,time:.shortened) ?? String(value.prefix(16))}
 func merge(_ newer:[Message],changes:[MessageChange]=[]){var map=Dictionary(uniqueKeysWithValues:messages.map{($0.id,$0)});for m in newer{map[m.id]=m};for c in changes{if let m=map[c.id]{map[c.id]=Message(id:m.id,body:c.body ?? m.body,mine:m.mine,created_at:m.created_at,reply_preview:c.reply_preview ?? m.reply_preview,recalled_at:c.recalled_at ?? m.recalled_at,edited_at:c.edited_at ?? m.edited_at,reply_to_id:m.reply_to_id,kind:m.kind)}};messages=map.values.sorted{a,b in a.created_at==b.created_at ? a.id<b.id:a.created_at<b.created_at};for m in messages where m.recalled_at != nil{let key="dm-photo/"+id+"/"+m.id;DiskCache.remove(store.scope,key,persistent:true);DiskCache.remove(store.scope,key+"/thumb",persistent:true)};if let t=thread{DiskCache.save(LocalChatHistory(thread:t,messages:messages,hasMore:hasMore),store.scope,historyKey,persistent:true)}}
 func refresh()async{let scope=store.scope;do{let page=try await store.api.thread(id);guard !Task.isCancelled,scope==store.scope,page.thread.id==id else{return};thread=page.thread;if messages.isEmpty{hasMore=page.has_more==true};merge(page.messages,changes:page.changes ?? []);note="";if (thread?.unread ?? 0)>0,let m=page.messages.first,m.id != lastRead{_=try? await store.api.dm(["action":"read","id":id,"message":m.id]);lastRead=m.id};await refreshTransferCards()}catch let e as APIError where [403,404].contains(e.code){if scope==store.scope{messages=[];transferCards=[];transferHasMore=false;thread=nil;DiskCache.remove(scope,transferKey,persistent:true);DiskCache.remove(scope,historyKey,persistent:true);DiskCache.remove(scope,"thread/"+id);note=e.localizedDescription}}catch {if scope==store.scope{note="暂未同步 · 显示本机记录"}}}
 func loadOlder()async{guard (hasMore || transferHasMore),!loadingHistory else{return};loadingHistory=true;defer{loadingHistory=false};if hasMore,let first=messages.first{do{let page=try await store.api.thread(id,before:first);hasMore=page.has_more==true;merge(page.messages,changes:page.changes ?? [])}catch{note=error.localizedDescription}};if transferHasMore{await refreshTransferCards(older:true)}}
 func refreshTransferCards(older:Bool=false)async{
  let scope=store.scope;var args:[String:Any]=["thread":id]
  if older,let first=transferCards.first{args["before"]=first.created_at;args["prior"]=first.id}
  do{let data=try await store.api.wallet(TransferPage.self,"credit_transfer_cards",args:args);guard !Task.isCancelled,scope==store.scope,data.status=="ok" else{return}
   let oldEmpty=transferCards.isEmpty
   var map=Dictionary(uniqueKeysWithValues:transferCards.map{($0.id,$0)});for card in data.items where (1...1_000_000).contains(card.amount_cents){map[card.id]=card}
   transferCards=map.values.sorted{a,b in a.created_at==b.created_at ? a.id<b.id:a.created_at<b.created_at}
   if older || oldEmpty{transferHasMore=data.has_more}
   DiskCache.save(TransferHistory(items:transferCards,hasMore:transferHasMore),scope,transferKey,persistent:true)
  }catch{/* Retain existing server-verified transfer history during transient failures. */}
 }
 func openPhotoPicker()async{await checkPhotos();if photoEnabled{showPhotoPicker=true}else{note="照片功能暂时未连接，稍后可再次通过加号尝试。"}}
 func action(_ a:String)async{do{_=try await store.api.dm(["action":a,"id":id]);await refresh();await store.refresh();await checkPhotos()}catch{note=error.localizedDescription}}
 func mutate(_ a:String,message:Message)async{guard !sending else{return};sending=true;defer{sending=false};do{var p:[String:Any]=["action":a,"id":id,"message_id":message.id];if a=="edit"{p["body"]=draft.trimmingCharacters(in:.whitespacesAndNewlines)};let r=try await store.api.dm(p);if let m=r.message{merge([m])};if a=="edit"{editing=nil;draft=""};await refresh()}catch{note=error.localizedDescription}}
 func send()async{let value=draft.trimmingCharacters(in:.whitespacesAndNewlines);guard !sending,thread?.can_send==true,!value.isEmpty,value.unicodeScalars.count<=1000 else{return};if let editing{await mutate("edit",message:editing);return};if retryID.isEmpty||sentDraft != value{retryID=UUID().uuidString.lowercased();sentDraft=value};sending=true;defer{sending=false};do{var p:[String:Any]=["action":"send","id":id,"body":value,"message":retryID];if let reply{p["reply_to_id"]=reply.id};let r=try await store.api.dm(p);if let m=r.message{merge([m])};if draft.trimmingCharacters(in:.whitespacesAndNewlines)==value{draft=""};reply=nil;retryID="";await refresh()}catch{note="发送未确认："+error.localizedDescription}}
 func checkPhotos()async{guard thread?.can_send==true else{photoEnabled=false;return};do{let d=try await store.api.photoCall(PhotoCapability.self,"capabilities");photoEnabled=d.status=="ok"&&d.enabled==true&&d.version==2&&d.protocol=="account-private-jpeg-v2"}catch{photoEnabled=false}}
 func preparePhoto(_ item:PhotosPickerItem)async{defer{photo=nil};do{guard let data=try await item.loadTransferable(type:Data.self),data.count<=15*1024*1024,let im=UIImage(data:data),let jpeg=ChatPhotoCodec.jpeg(im,sizes:[(1600,0.82),(1280,0.74),(960,0.66),(720,0.60)],limit:1_048_576)else{throw APIError(code:0,detail:"照片无法读取或太大。")};photoData=jpeg;photoReady=true}catch{note=error.localizedDescription}}
 func sendPhoto()async{guard !photoBusy,pending==nil,let bytes=photoData,photoEnabled,thread?.can_send==true else{return};let packet=PhotoPending(thread:id,attachment:UUID().uuidString.lowercased(),bytes:bytes);DiskCache.save(packet,store.scope,pendingKey,persistent:true);DiskCache.write(bytes,store.scope,"dm-photo/"+id+"/"+packet.attachment,persistent:true);pending=packet;retryAttempts=0;nextPhotoRetry = .distantPast;photoData=nil;await retryPhoto()}
 func retryPhoto()async{guard !photoBusy,let p=pending,p.thread==id,thread?.can_send==true else{return};photoBusy=true;retryAttempts+=1;nextPhotoRetry=Date().addingTimeInterval(min(60,Double(5 * (1 << min(retryAttempts,4)))));defer{photoBusy=false};let scope=store.scope;do{let r=try await store.api.photoCall(PhotoReceipt.self,"send",args:["thread":p.thread,"attachment":p.attachment,"data":ChatPhotoCodec.encode(p.bytes)]);guard store.scope==scope else{return};guard r.status=="ok",r.attachment==p.attachment,["stored","already_anchored"].contains(r.relay_status ?? "")else{throw APIError(code:0,detail:"发送未获确认，请重试同一张照片。")};DiskCache.remove(scope,pendingKey,persistent:true);pending=nil;retryAttempts=0;await refresh()}catch{note="照片发送未确认，恢复连接后将自动核对。"}}
}
