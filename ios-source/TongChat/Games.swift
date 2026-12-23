import Foundation
import SwiftUI

enum BoardKind:String,CaseIterable,Identifiable{case gomoku,tictactoe,connect4,reversi,memory,landlord;var id:String{rawValue};var title:String{switch self{case .gomoku:return "五子棋";case .tictactoe:return "井字棋";case .connect4:return "四子棋";case .reversi:return "黑白棋";case .memory:return "记忆翻牌";case .landlord:return "斗地主"}};var icon:String{switch self{case .gomoku:return "circle.grid.3x3.fill";case .tictactoe:return "number";case .connect4:return "circle.grid.3x3";case .reversi:return "circle.lefthalf.filled";case .memory:return "rectangle.on.rectangle.angled";case .landlord:return "suit.spade.fill"}};var seats:[Int]{switch self{case .gomoku,.memory:return [2,3];case .landlord:return [3];default:return [2]}};var dimensions:(Int,Int){switch self{case .gomoku:return(15,15);case .tictactoe:return(3,3);case .connect4:return(7,6);case .reversi:return(8,8);case .memory:return(4,4);case .landlord:return(0,0)}};var goal:Int{switch self{case .gomoku:return 5;case .tictactoe:return 3;case .connect4:return 4;default:return 0}}}
struct CardCombo:Codable{let type:String;let rank:Int?;let length:Int?;let chain:Int?}
struct CardPlay:Codable{let seat:Int;let cards:[Int];let combo:CardCombo?}
struct BoardState:Codable{
 var game:String;var players:Int?;var width:Int?;var height:Int?;var turn:Int;var board:[Int]?;var winner:Int?;var status:String;var ply:Int?;var lastMove:Int?;var winningLine:[Int]?;var scores:[Int]?;var reveal:[Int]?;var faces:[Int?]?;var cards:[Int]?;var seen:[Int]?;var winners:[Int]?;var passed:Int?;var phase:String?;var landlord:Int?;var highestBid:Int?;var bids:[Int?]?;var hand:[Int]?;var handCounts:[Int]?;var bottom:[Int]?;var lastPlay:CardPlay?;var winningSide:String?;var spring:String?;var termination:String?;var forcedWinnerSeat:Int?;var forfeitSeats:[Int]?
 static func start(_ game:BoardKind,_ players:Int)->BoardState {let (w,h)=game.dimensions;var board=Array(repeating:-1,count:w*h);if game == .reversi{board[27]=1;board[36]=1;board[28]=0;board[35]=0};var s=BoardState(game:game.rawValue,players:players,width:w,height:h,turn:0,board:board,status:"playing",ply:0);if game == .reversi{s.scores=[2,2]};if game == .memory{s.scores=Array(repeating:0,count:players);s.cards=(0..<w*h).map{$0/2}.shuffled();s.reveal=[];s.seen=[]};return s}
 var kind:BoardKind{BoardKind(rawValue:game) ?? .gomoku};var w:Int{width ?? kind.dimensions.0};var h:Int{height ?? kind.dimensions.1};var cells:[Int]{board ?? []};var n:Int{players ?? 2};var axes:[(Int,Int)]{[(1,0),(0,1),(1,1),(1,-1)]}
 func inside(_ x:Int,_ y:Int)->Bool{x>=0&&y>=0&&x<w&&y<h}
 func landing(_ x:Int)->Int?{guard x>=0,x<w else{return nil};return (0..<h).reversed().map{$0*w+x}.first{cells[$0] == -1}}
 func line(_ i:Int,_ seat:Int)->[Int]?{guard kind.goal>0,w>0 else{return nil};let x=i%w,y=i/w;for (dx,dy) in axes{var out=[i];for sign in [-1,1]{var a=x+dx*sign,b=y+dy*sign;while inside(a,b)&&cells[b*w+a]==seat{if sign == -1{out.insert(b*w+a,at:0)}else{out.append(b*w+a)};a+=dx*sign;b+=dy*sign}};if out.count>=kind.goal{return out}};return nil}
 func flips(_ i:Int,_ seat:Int)->[Int]{guard cells.indices.contains(i),cells[i] == -1,w>0 else{return []};let x=i%w,y=i/w;var out:[Int]=[];for (dx,dy) in axes{for sign in [-1,1]{var a=x+dx*sign,b=y+dy*sign,path:[Int]=[];while inside(a,b)&&cells[b*w+a]==1-seat{path.append(b*w+a);a+=dx*sign;b+=dy*sign};if !path.isEmpty&&inside(a,b)&&cells[b*w+a]==seat{out+=path}}};return out}
 func legal()->[Int]{guard status=="playing" else{return []};switch kind{case .connect4:return (0..<w).filter{landing($0) != nil};case .reversi:return cells.indices.filter{!flips($0,turn).isEmpty};case .memory:return cells.indices.filter{cells[$0] == -1 && !(reveal?.count==1&&reveal?.first==$0)};case .landlord:return [];default:return cells.indices.filter{cells[$0] == -1}}}
 mutating func finishScore(){guard let scores,let high=scores.max()else{return};winners=scores.indices.filter{scores[$0]==high};winner=winners?.count==1 ? winners?.first:nil;status=winner==nil ? "draw":"won"}
 func moving(_ move:Int)->BoardState?{guard legal().contains(move),let index=(kind == .connect4 ? landing(move):move)else{return nil};var s=self;let seat=turn;s.ply=(ply ?? 0)+1;s.lastMove=index
   if kind == .memory {guard let deck=cards,deck.indices.contains(index)else{return nil};var r=reveal?.count==1 ? reveal! : [];r.append(index);s.reveal=r;var seenSet=Set(seen ?? []);seenSet.insert(index);s.seen=Array(seenSet).sorted();if r.count==2{if deck[r[0]]==deck[r[1]]{s.board?[r[0]]=seat;s.board?[r[1]]=seat;s.scores?[seat]+=1;if !s.cells.contains(-1){s.finishScore()}}else{s.turn=(seat+1)%n}};return s}
   if kind == .reversi {let f=flips(index,seat);s.board?[index]=seat;for i in f{s.board?[i]=seat};s.scores=[s.cells.filter{$0==0}.count,s.cells.filter{$0==1}.count];s.turn=1-seat;s.passed=nil;if s.legal().isEmpty{s.turn=seat;if s.legal().isEmpty{s.finishScore()}else{s.passed=1-seat}};return s}
   s.board?[index]=seat;s.turn=(seat+1)%n;if let win=s.line(index,seat){s.status="won";s.winner=seat;s.winningLine=win}else if !s.cells.contains(-1){s.status="draw"};return s
 }
 func face(_ i:Int,hideMismatch:Bool)->Int?{guard cells.indices.contains(i)else{return nil};let visible=cells[i]>=0 || (!hideMismatch&&(reveal ?? []).contains(i));guard visible else{return nil};if let faces,faces.indices.contains(i){return faces[i]};if let cards,cards.indices.contains(i){return cards[i]};return nil}
 func mismatch()->Bool{guard kind == .memory,let r=reveal,r.count==2 else{return false};return r.allSatisfy{cells.indices.contains($0)&&cells[$0] == -1}}
 func npc()->Int?{let moves=legal();guard !moves.isEmpty else{return nil};if kind == .memory,let cards{let known=moves.filter{(seen ?? []).contains($0)};if let first=reveal?.first,reveal?.count==1,let found=known.first(where:{cards[$0]==cards[first]}){return found};if let pair=known.first(where:{m in known.contains{n in n != m&&cards[n]==cards[m]}}){return pair};return moves.first(where:{!(seen ?? []).contains($0)}) ?? moves.first}
   if kind == .reversi{let corners=Set([0,w-1,(h-1)*w,h*w-1]);return moves.max{a,b in scoreReversi(a,corners)<scoreReversi(b,corners)}}
   if kind == .tictactoe{return moves.max{a,b in minimax(moving(a)!,turn,1)<minimax(moving(b)!,turn,1)}}
   let seat=turn;for m in moves{if moving(m)?.winner==seat{return m}}
   for m in moves{guard let i=(kind == .connect4 ? landing(m):m)else{continue};for enemy in 0..<n where enemy != seat{var test=self;test.board?[i]=enemy;if test.line(i,enemy) != nil{return m}}}
   let cx=Double(w-1)/2,cy=Double(h-1)/2;return moves.max{a,b in let ia=kind == .connect4 ? landing(a)!:a;let ib=kind == .connect4 ? landing(b)!:b;return -abs(Double(ia%w)-cx)-abs(Double(ia/w)-cy)<(-abs(Double(ib%w)-cx)-abs(Double(ib/w)-cy))}
 }
 func scoreReversi(_ m:Int,_ corners:Set<Int>)->Int{guard let s=moving(m)else{return -10000};return (corners.contains(m) ? 1000:0)+(s.scores?[turn] ?? 0)-3*s.legal().count}
 func minimax(_ state:BoardState,_ seat:Int,_ depth:Int)->Int{if state.status=="won"{return state.winner==seat ? 10-depth:depth-10};if state.status=="draw"{return 0};let values=state.legal().compactMap{state.moving($0)}.map{minimax($0,seat,depth+1)};return state.turn==seat ? values.max() ?? 0:values.min() ?? 0}
}

extension BoardState {
 init(from decoder:Decoder)throws {
  let c=try decoder.container(keyedBy:CodingKeys.self)
  game=try c.decode(String.self,forKey:.game)
  players=try c.decodeIfPresent(Int.self,forKey:.players)
  width=try c.decodeIfPresent(Int.self,forKey:.width)
  height=try c.decodeIfPresent(Int.self,forKey:.height)
  turn=try c.decodeIfPresent(Int.self,forKey:.turn) ?? -1
  board=try c.decodeIfPresent([Int].self,forKey:.board)
  winner=try c.decodeIfPresent(Int.self,forKey:.winner)
  status=try c.decode(String.self,forKey:.status)
  ply=try c.decodeIfPresent(Int.self,forKey:.ply)
  lastMove=try c.decodeIfPresent(Int.self,forKey:.lastMove)
  winningLine=try c.decodeIfPresent([Int].self,forKey:.winningLine)
  scores=try c.decodeIfPresent([Int].self,forKey:.scores)
  reveal=try c.decodeIfPresent([Int].self,forKey:.reveal)
  faces=try c.decodeIfPresent([Int?].self,forKey:.faces)
  cards=try c.decodeIfPresent([Int].self,forKey:.cards)
  seen=try c.decodeIfPresent([Int].self,forKey:.seen)
  winners=try c.decodeIfPresent([Int].self,forKey:.winners)
  passed=try c.decodeIfPresent(Int.self,forKey:.passed)
  phase=try c.decodeIfPresent(String.self,forKey:.phase)
  landlord=try c.decodeIfPresent(Int.self,forKey:.landlord)
  highestBid=try c.decodeIfPresent(Int.self,forKey:.highestBid)
  bids=try c.decodeIfPresent([Int?].self,forKey:.bids)
  hand=try c.decodeIfPresent([Int].self,forKey:.hand)
  handCounts=try c.decodeIfPresent([Int].self,forKey:.handCounts)
  bottom=try c.decodeIfPresent([Int].self,forKey:.bottom)
  lastPlay=try c.decodeIfPresent(CardPlay.self,forKey:.lastPlay)
  winningSide=try c.decodeIfPresent(String.self,forKey:.winningSide)
  spring=try c.decodeIfPresent(String.self,forKey:.spring)
  termination=try c.decodeIfPresent(String.self,forKey:.termination)
  forcedWinnerSeat=try c.decodeIfPresent(Int.self,forKey:.forcedWinnerSeat)
  forfeitSeats=try c.decodeIfPresent([Int].self,forKey:.forfeitSeats)
 }
}
struct GameRankRow:Decodable{let rank:Int;let nickname:String?;let score:Int}
struct GameRankList:Decodable{let rows:[GameRankRow];let selfRow:GameRankRow?;enum CodingKeys:String,CodingKey{case rows;case selfRow="self"}}
struct RankResult:Decodable{let eligible:Bool?;let reason:String?;let deltas:[Int]?;let ratings:[Int]?}
struct GameRoom:Decodable{let id:String;let game:String;let seats:Int;let seat:Int;let joined:Int;let access:String;let status:String;let revision:Int;let state:BoardState?;let code:String?;let player_names:[String?]?;let rank_result:RankResult?;let disconnected:[Int]?;let forfeits:[Int]?;let hints:[[Int]]?}
struct RematchInfo:Decodable{let ready:[Bool];let present:[Bool];let target:String?;let solo:Bool}
struct GameCatalog:View{
 @ObservedObject var store:Store;let online:Bool
 var body:some View{List{Section{ForEach(BoardKind.allCases.filter{online||$0 != .landlord}){game in NavigationLink{GameLobby(store:store,game:game,online:online)}label:{HStack(spacing:14){Image(systemName:game.icon).font(.title2).foregroundStyle(plum).frame(width:48,height:48).background(themeBubbleMine,in:RoundedRectangle(cornerRadius:14));VStack(alignment:.leading,spacing:4){Text(game.title).font(.headline);Text(game.seats.map(String.init).joined(separator:" / ")+" 人游戏").font(.caption).foregroundStyle(.secondary)};Spacer()}.padding(.vertical,4)}}}}.tongThemeList().navigationTitle(online ? "联机小游戏":"单机小游戏")}
}
struct GameLobby:View{
 @ObservedObject var store:Store;let game:BoardKind;let online:Bool;@State private var seats=2;@State private var practice=false;@State private var room:GameRoom?;@State private var busy=false;@State private var code="";@State private var error="";@State private var rank:GameRankList?;@State private var showRank=false;@State private var resumed=false
 var body:some View{List{Section{VStack(alignment:.leading,spacing:10){Label(game.title,systemImage:game.icon).font(.largeTitle.bold());Text(online ? "和好友一起，或随机匹配玩家。":"只在人机练习，不上传成绩。").foregroundStyle(.secondary)}.padding(.vertical,8);if game.seats.count>1{Picker("人数",selection:$seats){ForEach(game.seats,id:\.self){n in Text("\(n) 人").tag(n)}}.pickerStyle(.segmented)}};if game != .landlord{Section("电脑对战"){Button("开始人机对战"){practice=true}.font(.headline);Text("离线练习，不计段位").font(.caption).foregroundStyle(.secondary)}};if online{Section("真人对战"){Button{Task{await resume(silent:false)}}label:{Label("恢复未结束的对局",systemImage:"arrow.clockwise")}.disabled(busy);Button("创建好友房"){Task{await enter("create")}};Button("在线匹配"){Task{await enter("match")}};TextField("12 位邀请码",text:$code).textInputAutocapitalization(.characters).autocorrectionDisabled();Button("加入房间"){Task{await enter("join")}}.disabled(code.count != 12);if busy{ProgressView("正在连接棋室…")}}};Section{Button(showRank ? "收起排行榜":"查看排行榜 · 前10"){showRank.toggle();if showRank{Task{await loadRank()}}};if showRank{if let rank{Text(rank.selfRow.map{"我的排名：第 \($0.rank) 名 · \($0.score) 分"} ?? "我的排名：暂无").font(.subheadline);ForEach(Array(rank.rows.prefix(10).enumerated()),id:\.offset){_,r in HStack{Text("\(r.rank)").foregroundStyle(.secondary);Text(r.nickname ?? "玩家");Spacer();Text("\(r.score)").monospacedDigit()}}}else{Text("正在加载排行榜…").font(.caption)}}};if !error.isEmpty{Text(error).font(.footnote).foregroundStyle(themeDanger)}}.tongThemeList().navigationTitle(game.title).task{if online && !resumed{resumed=true;await resume(silent:true)}}.onAppear{if !game.seats.contains(seats){seats=game.seats[0]}}.navigationDestination(isPresented:$practice){PracticeGame(kind:game,seats:seats)}.navigationDestination(isPresented:Binding(get:{room != nil},set:{if !$0{room=nil}})){if let room{OnlineGame(store:store,initial:room)}}}
 func enter(_ action:String)async{guard !busy else{return};busy=true;defer{busy=false};do{let p:[String:Any]=action=="join" ? ["action":action,"code":code.trimmingCharacters(in:.whitespacesAndNewlines).uppercased()]:["action":action,"game":game.rawValue,"seats":seats];room=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:p);error=""}catch{self.error=error.localizedDescription}}
 func resume(silent:Bool)async{
  guard !busy,online,store.account != nil else{return}
  busy=true;defer{busy=false};let scope=store.scope
  let key="tongchat.online-room."+scope+"."+game.rawValue
  if let previous=UserDefaults.standard.string(forKey:key){
   do{
    let r=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"get","room":previous])
    guard scope==store.scope,!practice,!Task.isCancelled else{return}
    room=r;error="";return
   }catch let e as APIError where [404,403,410].contains(e.code){UserDefaults.standard.removeObject(forKey:key)}
   catch{if !silent{self.error="暂时无法恢复，联网后再试。"};return}
  }
  do{
   let r=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"resume","game":game.rawValue])
   guard scope==store.scope,!practice,!Task.isCancelled else{return}
   if silent && r.forfeits?.contains(r.seat)==true{return}
   room=r;error=""
  }catch{if !silent{self.error=(error as? APIError)?.code==404 ? "没有未结束的对局。":error.localizedDescription}}
 }
 func loadRank()async{let key="game-rank/"+game.rawValue;rank=store.cached(GameRankList.self,key);do{rank=try await store.api.call(GameRankList.self,"/api/online-games?game="+game.rawValue,cacheKey:key);error=""}catch{self.error="排行榜暂未同步。"}}
}
struct BoardGrid:View{
 let state:BoardState;let canMove:Bool;let hideMismatch:Bool;let action:(Int)->Void
 let emojis=["🐱","🍒","⭐","🎵","🌸","🚀","🍀","🎁"]
 var body:some View{GeometryReader{geo in let dimension=min(geo.size.width,geo.size.height);let size=dimension/CGFloat(max(state.w,state.h));ZStack(alignment:.topLeading){if state.kind == .gomoku{Canvas{ctx,sz in var p=Path();for i in 0..<state.w{let x=(CGFloat(i)+0.5)*size;p.move(to:CGPoint(x:x,y:size/2));p.addLine(to:CGPoint(x:x,y:(CGFloat(state.h)-0.5)*size))};for i in 0..<state.h{let y=(CGFloat(i)+0.5)*size;p.move(to:CGPoint(x:size/2,y:y));p.addLine(to:CGPoint(x:(CGFloat(state.w)-0.5)*size,y:y))};ctx.stroke(p,with:.color(.brown.opacity(0.85)),lineWidth:1)}};VStack(spacing:0){ForEach(0..<state.h,id:\.self){row in HStack(spacing:0){ForEach(0..<state.w,id:\.self){col in let i=row*state.w+col;Button{action(state.kind == .connect4 ? col:i)}label:{cell(i,size:size)}.buttonStyle(.plain).disabled(!canMove || !state.legal().contains(state.kind == .connect4 ? col:i))}}}}}.frame(width:size*CGFloat(state.w),height:size*CGFloat(state.h)).background(state.kind == .gomoku ? Color(red:0.92,green:0.73,blue:0.45):state.kind == .reversi ? .green.opacity(0.55):state.kind == .connect4 ? .blue.opacity(0.3):paper,in:RoundedRectangle(cornerRadius:12)).frame(maxWidth:.infinity,maxHeight:.infinity)}.aspectRatio(CGFloat(max(state.w,1))/CGFloat(max(state.h,1)),contentMode:.fit)}
 func cell(_ i:Int,size:CGFloat)->some View{let owner=state.cells.indices.contains(i) ? state.cells[i]:-1;return ZStack{if state.kind != .gomoku{RoundedRectangle(cornerRadius:state.kind == .memory ? 6:2).stroke(.secondary.opacity(0.3),lineWidth:1)};if state.kind == .memory{if let face=state.face(i,hideMismatch:hideMismatch){RoundedRectangle(cornerRadius:6).fill(owner>=0 ? seatColor(owner).opacity(0.5):.white);Text(emojis[face % emojis.count]).font(.system(size:size*0.45))}else{RoundedRectangle(cornerRadius:6).fill(themeAction);Image(systemName:"sparkle").foregroundStyle(.white)}}else if owner>=0{if state.kind == .tictactoe{Text(owner==0 ? "×":"○").foregroundStyle(seatColor(owner)).font(.system(size:size*0.68,weight:.bold))}else{Circle().fill(seatColor(owner)).overlay(Circle().stroke(.gray.opacity(0.7),lineWidth:1)).frame(width:size*0.74,height:size*0.74)}}else if state.kind == .reversi&&canMove&&state.legal().contains(i){Circle().fill(.white.opacity(0.55)).frame(width:size*0.16,height:size*0.16)};if state.winningLine?.contains(i)==true{Circle().stroke(gold,lineWidth:2).frame(width:size*0.85,height:size*0.85)}}.frame(width:size,height:size).padding(state.kind == .memory ? 1:0).contentShape(Rectangle()).accessibilityLabel("第 \(i/state.w+1) 行第 \(i%state.w+1) 列")}
 func seatColor(_ seat:Int)->Color{if state.kind == .connect4{return seat==0 ? .red:.yellow};if state.kind == .tictactoe{return seat==0 ? plum:.orange};return seat==0 ? .black:seat==1 ? .white:.red}
}
struct PracticeGame:View{
 let kind:BoardKind;let seats:Int;@State private var state:BoardState;@State private var hide=false;@State private var tick=0
 init(kind:BoardKind,seats:Int){self.kind=kind;self.seats=seats;_state=State(initialValue:BoardState.start(kind,seats))}
 var body:some View{ScrollView{VStack(spacing:18){Text("人机练习 · 不计段位").font(.subheadline).foregroundStyle(.secondary);Text(state.status=="draw" ? "平局":state.status=="won" ? (state.winner==0 ? "你获胜！":"NPC 获胜"):state.turn==0 ? "轮到你":"NPC 思考中…").font(.title2.bold()).foregroundStyle(state.winner==0 ? themeWarning:themeInk);if let scores=state.scores{HStack{ForEach(scores.indices,id:\.self){i in Text((i==0 ? "你":"NPC \(i)")+"：\(scores[i])").padding(8).background(paper,in:Capsule())}}};BoardGrid(state:state,canMove:state.status=="playing"&&state.turn==0&&(!state.mismatch()||hide),hideMismatch:hide){m in advance(m)};Button("再来一局"){state=BoardState.start(kind,seats);hide=false;tick+=1}.buttonStyle(.borderedProminent).tint(themeAction)}.padding(16)}.tongThemeScreen().navigationTitle(kind.title).task(id:tick){await npcLoop()}}
 func advance(_ m:Int){if let next=state.moving(m){withAnimation(.easeOut(duration:0.2)){state=next;hide=false};tick+=1}}
 func npcLoop()async{if state.mismatch() && !hide{try? await Task.sleep(for:.milliseconds(1250));guard !Task.isCancelled else{return};hide=true};guard state.status=="playing",state.turn != 0 else{return};try? await Task.sleep(for:.milliseconds(350));guard !Task.isCancelled,let m=state.npc()else{return};advance(m)}
}

struct OnlineGame:View {
 @ObservedObject var store:Store
 @State private var room:GameRoom
 @State private var busy=false
 @State private var note=""
 @State private var selected:Set<Int>=[]
 @State private var rematch:RematchInfo?
 @State private var hideMemory=false
 @State private var dismissed=false
 @State private var confirmLeave=false
 @State private var selectionIndex:Int?=nil
 @State private var selectionMode=false
 @State private var visited:Set<Int>=[]
 @State private var hintIndex=0
 @State private var effect:GameCardEffect?
 @State private var effectNonce=0
 @Environment(\.dismiss) private var dismiss
 @Environment(\.scenePhase) private var scenePhase

 init(store:Store,initial:GameRoom){self.store=store;_room=State(initialValue:initial)}
 var kind:BoardKind{BoardKind(rawValue:room.game) ?? .gomoku}
 var finished:Bool{["won","draw"].contains(room.status)}
 var forfeited:Bool{room.forfeits?.contains(room.seat)==true}
 var active:Bool{room.status=="playing" && !forfeited}
 var roomKey:String{"tongchat.online-room."+store.scope+"."+room.game}
 var body:some View {
  ScrollView {
   VStack(spacing:16) {
    HStack{
     Label(room.access=="public" ? "公开匹配":"好友房",systemImage:room.access=="public" ? "globe":"person.2.fill")
     Spacer()
     Text("\(room.joined)/\(room.seats) 人")
    }.font(.caption.weight(.semibold)).foregroundStyle(.secondary)
    if let code=room.code,room.status=="lobby"{
     VStack{Text(code).font(.title.bold()).monospaced();ShareLink(item:"潼Chat \(kind.title) 邀请码：\(code)\nhttps://duyuetong.com/android-feature-trials/online-games.html?join=\(code)"){Label("分享邀请码",systemImage:"square.and.arrow.up")}}
      .padding().frame(maxWidth:.infinity).background(paper,in:RoundedRectangle(cornerRadius:15))
    }
    if room.status=="lobby"{
     ProgressView("等待其他玩家加入…").padding(30)
     Button("取消房间"){Task{await leave()}}.buttonStyle(.bordered)
    }
    if let s=room.state,room.status != "lobby"{
     Text(status(s)).font(.title2.bold()).foregroundStyle(finished && won(s) ? .orange:.primary)
     if kind == .landlord {landlord(s)}
     else {
      HStack(spacing:8){ForEach(0..<room.seats,id:\.self){n in
       let offline = presence(n)
       let scoreText: String = s.scores.flatMap { scores in scores.indices.contains(n) ? String(scores[n]) : nil } ?? (s.turn == n ? "当前回合" : "等待")
       VStack(spacing:5) {
        Text(name(n)).font(.subheadline.bold()).lineLimit(1)
        Text(offline ?? scoreText).font(.caption).foregroundStyle(offline == nil ? themeMuted:themeDanger)
       }
        .frame(maxWidth:.infinity).padding(10).background(s.turn==n ? themeBubbleMine:themeSurface,in:RoundedRectangle(cornerRadius:13)).overlay(RoundedRectangle(cornerRadius:13).stroke(s.turn==n ? themeOrchid:themeOutline,lineWidth:s.turn==n ? 1.5:1))
      }}
      BoardGrid(state:s,canMove:canMove(s)&&(!s.mismatch()||hideMemory),hideMismatch:hideMemory){m in Task{await move(m)}}
       .padding(8)
       .background(themeSurface,in:RoundedRectangle(cornerRadius:18))
       .overlay(RoundedRectangle(cornerRadius:18).stroke(plum.opacity(0.16),lineWidth:1))
     }
     if finished || forfeited {settlement(s)}
    }
    if !note.isEmpty {Label(note,systemImage:note.contains("连接") ? "wifi.slash":"info.circle").font(.footnote).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)}
   }.padding(16)
  }
  .tongThemeScreen().navigationTitle(kind.title).navigationBarBackButtonHidden()
  .toolbar{ToolbarItem(placement:.cancellationAction){Button("返回"){requestLeave()}.disabled(busy)}}
  .alert("确定退出本局？",isPresented:$confirmLeave){Button("继续游戏",role:.cancel){};Button("退出并认输",role:.destructive){Task{await leave()}}}message:{Text("退出本局将直接判负，即使队友最终获胜也不会改变结果。")}
  .task(id:scenePhase){if scenePhase == .active {rememberRoom();await poll()}}
  .task(id:room.revision){hideMemory=false;if room.state?.mismatch()==true{try? await Task.sleep(for:.milliseconds(1250));if !Task.isCancelled{hideMemory=true}}}
  .task(id:effectNonce){if effect != nil{try? await Task.sleep(for:.seconds(2.2));if !Task.isCancelled{effect=nil}}}
 }
 func rememberRoom(){
  guard !store.scope.isEmpty else{return}
  UserDefaults.standard.set(room.id,forKey:roomKey)
 }
 func name(_ n:Int)->String{
  if n==room.seat{return "你"}
  if let names=room.player_names,names.indices.contains(n),let name=names[n],!name.isEmpty{
   return name.replacingOccurrences(of:"（已判负）",with:"").replacingOccurrences(of:"（掉线托管）",with:"")
  }
  return "玩家 \(n+1)"
 }
 func presence(_ n:Int)->String?{
  if room.forfeits?.contains(n)==true{return "已判负"}
  if room.disconnected?.contains(n)==true{return "掉线托管"}
  return nil
 }
 func canMove(_ s:BoardState)->Bool{!busy && !forfeited && s.status=="playing" && s.turn==room.seat}
 func won(_ s:BoardState)->Bool{
  guard s.status=="won",!forfeited else{return false}
  if kind == .landlord,let l=s.landlord,let side=s.winningSide{return side=="landlord" ? room.seat==l:room.seat != l}
  return s.winner==room.seat
 }
 func status(_ s:BoardState)->String{
  if forfeited{return "你已判负"}
  if s.status=="draw"{return "平局"}
  if s.status=="won"{if won(s){return "你获胜！"};if kind == .landlord,let side=s.winningSide{return side=="landlord" ? "地主获胜":"农民获胜"};return s.winner.map{name($0)+" 获胜！"} ?? "本局结束"}
  if s.turn==room.seat{return "轮到你"}
  return s.turn>=0 ? "轮到 "+name(s.turn):"等待结算"
 }
 func settlement(_ s:BoardState)->some View{
  VStack(spacing:10){
   Text(forfeited ? "本局判负":s.status=="draw" ? "平局":won(s) ? "本局胜利":"本局失败")
    .font(.title.bold()).foregroundStyle(won(s) ? themeWarning:forfeited || s.status=="won" ? themeDanger:themeMuted)
   if forfeited{Text("退出或长时间掉线。").font(.caption).foregroundStyle(.secondary)}
   if let points=room.rank_result,points.eligible==true,let delta=points.deltas,let score=points.ratings,delta.indices.contains(room.seat),score.indices.contains(room.seat){Text("段位 \(delta[room.seat]>=0 ? "+":"")\(delta[room.seat]) · 当前 \(score[room.seat]) 分").font(.headline)}
   if finished{
    Button(rematch?.ready.indices.contains(room.seat)==true&&rematch?.ready[room.seat]==true ? "已准备":"再来一局"){Task{await ready()}}.buttonStyle(.borderedProminent).tint(themeAction).disabled(busy || rematch?.solo==true)
   }
   Button("返回游戏菜单"){requestLeave()}.buttonStyle(.bordered).disabled(busy)
  }.padding(18).frame(maxWidth:.infinity).background(themeSurface,in:RoundedRectangle(cornerRadius:20)).overlay(RoundedRectangle(cornerRadius:20).stroke((won(s) ? gold:plum).opacity(0.5),lineWidth:1))
 }
 func tableSeat(_ s:BoardState,_ n:Int)->some View {
  HStack(spacing:9){
   ZStack{
    Circle().fill(n==s.landlord ? gold:themeBubbleOther)
    Text(String(name(n).prefix(1))).font(.headline).foregroundStyle(n==s.landlord ? Color(red:0.19,green:0.13,blue:0.24):themeInk)
   }.frame(width:36,height:36)
   VStack(alignment:.leading,spacing:3){
    Text(name(n)).font(.subheadline.bold()).lineLimit(1).foregroundStyle(themeInk)
    HStack(spacing:5){
     if let landlord=s.landlord{Text(landlord==n ? "地主":"农民").font(.caption2.bold()).foregroundStyle(landlord==n ? themePink:themeMuted)}
     if let counts=s.handCounts,counts.indices.contains(n){Text("\(counts[n]) 张").font(.caption2).foregroundStyle(themeMuted)}
    }
    if let presence=presence(n){Text(presence).font(.caption2.bold()).foregroundStyle(themeWarning)}
    else if s.turn==n && s.status=="playing"{Text(n==room.seat ? "轮到你":s.phase=="bidding" ? "叫分中":"出牌中").font(.caption2.bold()).foregroundStyle(plum)}
   }
   Spacer(minLength:0)
  }.padding(9).background(s.turn==n ? themeBubbleMine:themeSurface,in:RoundedRectangle(cornerRadius:14)).overlay(RoundedRectangle(cornerRadius:14).stroke(s.turn==n ? themeOrchid:themeOutline,lineWidth:s.turn==n ? 1.5:1))
 }
 func landlord(_ s:BoardState)->some View{
  let cards=s.hand ?? []
  let mine=canMove(s)
  return VStack(spacing:12){
   VStack(spacing:12){
    HStack(spacing:8){
     Text("斗地主 · 三人牌桌").font(.caption.bold()).foregroundStyle(themeMuted);Spacer()
     Text("底牌").font(.caption).foregroundStyle(themeMuted)
     if let bottom=s.bottom,!bottom.isEmpty{
      HStack(spacing:3){ForEach(bottom,id:\.self){c in card(c,false,width:28,height:38)}}
     }else{
      HStack(spacing:3){ForEach(0..<3,id:\.self){_ in
       RoundedRectangle(cornerRadius:4).fill(themeAction).overlay(Image(systemName:"sparkle").foregroundStyle(gold)).frame(width:28,height:38)
      }}
     }
    }
    HStack(spacing:8){tableSeat(s,(room.seat+1)%3);tableSeat(s,(room.seat+2)%3)}
    ZStack{
     RoundedRectangle(cornerRadius:26).fill(themeSurface)
      .overlay(RoundedRectangle(cornerRadius:26).stroke(themeOutline,lineWidth:1))
     VStack(spacing:12){
      Text(s.phase=="bidding" ? "叫地主":s.lastPlay != nil ? "上一手":"新一轮").font(.caption.bold()).foregroundStyle(plum)
      if let last=s.lastPlay{
       Text(name(last.seat)+" · "+comboLabel(last.combo?.type)).foregroundStyle(themeInk).font(.headline)
       let lastCards=last.cards
       GeometryReader{g in
        let width=min(40,max(25,(g.size.width-2*CGFloat(max(lastCards.count-1,0)))/CGFloat(max(lastCards.count,1))))
        let step=lastCards.count>1 ? min(width+2,max(1,(g.size.width-width)/CGFloat(lastCards.count-1))):0
        let total=width+step*CGFloat(max(lastCards.count-1,0))
        ZStack(alignment:.leading){ForEach(Array(lastCards.enumerated()),id:\.element){i,c in card(c,false,width:width,height:width*1.35).offset(x:CGFloat(i)*step)}}.frame(width:total,height:60,alignment:.leading).frame(maxWidth:.infinity,maxHeight:.infinity)
       }.frame(height:60)
      }else{
       Text(s.phase=="bidding" ? "当前最高 \(s.highestBid ?? 0) 分":"等待首出").font(.headline).foregroundStyle(themeInk)
       Text(s.phase=="bidding" ? "3 分直接成为地主":"首出不能过牌").font(.caption).foregroundStyle(themeMuted)
      }
     }.padding(12)
     if let effect{CardEffectOverlay(effect:effect).id(effectNonce).allowsHitTesting(false)}
    }.frame(minHeight:160)
    tableSeat(s,room.seat)
   }.padding(12).background(themeCanvas,in:RoundedRectangle(cornerRadius:22)).overlay(RoundedRectangle(cornerRadius:22).stroke(themeOutline,lineWidth:1.5))
   HStack{
    Text("我的手牌").font(.headline)
    Spacer()
    Text("\(cards.count) 张 · 已选 \(selected.count) 张").font(.caption).foregroundStyle(.secondary)
   }
   if !cards.isEmpty {handFan(cards,enabled:mine && s.phase=="playing")}
   if s.status=="playing" && !forfeited {
    if s.phase=="bidding"{
     HStack{ForEach(0...3,id:\.self){v in
      Button(v==0 ? "不叫":"\(v) 分"){Task{await move(["type":"bid","value":v])}}.buttonStyle(.borderedProminent).tint(themeAction).disabled(!mine || (v>0 && v<=(s.highestBid ?? 0)))
     }}
    }else{
     Text("点按或滑过牌面选择，已选牌可再次滑过取消。").font(.caption2).foregroundStyle(.secondary)
     HStack(spacing:12){
      Button{nextHint(s)}label:{Label("提示",systemImage:"lightbulb")}.buttonStyle(.bordered).disabled(!mine)
      Button("过牌"){Task{await move(["type":"pass"])}}.buttonStyle(.bordered).disabled(!mine || s.lastPlay==nil || s.lastPlay?.seat==room.seat)
      Button("出牌"){Task{await move(["type":"play","cards":Array(selected).sorted()])}}.buttonStyle(.borderedProminent).tint(themeAction).disabled(!mine || selected.isEmpty)
     }
    }
   }
  }
 }
 func comboLabel(_ type:String?)->String{
  let names=["single":"单牌","pair":"对子","triple":"三张","straight":"顺子","pair-run":"连对","triple-single":"三带一","triple-pair":"三带二","airplane":"飞机","airplane-singles":"飞机带单","airplane-pairs":"飞机带对","bomb":"炸弹","rocket":"王炸","four-singles":"四带二","four-pairs":"四带两对"]
  return type.flatMap{names[$0]} ?? "出牌"
 }
 func handFan(_ cards:[Int],enabled:Bool)->some View{
  GeometryReader{g in
   let width=min(55,max(40,g.size.width*0.14))
   let step=cards.count>1 ? min(width+2,max(1,(g.size.width-width)/CGFloat(cards.count-1))):0
   let total=width+step*CGFloat(max(cards.count-1,0))
   let offset=(g.size.width-total)/2
   ZStack(alignment:.topLeading){
    ForEach(Array(cards.enumerated()),id:\.element){i,c in
     card(c,selected.contains(c),width:width,height:70)
      .offset(x:offset+CGFloat(i)*step,y:selected.contains(c) ? 0:15)
      .zIndex(Double(i))
      .accessibilityAddTraits(selected.contains(c) ? [.isSelected]:[])
      .accessibilityAction{if enabled{toggleCard(c)}}
    }
   }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).contentShape(Rectangle())
    .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local).onChanged{v in
     guard enabled,total>0,v.location.x>=offset,v.location.x<=offset+total,v.location.y>=0,v.location.y<=85 else{return}
     let i=step>0 ? max(0,min(cards.count-1,Int((v.location.x-offset)/step))):0
     guard cards.indices.contains(i) else{return}
     if selectionIndex==nil{
      selectionMode = !selected.contains(cards[i]);visited=[]
     }
     let start=selectionIndex ?? i
     for j in min(start,i)...max(start,i) where !visited.contains(cards[j]){
      visited.insert(cards[j])
      if selectionMode{selected.insert(cards[j])}else{selected.remove(cards[j])}
     }
     selectionIndex=i
    }.onEnded{_ in selectionIndex=nil;visited=[]})
  }.frame(height:88).padding(.vertical,4)
 }
 func toggleCard(_ c:Int){if selected.contains(c){selected.remove(c)}else{selected.insert(c)}}
 func nextHint(_ s:BoardState){
  let hints=(room.hints ?? []).filter{!$0.isEmpty && Set($0).isSubset(of:Set(s.hand ?? []))}
  guard !hints.isEmpty else{note="没有可压牌的组合，可选择过牌。";return}
  selected=Set(hints[hintIndex % hints.count]);hintIndex=(hintIndex+1)%hints.count
  note="已选择推荐组合，再点提示可切换。"
 }
 func card(_ c:Int,_ selected:Bool,width:CGFloat=42,height:CGFloat=57)->some View{
  let labels=["3","4","5","6","7","8","9","10","J","Q","K","A","2"]
  let suits=["♠","♥","♣","♦"],rank=c==52 ? "小王":c==53 ? "大王":(c>=0&&c<52 ? labels[c/4]:"?")
  let color:Color=c==53||c%4==1||c%4==3 ? .red:.black
  return VStack(alignment:.leading,spacing:2){
   Text(rank).font(.system(size:width*0.30,weight:.bold)).minimumScaleFactor(0.7).lineLimit(1)
   if c>=0&&c<52{Text(suits[c%4]).font(.system(size:width*0.35,weight:.semibold))}
   Spacer(minLength:0)
  }.frame(maxWidth:.infinity,alignment:.topLeading).padding(5)
   .foregroundStyle(color).frame(width:width,height:height)
   .background(selected ? themeCardPicked:.white,in:RoundedRectangle(cornerRadius:6))
   .overlay(RoundedRectangle(cornerRadius:6).stroke(selected ? themeCardBorder:.gray.opacity(0.6),lineWidth:selected ? 2:0.8))
   .shadow(color:.black.opacity(0.15),radius:2,x:0,y:2)
 }
 func apply(_ update:GameRoom,animate:Bool=true){
  let previous=room
  if update.id != previous.id || update.revision != previous.revision {
   selected.removeAll();hintIndex=0;selectionIndex=nil;visited=[]
  }
  if animate,update.id==previous.id,update.revision>previous.revision,update.game=="landlord"{
   let current=update.state,old=previous.state
   if let spring=current?.spring,spring != old?.spring{
    effect = spring=="anti-spring" ? .antiSpring:.spring;effectNonce+=1
   }else if let play=current?.lastPlay,play.cards != old?.lastPlay?.cards || play.seat != old?.lastPlay?.seat {
    let t=play.combo?.type ?? ""
    if t.hasPrefix("airplane"){effect = .plane;effectNonce+=1}
    else if t=="bomb"{effect = .bomb;effectNonce+=1}
    else if t=="rocket"{effect = .rocket;effectNonce+=1}
   }
  }else if update.id != previous.id{effect=nil}
  room=update;rememberRoom()
 }
 func move(_ value:Any)async{
  guard let s=room.state,canMove(s) else{return}
  busy=true;defer{busy=false};let id=room.id
  do{
   let update=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"move","room":id,"revision":room.revision,"move":value])
   guard !dismissed,room.id==id else{return}
   apply(update);selected.removeAll();note=""
  }catch{note=error.localizedDescription}
 }
 func poll()async{
  while !Task.isCancelled && !dismissed{
   if !busy{
    let id=room.id
    do{
     if finished{
      let r=try await store.api.call(RematchInfo.self,"/api/online-games",method:"POST",body:["action":"rematch_status","room":id])
      guard room.id==id,!dismissed,!Task.isCancelled else{return}
      rematch=r
      if let next=r.target{
       let update=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"get","room":next])
       guard room.id==id,!dismissed,!Task.isCancelled else{return};apply(update,animate:false);rematch=nil
      }
     }else if ["lobby","playing"].contains(room.status){
      let next=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"get","room":id])
      if room.id==id,!busy,!dismissed,!Task.isCancelled,next.revision>=room.revision{apply(next)}
     }
     if note.contains("正在重新连接"){note=""}
    }catch{
     if Task.isCancelled{return}
     note="正在重新连接…"
    }
   }
   try? await Task.sleep(for:.seconds(2))
  }
 }
 func ready()async{
  guard !busy,finished else{return};busy=true;defer{busy=false}
  do{
   let r=try await store.api.call(RematchInfo.self,"/api/online-games",method:"POST",body:["action":"rematch_ready","room":room.id])
   rematch=r;note="已准备，等待其他玩家。"
   if let next=r.target{let update=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"get","room":next]);apply(update,animate:false);rematch=nil}
  }catch{note=error.localizedDescription}
 }
 func requestLeave(){if active{confirmLeave=true}else{Task{await leave()}}}
 func leave()async{
  guard !busy else{return};busy=true;defer{busy=false}
  do{
   if room.status=="lobby"{
    let _:EmptyResult=try await store.api.call(EmptyResult.self,"/api/online-games",method:"POST",body:["action":"cancel","room":room.id])
   }else if finished{
    let _:RematchInfo=try await store.api.call(RematchInfo.self,"/api/online-games",method:"POST",body:["action":"rematch_leave","room":room.id])
   }else if room.status=="playing" && !forfeited{
    let r=try await store.api.call(GameRoom.self,"/api/online-games",method:"POST",body:["action":"resign","room":room.id])
    guard r.forfeits?.contains(r.seat)==true || r.state?.forfeitSeats?.contains(r.seat)==true else{note="服务器尚未确认认输，请稍后重试。";return}
   }
   UserDefaults.standard.removeObject(forKey:roomKey);dismissed=true;dismiss()
  }catch{note=error.localizedDescription}
 }
}

private enum GameCardEffect:String {
 case plane,bomb,rocket,spring,antiSpring="anti-spring"
 var title:String{switch self{case .plane:return "飞机！";case .bomb:return "炸弹！";case .rocket:return "王炸！";case .spring:return "春天！";case .antiSpring:return "反春！"}}
 var glyph:String{switch self{case .plane:return "✈️";case .bomb:return "💥";case .rocket:return "🚀";case .spring,.antiSpring:return "🌸"}}
}
private struct CardEffectOverlay:View{
 let effect:GameCardEffect
 @Environment(\.accessibilityReduceMotion) private var reduceMotion
 @State private var animate=false
 var body:some View{
  GeometryReader{g in ZStack{
   Color.black.opacity(0.14)
   if effect == .plane || effect == .rocket {
    Text(effect.glyph).font(.system(size:56)).offset(x:reduceMotion ? 0:animate ? g.size.width*0.50:-g.size.width*0.50,y:effect == .rocket ? (animate ? -g.size.height*0.30:g.size.height*0.30):12).rotationEffect(.degrees(effect == .plane ? -10:0))
    if effect == .rocket{
     Text("☁️").font(.system(size:68)).scaleEffect(animate ? 1.5:0.1).opacity(animate ? 0.8:0)
    }
   }else{
    ForEach(0..<12,id:\.self){i in
     let angle=Double(i)*Double.pi/6
     Text(effect == .bomb ? "✦":"🌸").font(.system(size:effect == .bomb ? 18:23)).foregroundStyle(gold)
      .offset(x:animate ? CGFloat(cos(angle))*g.size.width*0.39:0,y:animate ? CGFloat(sin(angle))*g.size.height*0.38:0).opacity(animate ? 0.8:0.3)
    }
    Text(effect.glyph).font(.system(size:65)).scaleEffect(animate ? 1.0:0.35)
   }
   Text(effect.title).font(.system(.title,design:.rounded).bold()).foregroundStyle(gold).shadow(color:.black,radius:4).offset(y:-g.size.height*0.27)
  }.frame(maxWidth:.infinity,maxHeight:.infinity).clipShape(RoundedRectangle(cornerRadius:26))}
  .onAppear{withAnimation(reduceMotion ? nil:.easeOut(duration:1.2)){animate=true}}
  .accessibilityLabel(effect.title)
 }
}
