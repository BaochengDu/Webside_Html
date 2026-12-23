import SwiftUI
import Combine

struct ArcadeCatalog:View{
 @ObservedObject var store:Store
 var body:some View{
  ScrollView{VStack(alignment:.leading,spacing:15){
   VStack(alignment:.leading,spacing:7){Label("单机小游戏",systemImage:"gamecontroller.fill").font(.largeTitle.bold()).foregroundStyle(themeInk);Text("六款原生街机 · 断网也能玩 · 独立积分").font(.subheadline).foregroundStyle(themeMuted)}.padding(18).frame(maxWidth:.infinity,alignment:.leading).background(themeSurface,in:RoundedRectangle(cornerRadius:20))
   ForEach(Array(ArcadeKind.allCases.enumerated()),id:\.offset){i,g in
    NavigationLink{ArcadePlayView(store:store,kind:g).toolbar(.hidden,for:.tabBar)}label:{
     HStack(spacing:14){Image(systemName:g.icon).font(.system(size:27,weight:.semibold)).foregroundStyle(i%2==0 ? themePink:plum).frame(width:58,height:58).background(i%2==0 ? themeBubbleMine:themeBubbleOther,in:RoundedRectangle(cornerRadius:17));VStack(alignment:.leading,spacing:5){Text(String(format:"%02d",i+1)+" / "+g.rawValue.uppercased()).font(.caption2.bold()).foregroundStyle(themeMuted);Text(g.title).font(.headline).foregroundStyle(themeInk);Text(g.desc).font(.caption).foregroundStyle(themeMuted).fixedSize(horizontal:false,vertical:true)};Spacer(minLength:0);Image(systemName:"chevron.right").foregroundStyle(plum)}
      .padding(13).frame(maxWidth:.infinity,alignment:.leading).background(themeSurface,in:RoundedRectangle(cornerRadius:18)).overlay(RoundedRectangle(cornerRadius:18).stroke(themeOutline,lineWidth:1))
    }.buttonStyle(.plain)
   }
  }.padding(16)}.tongThemeScreen().navigationTitle("单机小游戏").navigationBarTitleDisplayMode(.inline)
 }
}
private struct ArcadeTicket:Decodable{let ticket:String?;let best:Int?;let puzzle:String?}
private struct ArcadeRankReceipt:Decodable{}
struct ArcadePlayView:View{
 @ObservedObject var store:Store;let kind:ArcadeKind
 @State private var session:ArcadeSession
 @State private var best=0;@State private var map=1;@State private var speed=1;@State private var difficulty=SudokuDifficulty.easy
 @State private var lastTime=Date();@State private var touch:CGPoint?;@State private var confirmReset=false
 @State private var roundID=UUID();@State private var owner="";@State private var ticket:String?;@State private var pending=false;@State private var submitted=false;@State private var note="";@State private var showRank=false
 @Environment(\.scenePhase) private var scenePhase
 private let timer=Timer.publish(every:1.0/60,on:.main,in:.common).autoconnect()
 init(store:Store,kind:ArcadeKind){self.store=store;self.kind=kind;_session=State(initialValue:ArcadeSession(kind:kind))}
 var bestKey:String{"tongchat.arcade.best."+(store.scope.isEmpty ? "_guest":store.scope)+"."+kind.rawValue}
 var body:some View{
  ScrollView{VStack(spacing:14){
   HStack(spacing:8){stat("本局分数",session.score,themeBubbleMine);stat("本机最高",best,themeBubbleOther)}
   settings
   Text(session.phase == .ready ? kind.desc:session.note).font(.footnote.weight(.semibold)).foregroundStyle(themeMuted).frame(maxWidth:.infinity,alignment:.leading)
   if kind == .sudoku{sudokuPanel}else{gameBoard}
   if session.phase == .running && kind != .sudoku{controls}
   actions
   if session.phase == .finished{Label(kind == .sudoku ? "挑战完成！":"本局结束",systemImage:"sparkle").font(.headline).foregroundStyle(themeWarning)}
   HStack{Text(note.isEmpty ? "本地记录；联网且符合条件时同步站内积分。":note).font(.caption).foregroundStyle(themeMuted).frame(maxWidth:.infinity,alignment:.leading);Button("排行榜"){if session.phase == .running && kind != .sudoku{pause()};showRank=true}.buttonStyle(.bordered)}
  }.padding(14)}.tongThemeScreen().navigationTitle(kind.title).navigationBarTitleDisplayMode(.inline)
  .onAppear{best=UserDefaults.standard.integer(forKey:bestKey);lastTime=Date()}
  .onDisappear{if session.phase == .running{session.phase = .paused};roundID=UUID();ticket=nil;pending=false}
  .onChange(of:scenePhase){_,new in if new != .active && session.phase == .running{pause()}}
  .onReceive(timer){now in
   guard session.phase == .running,kind != .sudoku,kind != .merge else{return}
   let dt=max(0,now.timeIntervalSince(lastTime));lastTime=now;session.tick(dt);if session.phase == .finished{finish()}
  }
  .confirmationDialog("重新开始会丢弃当前未完成的对局。",isPresented:$confirmReset){Button("重新开始",role:.destructive){start()};Button("取消",role:.cancel){}}
  .sheet(isPresented:$showRank){ArcadeRankingView(store:store,kind:kind)}
 }
 func stat(_ title:String,_ score:Int,_ color:Color)->some View{VStack(alignment:.leading,spacing:5){Text(title).font(.caption).foregroundStyle(themeMuted);Text(score.formatted()).font(.title2.monospacedDigit().bold()).foregroundStyle(themeInk)}.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(color,in:RoundedRectangle(cornerRadius:16)).overlay(RoundedRectangle(cornerRadius:16).stroke(themeOutline,lineWidth:1))}
 @ViewBuilder var settings:some View{
  if kind == .thunder{HStack{Picker("地图",selection:$map){Text("小地图").tag(0);Text("中地图").tag(1);Text("大地图").tag(2)}.pickerStyle(.menu);Spacer();Picker("速度",selection:$speed){Text("慢").tag(0);Text("正常").tag(1);Text("快").tag(2);Text("疯狂").tag(3)}.pickerStyle(.menu)}.padding(8).background(themeSurface,in:RoundedRectangle(cornerRadius:12)).disabled(session.phase == .running || session.phase == .paused)}
  if kind == .sudoku{Picker("难度",selection:$difficulty){ForEach(SudokuDifficulty.allCases){d in Text("\(d.title) · \(d.points) 分").tag(d)}}.pickerStyle(.segmented).disabled(session.phase == .running || session.phase == .paused || pending)}
 }
 @ViewBuilder var actions:some View{
  HStack(spacing:8){
   Button(session.phase == .ready || session.phase == .finished ? "开始新局":"重新开始"){if session.phase == .running || session.phase == .paused{confirmReset=true}else{start()}}.buttonStyle(.borderedProminent).tint(themeAction).disabled(pending && kind == .sudoku)
   if session.phase == .running || session.phase == .paused{Button(session.phase == .paused ? "继续":"暂停"){pause()}.buttonStyle(.bordered)}
   if kind == .merge && session.phase == .running && session.score>0{Button("结束计分"){session.phase = .finished;finish()}.buttonStyle(.bordered)}
   if kind == .sudoku && pending && session.phase == .ready{Button("离线开始"){beginOffline()}.buttonStyle(.bordered)}
   Spacer(minLength:0)
  }
 }
 var gameBoard:some View{
  let dim=session.boardSize,ratio=dim.width/dim.height
  return GeometryReader{g in
   let width=min(g.size.width,g.size.height*ratio),height=width/ratio
   ZStack{
    ArcadeCanvas(session:session)
    if session.phase != .running{VStack(spacing:8){Image(systemName:session.phase == .paused ? "pause.circle.fill":session.phase == .finished ? "star.circle.fill":"play.circle.fill").font(.system(size:46)).foregroundStyle(plum);Text(session.phase == .ready ? "准备开始":session.phase == .paused ? "游戏暂停":"本局结束").font(.title2.bold()).foregroundStyle(themeInk);if session.phase == .finished{Text("\(session.score) 分").foregroundStyle(themeMuted)}}.padding(25).background(themeSurface,in:RoundedRectangle(cornerRadius:22))}
   }.frame(width:width,height:height).clipShape(RoundedRectangle(cornerRadius:15)).overlay(RoundedRectangle(cornerRadius:15).stroke(themeOutline,lineWidth:1.3)).contentShape(Rectangle())
   .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local).onChanged{v in
    guard session.phase == .running,width>0,height>0 else{return}
    if kind == .bricks{session.bricks.move(Double(v.location.x/width*dim.width));return}
    let prev=touch ?? v.startLocation,dx=v.location.x-prev.x,dy=v.location.y-prev.y
    if kind == .thunder{session.thunder.shift(Double(dx/width*dim.width),Double(dy/height*dim.height));touch=v.location}
    else if kind == .snake || kind == .blocks{if max(abs(dx),abs(dy))>=22{direction(dx,dy);touch=v.location}else if touch==nil{touch=prev}}
   }.onEnded{v in defer{touch=nil};guard session.phase == .running else{return};if kind == .merge && max(abs(v.translation.width),abs(v.translation.height))>=12{direction(v.translation.width,v.translation.height)}else if kind == .bricks{session.secondary()}})
   .frame(maxWidth:.infinity,maxHeight:.infinity)
  }.frame(height:kind == .blocks || kind == .thunder ? 405:kind == .bricks ? 360:330)
 }
 func direction(_ dx:CGFloat,_ dy:CGFloat){if abs(dx)>abs(dy){input(dx<0 ? .left:.right)}else{input(dy<0 ? .up:.down)}}
 func input(_ d:ArcadeDirection){session.input(d);if session.phase == .finished{finish()}}
 var controls:some View{
  HStack(spacing:8){
   ForEach(ArcadeDirection.allCases.filter{kind != .bricks || $0.dx != 0},id:\.self){d in Button{input(d)}label:{Image(systemName:kind == .blocks && d == .up ? "rotate.right":d.symbol)}.buttonStyle(.bordered).accessibilityLabel(kind == .blocks && d == .up ? "旋转":d.name)}
   if kind == .blocks || kind == .bricks{Button(kind == .blocks ? "直落":"发球"){session.secondary();if session.phase == .finished{finish()}}.buttonStyle(.borderedProminent).tint(themeAction)}
  }
 }
 var sudokuPanel:some View{
  let s=session.sudoku,conflicts=s.conflicts
  return VStack(spacing:10){
   LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:1),count:9),spacing:1){
    ForEach(0..<81,id:\.self){i in sudokuCell(s,i,conflicts)}
   }.padding(2).background(themeOutline,in:RoundedRectangle(cornerRadius:8))
   LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:5),spacing:5){ForEach(Array(1...9)+[0],id:\.self){v in Button(v==0 ? "清除":String(v)){session.fill(v);if session.phase == .finished{finish()}}.buttonStyle(.bordered).disabled(session.phase != .running || s.givens[s.selected]>0)}}
   if session.phase == .paused{Text("游戏暂停，继续后可填数。").font(.caption).foregroundStyle(themeMuted)}
  }
 }
 func sudokuCell(_ s:SudokuRound,_ i:Int,_ conflicts:Set<Int>)->some View{
  let current=s.selected==i,peer=(i/9==s.selected/9 || i%9==s.selected%9 || (i/27==s.selected/27 && i%9/3==s.selected%9/3)),wrong=conflicts.contains(i)
  let fill=current ? themeAction:wrong ? themeBubbleMine:s.givens[i]>0 ? themeLavender:peer ? themeBubbleOther:themeSurface
  let ink=current ? Color.white:wrong ? themeDanger:s.givens[i]>0 ? themeInk:plum
  return Button{session.sudoku.select(i)}label:{Text(s.values[i]==0 ? " ":String(s.values[i])).font(.system(.body,design:.monospaced).weight(s.givens[i]>0 ? .bold:.medium)).foregroundStyle(ink).frame(maxWidth:.infinity).aspectRatio(1,contentMode:.fit).background(fill)
   .overlay(alignment:.trailing){if i%3==2 && i%9 != 8{Rectangle().fill(plum).frame(width:2)}}
   .overlay(alignment:.bottom){if i/9%3==2 && i/9 != 8{Rectangle().fill(plum).frame(height:2)}}
  }.buttonStyle(.plain).disabled(session.phase != .running).accessibilityLabel("第 \(i/9+1) 行 \(i%9+1) 列，"+(s.values[i]==0 ? "空格":String(s.values[i]))+(s.givens[i]>0 ? "，题目数字":""))
 }
 func pause(){lastTime=Date();touch=nil;if session.phase == .running{session.phase = .paused}else if session.phase == .paused{session.phase = .running}}
 func beginOffline(){roundID=UUID();owner=store.scope;ticket=nil;pending=false;submitted=false;session=ArcadeSession(kind:kind,map:map,speed:speed,difficulty:difficulty);session.phase = .running;lastTime=Date();touch=nil;note="离线对局 · 仅记录本机最高分。"}
 func start(){
  roundID=UUID();let id=roundID,scope=store.scope;owner=scope;ticket=nil;submitted=false;touch=nil;lastTime=Date()
  let eligible=kind != .thunder || (map==1 && speed==1);pending=eligible && !scope.isEmpty
  session=ArcadeSession(kind:kind,map:map,speed:speed,difficulty:difficulty);if kind != .sudoku || !pending{session.phase = .running}
  if !pending{note=eligible ? "离线对局 · 本机记录。":"仅中地图、正常速度参与站内积分榜。";return}
  note="正在连接站内积分榜；断网仍可本地游玩。"
  Task{
   do{
    var body:[String:Any]=["action":"start","game":kind.rawValue];if kind == .sudoku{body["difficulty"]=difficulty.rawValue}
    let result=try await store.api.call(ArcadeTicket.self,"/api/game-rank",method:"POST",body:body)
    guard id==roundID,scope==store.scope,pending else{return};pending=false
    if kind == .sudoku{
     if let puzzle=result.puzzle,let t=result.ticket,!t.isEmpty,SudokuRound.legalPuzzle(puzzle){session=ArcadeSession(kind:kind,difficulty:difficulty,puzzle:puzzle);ticket=t}
     session.phase = .running;lastTime=Date()
    }else{ticket=result.ticket.flatMap{$0.isEmpty ? nil:$0}}
    if let remote=result.best,remote>best{best=remote;UserDefaults.standard.set(best,forKey:bestKey)}
    note=ticket==nil ? "榜单未连接，本局只记录本机。":"本局符合站内积分榜条件。"
    if session.phase == .finished{await submit()}
   }catch{guard id==roundID,scope==store.scope else{return};pending=false;note="暂时离线，本局只记录本机。";if kind == .sudoku && session.phase == .ready{session.phase = .running;lastTime=Date()}}
  }
 }
 func finish(){if session.score>best{best=session.score;UserDefaults.standard.set(best,forKey:bestKey)};if !pending{Task{await submit()}}}
 func submit()async{
  guard !submitted,session.phase == .finished,session.score>0,owner==store.scope,let t=ticket else{return}
  submitted=true;let id=roundID
  var body:[String:Any]=["action":"submit","game":kind.rawValue,"ticket":t]
  if kind == .sudoku{guard session.sudoku.solved else{return};body["board"]=session.sudoku.values.map(String.init).joined()}else{body["score"]=session.score}
  do{let _:ArcadeRankReceipt=try await store.api.call(ArcadeRankReceipt.self,"/api/game-rank",method:"POST",body:body);if id==roundID{note="本局成绩已同步至站内积分榜。"}}
  catch{if id==roundID{note="成绩已保存本机；榜单暂未确认同步。"}}
 }
}
private struct ArcadeRankingView:View{
 @ObservedObject var store:Store;let kind:ArcadeKind
 @Environment(\.dismiss) private var dismiss
 @State private var data:GameRankList?;@State private var note="正在加载…"
 var body:some View{NavigationStack{List{if let d=data{Section("我的成绩"){Text(d.selfRow.map{"第 \($0.rank) 名 · \($0.score) 分"} ?? "暂无上榜成绩")};Section("站内积分榜 · 前 20"){ForEach(Array(d.rows.prefix(20).enumerated()),id:\.offset){_,r in HStack{Text("\(r.rank)").foregroundStyle(plum);Text(r.nickname ?? "玩家");Spacer();Text(r.score.formatted()).monospacedDigit()}}}};if !note.isEmpty{Text(note).foregroundStyle(themeMuted)}}.tongThemeList().navigationTitle(kind.title+"积分榜").toolbar{ToolbarItem(placement:.cancellationAction){Button("关闭"){dismiss()}}}.refreshable{await load()}.task{await load()}}}
 func load()async{let key="arcade-rank/"+kind.rawValue;if let old=store.cached(GameRankList.self,key){data=old};do{data=try await store.api.call(GameRankList.self,"/api/game-rank?game="+kind.rawValue,cacheKey:key);note=""}catch{note="暂未连接榜单，不影响本地游戏。"}}
}
private struct ArcadeCanvas:View{
 let session:ArcadeSession
 private let colors:[Color]=[Color(red:0.47,green:0.83,blue:0.93),Color(red:0.96,green:0.82,blue:0.43),Color(red:0.71,green:0.61,blue:0.95),Color(red:0.53,green:0.84,blue:0.65),Color(red:0.96,green:0.52,blue:0.62),Color(red:0.53,green:0.65,blue:0.98),Color(red:0.98,green:0.68,blue:0.45)]
 private let tiles:[Color]=[Color(red:0.96,green:0.89,blue:0.98),Color(red:0.88,green:0.81,blue:1),Color(red:0.80,green:0.88,blue:1),Color(red:1,green:0.82,blue:0.92),Color(red:0.98,green:0.78,blue:0.65),Color(red:0.78,green:0.93,blue:0.84),Color(red:0.69,green:0.83,blue:1),Color(red:0.86,green:0.72,blue:0.99),Color(red:1,green:0.86,blue:0.51),Color(red:0.88,green:0.64,blue:0.97),Color(red:1,green:0.71,blue:0.87)]
 private let darkInk=Color(red:0.19,green:0.13,blue:0.24)
 var body:some View{
  Canvas{ctx,size in
   let dim=session.boardSize,sx=size.width/dim.width,sy=size.height/dim.height
   func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double)->CGRect{CGRect(x:CGFloat(x)*sx,y:CGFloat(y)*sy,width:CGFloat(w)*sx,height:CGFloat(h)*sy)}
   func fill(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color,_ radius:CGFloat=0){let r=rect(x,y,w,h);ctx.fill(radius>0 ? Path(roundedRect:r,cornerRadius:radius):Path(r),with:.color(color))}
   func circle(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color){ctx.fill(Path(ellipseIn:rect(x,y,w,h)),with:.color(color))}
   func gridTile(_ x:Int,_ y:Int,_ color:Color){fill(Double(x)+0.06,Double(y)+0.06,0.88,0.88,color,min(sx,sy)*0.16)}
   ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.color(session.kind == .thunder ? Color(red:0.14,green:0.09,blue:0.24):themeLavender))
   switch session.kind{
   case .snake:
    let g=session.snake;for y in 0..<17{for x in 0..<17 where (x+y)%2==0{fill(Double(x),Double(y),1,1,themeSurface.opacity(0.6))}};for (i,p) in g.body.enumerated(){gridTile(p.x,p.y,i==0 ? themeAction:themeOrchid)}
    if let f=g.food{circle(Double(f.x)+0.16,Double(f.y)+0.16,0.68,0.68,Color(red:0.94,green:0.32,blue:0.58));circle(Double(f.x)+0.27,Double(f.y)+0.25,0.18,0.18,.white.opacity(0.8))}
   case .blocks:
    let g=session.blocks;for y in 0..<20{for x in 0..<10{let k=g.board[y*10+x];gridTile(x,y,k<0 ? themeSurface:colors[k%colors.count])}}
    if !g.ended{var ghost=g.y;while g.fits(g.cells,g.x,ghost+1){ghost+=1};for p in g.cells where ghost+p.y>=0{ctx.stroke(Path(roundedRect:rect(Double(g.x+p.x)+0.08,Double(ghost+p.y)+0.08,0.84,0.84),cornerRadius:3),with:.color(themeOrchid),lineWidth:1.2)};for p in g.cells where g.y+p.y>=0{gridTile(g.x+p.x,g.y+p.y,colors[g.kind])}}
   case .merge:
    for i in session.merge.board.indices{let v=session.merge.board[i],x=i%4,y=i/4,c=v==0 ? themeSurface:tiles[min(tiles.count-1,max(0,Int(log2(Double(max(1,v))))-1))];fill(Double(x)+0.045,Double(y)+0.045,0.91,0.91,c,min(sx,sy)*0.14);if v>0{ctx.draw(Text(String(v)).font(.system(size:min(sx,sy)*(v>=10000 ? 0.26:v>=1000 ? 0.33:0.46),weight:.heavy,design:.rounded)).foregroundColor(darkInk),at:CGPoint(x:(CGFloat(x)+0.5)*sx,y:(CGFloat(y)+0.5)*sy))}}
   case .bricks:
    let g=session.bricks;for b in g.bricks{let r=b.rect;fill(r.x,r.y,r.w,r.h,tiles[(b.color+3)%tiles.count],4)};fill(g.bat,378,74,12,themeAction,4);circle(g.ball.x-6,g.ball.y-6,12,12,themePink)
   case .thunder:
    let g=session.thunder
    for star in g.stars{circle(star.x,star.y,2,2,.white.opacity(0.65))}
    for b in g.shots{fill(b.x,b.y,4,10,Color(red:0.60,green:0.89,blue:1),2)}
    for b in g.enemyShots{fill(b.x,b.y,4,10,Color(red:1,green:0.44,blue:0.63),2)}
    for e in g.enemies{let r=rect(e.x,e.y,e.size,e.size);var p=Path();p.move(to:CGPoint(x:r.midX,y:r.maxY));p.addLine(to:CGPoint(x:r.minX,y:r.minY));p.addLine(to:CGPoint(x:r.midX,y:r.minY+r.height*0.24));p.addLine(to:CGPoint(x:r.maxX,y:r.minY));p.closeSubpath();ctx.fill(p,with:.color(colors[(e.kind+4)%colors.count]))}
    for p in g.powers{circle(p.x,p.y,30,30,p.kind==0 ? .green:.yellow);ctx.draw(Text(p.kind==0 ? "+":"★").font(.system(size:max(9,18*sx),weight:.bold)).foregroundColor(darkInk),at:CGPoint(x:CGFloat(p.x+15)*sx,y:CGFloat(p.y+15)*sy))}
    for b in g.bursts{let t=max(0,(g.clock-b.time)/0.18),r=8+t*18;circle(b.x-r,b.y-r,r*2,r*2,.orange.opacity(1-t))}
    if g.clock>=g.shield || Int(g.clock*12)%2==0{let r=rect(g.ship.x,g.ship.y,30,30);var p=Path();p.move(to:CGPoint(x:r.midX,y:r.minY));p.addLine(to:CGPoint(x:r.minX,y:r.maxY));p.addLine(to:CGPoint(x:r.midX,y:r.maxY-r.height*0.22));p.addLine(to:CGPoint(x:r.maxX,y:r.maxY));p.closeSubpath();ctx.fill(p,with:.color(g.powered>g.clock ? .yellow:colors[2]));ctx.stroke(p,with:.color(.white),lineWidth:1);circle(g.ship.x+11,g.ship.y+10,8,8,colors[0])}
   case .sudoku:break
   }
  }.accessibilityLabel(session.kind.title+"游戏区域")
 }
}
