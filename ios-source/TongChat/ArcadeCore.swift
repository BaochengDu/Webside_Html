import Foundation

enum ArcadeKind:String,CaseIterable,Identifiable{
 case thunder,snake,blocks,bricks,merge,sudoku
 var id:String{rawValue}
 var title:String{switch self{case .thunder:return "雷霆战机";case .snake:return "贪吃蛇";case .blocks:return "俄罗斯方块";case .bricks:return "打砖块";case .merge:return "2048";case .sudoku:return "数独"}}
 var icon:String{switch self{case .thunder:return "airplane";case .snake:return "circle.grid.3x3.fill";case .blocks:return "square.stack.3d.up.fill";case .bricks:return "square.grid.3x2.fill";case .merge:return "square.grid.2x2.fill";case .sudoku:return "number.square"}}
 var desc:String{switch self{case .thunder:return "驾驶战机，自动射击，迎战敌机。";case .snake:return "吃球变长，注意分数倒计时和墙壁。";case .blocks:return "旋转与堆叠，排满一行就能消除。";case .bricks:return "横拖挡板，接球击碎彩色砖块。";case .merge:return "滑动相同数字并合并，挑战 2048。";case .sudoku:return "九宫格，简单、普通、困难三档。"}}
}
enum ArcadePhase:Equatable{case ready,running,paused,finished}
enum ArcadeDirection:CaseIterable,Hashable{
 case left,right,up,down
 var dx:Int{self == .left ? -1:self == .right ? 1:0}
 var dy:Int{self == .up ? -1:self == .down ? 1:0}
 var symbol:String{switch self{case .left:return "arrow.left";case .right:return "arrow.right";case .up:return "arrow.up";case .down:return "arrow.down"}}
 var name:String{switch self{case .left:return "左";case .right:return "右";case .up:return "上";case .down:return "下"}}
}
struct ArcadeCell:Hashable{var x:Int;var y:Int}
func arcadeClamp(_ v:Double,_ a:Double,_ b:Double)->Double{max(a,min(v,b))}
struct ArcadePoint{var x:Double;var y:Double}
struct ArcadeRect{
 var x:Double;var y:Double;var w:Double;var h:Double
 func hits(_ r:ArcadeRect)->Bool{x<r.x+r.w && x+w>r.x && y<r.y+r.h && y+h>r.y}
 func circle(_ cx:Double,_ cy:Double,_ r:Double)->Bool{let dx=cx-arcadeClamp(cx,x,x+w),dy=cy-arcadeClamp(cy,y,y+h);return dx*dx+dy*dy<=r*r}
}
struct SnakeRound{
 var body=[ArcadeCell(x:8,y:8),ArcadeCell(x:7,y:8),ArcadeCell(x:6,y:8)]
 var direction=ArcadeDirection.right;var queue=[ArcadeDirection]();var food:ArcadeCell?=ArcadeCell(x:12,y:8)
 var age=0.0;var elapsed=0.0;var eaten=0;var score=0;var ended=false;var won=false
 static func fruitPoints(_ age:Double)->Int{max(0,10-Int(floor(max(0,age-2)*2+0.00000001)))}
 mutating func input(_ d:ArcadeDirection){let prev=queue.last ?? direction;if queue.count<2 && prev.dx*d.dx+prev.dy*d.dy==0{queue.append(d)}}
 mutating func tick(_ dt:Double){
  guard !ended else{return};elapsed+=dt
  var step=max(0.072,0.18-Double(eaten)*0.005)
  while elapsed>=step && !ended{
   elapsed-=step;age+=step;if !queue.isEmpty{direction=queue.removeFirst()}
   let h=ArcadeCell(x:body[0].x+direction.dx,y:body[0].y+direction.dy),ate=h==food
   if !(0..<17).contains(h.x) || !(0..<17).contains(h.y) || (ate ? body:Array(body.dropLast())).contains(h){ended=true;return}
   body.insert(h,at:0)
   if ate{score+=Self.fruitPoints(age);eaten+=1;age=0;let taken=Set(body);food=(0..<289).map{ArcadeCell(x:$0%17,y:$0/17)}.filter{!taken.contains($0)}.randomElement();if food==nil{ended=true;won=true}}
   else{body.removeLast()}
   step=max(0.072,0.18-Double(eaten)*0.005)
  }
 }
}
struct MergeRound{
 var board=Array(repeating:0,count:16);var score=0;var ended=false;var won=false
 init(){spawn();spawn()}
 mutating func spawn(){if let i=board.indices.filter({board[$0]==0}).randomElement(){board[i]=Double.random(in:0..<1)<0.9 ? 2:4}}
 static func moved(_ board:[Int],_ d:ArcadeDirection)->([Int],Int){
  var result=Array(repeating:0,count:16),points=0
  for row in 0..<4{
   var ids=(0..<4).map{d.dx != 0 ? row*4+$0:$0*4+row}
   if d == .right || d == .down{ids.reverse()}
   let vals=ids.map{board[$0]}.filter{$0>0};var i=0,j=0
   while i<vals.count{var v=vals[i];i+=1;if i<vals.count && vals[i]==v{v*=2;points+=v;i+=1};result[ids[j]]=v;j+=1}
  }
  return(result,points)
 }
 var hasMoves:Bool{board.contains(0) || board.indices.contains{i in (i%4<3 && board[i]==board[i+1]) || (i<12 && board[i]==board[i+4])}}
 mutating func input(_ d:ArcadeDirection){guard !ended else{return};let (next,points)=Self.moved(board,d);if next != board{board=next;score+=points;spawn();won=won || board.contains(where:{$0>=2048})};ended = !hasMoves}
}
struct BlockRound{
 static let shapes:[[ArcadeCell]]={
  let raw:[[(Int,Int)]]=[[(0,1),(1,1),(2,1),(3,1)],[(0,0),(1,0),(0,1),(1,1)],[(1,0),(0,1),(1,1),(2,1)],[(1,0),(2,0),(0,1),(1,1)],[(0,0),(1,0),(1,1),(2,1)],[(0,0),(0,1),(1,1),(2,1)],[(2,0),(0,1),(1,1),(2,1)]]
  return raw.map{$0.map{ArcadeCell(x:$0.0,y:$0.1)}}
 }()
 static let sizes=[4,2,3,3,3,3,3]
 var board=Array(repeating:-1,count:200);var bag=[Int]();var kind=0;var next=0;var cells=[ArcadeCell]();var x=3;var y=0;var lines=0;var score=0;var elapsed=0.0;var ended=false
 init(){next=pick();newPiece()}
 mutating func pick()->Int{if bag.isEmpty{bag=Array(0..<7).shuffled()};return bag.removeLast()}
 mutating func newPiece(){kind=next;next=pick();cells=Self.shapes[kind];x=3;y=0;if !fits(cells,x,y){ended=true}}
 func fits(_ p:[ArcadeCell],_ xx:Int,_ yy:Int)->Bool{p.allSatisfy{c in let px=xx+c.x,py=yy+c.y;return px>=0 && px<10 && py<20 && (py<0 || board[py*10+px]<0)}}
 @discardableResult mutating func shift(_ dx:Int,_ dy:Int)->Bool{guard fits(cells,x+dx,y+dy)else{return false};x+=dx;y+=dy;return true}
 mutating func rotate(){guard kind != 1 else{return};let n=Self.sizes[kind],changed=cells.map{ArcadeCell(x:n-1-$0.y,y:$0.x)};for (dx,dy) in [(0,0),(-1,0),(1,0),(-2,0),(2,0),(0,-1),(0,-2)] where fits(changed,x+dx,y+dy){x+=dx;y+=dy;cells=changed;return}}
 mutating func lock(){
  guard !ended else{return};if cells.contains(where:{y+$0.y<0}){ended=true;return}
  for c in cells{board[(y+c.y)*10+x+c.x]=kind}
  var remain=[[Int]]()
  for r in 0..<20{let row=Array(board[r*10..<r*10+10]);if row.contains(-1){remain.append(row)}}
  let n=20-remain.count;if n>0{score += [0,100,300,500,800][min(4,n)]*(1+lines/10);lines+=n};board=Array(repeating:-1,count:n*10)+remain.flatMap{$0};elapsed=0;newPiece()
 }
 mutating func input(_ d:ArcadeDirection){guard !ended else{return};switch d{case .left:_=shift(-1,0);case .right:_=shift(1,0);case .up:rotate();case .down:if shift(0,1){score+=1}else{lock()};elapsed=0}}
 mutating func drop(){guard !ended else{return};var n=0;while shift(0,1){n+=1};score+=n*2;lock()}
 mutating func tick(_ dt:Double){guard !ended else{return};elapsed+=dt;let interval=max(0.1,0.75*pow(0.83,Double(lines/10)));if elapsed>=interval{elapsed-=interval;if !shift(0,1){lock()}}}
}
struct BrickCell{let rect:ArcadeRect;let color:Int}
struct BrickRound{
 var bat=143.0;var ball=ArcadePoint(x:180,y:371);var vx=0.0;var vy=0.0;var bricks=[BrickCell]()
 var lives=3;var level=1;var wait=1.05;var aim=1.0;var score=0;var ended=false
 init(){newLevel()}
 mutating func newLevel(){bricks=(0..<35).map{BrickCell(rect:ArcadeRect(x:14+Double($0%7)*48,y:52+Double($0/7)*22,w:44,h:16),color:$0/7)};resetBall()}
 mutating func resetBall(){ball=ArcadePoint(x:bat+37,y:371);vx=0;vy=0;wait=1.05}
 mutating func move(_ mid:Double){bat=arcadeClamp(mid-37,4,282);if wait>0{ball.x=bat+37}}
 mutating func serve(){if wait>0{wait=0;vx=145*aim;vy = -205-Double(min(level-1,9))*20;aim = -aim}}
 mutating func tick(_ dt:Double){
  guard !ended else{return};if wait>0{ball.x=bat+37;if dt>=wait{serve()}else{wait-=dt};return}
  let n=max(1,Int(ceil(dt*160))),step=dt/Double(n)
  for _ in 0..<n{
   let ox=ball.x,oy=ball.y;var xx=ox+vx*step,yy=oy+vy*step
   if xx<6 || xx>354{xx=arcadeClamp(xx,6,354);vx = -vx}
   if yy<6{yy=6;vy=abs(vy)}
   if vy>0 && oy+6<=378 && yy+6>=378 && xx>=bat-6 && xx<=bat+80{yy=372;let pos=arcadeClamp((xx-bat-37)/37,-1,1),speed=min(440,hypot(vx,vy)*1.025);vx=sin(pos*1.02)*speed;vy = -cos(pos*1.02)*speed}
   if let i=bricks.firstIndex(where:{$0.rect.circle(xx,yy,6)}){let r=bricks[i].rect;if oy<=r.y-6 || oy>=r.y+r.h+6{yy=oy;vy = -vy}else if ox<=r.x-6 || ox>=r.x+r.w+6{xx=ox;vx = -vx}else{yy=oy;vy = -vy};bricks.remove(at:i);score+=10;if bricks.isEmpty{level+=1;newLevel();return}}
   ball=ArcadePoint(x:xx,y:yy);if yy>426{lives-=1;if lives<=0{ended=true}else{resetBall()};return}
  }
 }
}
struct ArcadeShot{var x:Double;var y:Double;var vx:Double;var vy:Double;var rect:ArcadeRect{ArcadeRect(x:x,y:y,w:4,h:10)}}
struct ArcadeEnemy{var x:Double;var y:Double;let kind:Int;let size:Double;var hp:Int;let speed:Double;var direction:Double;var turn:Double;var fire:Double;var rect:ArcadeRect{ArcadeRect(x:x,y:y,w:size,h:size)}}
struct ArcadePower{var x:Double;var y:Double;let kind:Int;var rect:ArcadeRect{ArcadeRect(x:x,y:y,w:30,h:30)}}
struct ArcadeStar{var x:Double;var y:Double;let speed:Double}
struct ArcadeBurst{let x:Double;let y:Double;let time:Double}
struct ThunderRound{
 let width:Double;let height:Double;let speed:Double
 var ship:ArcadePoint;var shots=[ArcadeShot]();var enemyShots=[ArcadeShot]();var enemies=[ArcadeEnemy]();var powers=[ArcadePower]();var stars=[ArcadeStar]();var bursts=[ArcadeBurst]()
 var hp=3;var wave=1;var count=0;var waveSize=10;var score=0;var clock=0.0;var carry=0.0;var lastFire = -0.2;var lastEnemy=0.0;var shield=0.0;var powered=0.0;var ended=false
 init(map:Int=1,speedIndex:Int=1){
  let sizes=[(400.0,600.0),(600.0,800.0),(800.0,1000.0)],size=sizes[max(0,min(2,map))]
  width=size.0;height=size.1;speed=[0.7,1,1.5,2][max(0,min(3,speedIndex))];ship=ArcadePoint(x:size.0/2-15,y:size.1-50)
  stars=(0..<Int(size.0*size.1*0.0003)).map{_ in ArcadeStar(x:Double.random(in:0...size.0),y:Double.random(in:0...size.1),speed:Double.random(in:0.5...1))}
 }
 mutating func shift(_ dx:Double,_ dy:Double){ship.x=arcadeClamp(ship.x+dx,0,width-30);ship.y=arcadeClamp(ship.y+dy,0,height-30)}
 mutating func tick(_ dt:Double){guard !ended else{return};carry+=dt;while carry>=1.0/60 && !ended{carry-=1.0/60;clock+=1.0/60;step()}}
 mutating func step(){
  let s=speed,now=clock,w=width,h=height
  if now-lastFire>(powered>now ? 0.1:0.2){lastFire=now;let offsets=powered>now ? [(13.0,0.0),(0,15),(26,15)]:[(13.0,0.0)];for (x,y) in offsets{shots.append(ArcadeShot(x:ship.x+x,y:ship.y+y,vx:0,vy:powered>now ? -10:-7))}}
  if now-lastEnemy>1.5/s{lastEnemy=now;var k=Int.random(in:0...2);if wave>=3 && Double.random(in:0..<1)>0.7{k=1};if wave>=5 && Double.random(in:0..<1)>0.8{k=2};let size=[20.0,30,50][k];enemies.append(ArcadeEnemy(x:Double.random(in:0...(w-size)),y:-size,kind:k,size:size,hp:[1,2,5][k],speed:Double.random(in:1...3),direction:Bool.random() ? 1:-1,turn:now+Double.random(in:1...2),fire:now+Double.random(in:2...4)));count+=1;if count>=waveSize{wave+=1;waveSize=min(200,Int(Double(waveSize)*1.2));count=0}}
  for i in stars.indices{stars[i].y=(stars[i].y+stars[i].speed*s).truncatingRemainder(dividingBy:h)}
  for i in enemies.indices.reversed(){
   enemies[i].y+=enemies[i].speed*s;if enemies[i].y>h{enemies.remove(at:i);continue}
   if now>=enemies[i].turn{enemies[i].direction *= -1;enemies[i].turn=now+Double.random(in:1...2)}
   enemies[i].x+=enemies[i].direction*(enemies[i].kind==2 ? 0.5:1)*s
   if enemies[i].x<0 || enemies[i].x>w-enemies[i].size{enemies[i].direction *= -1;enemies[i].x=arcadeClamp(enemies[i].x,0,w-enemies[i].size)}
   if enemies[i].kind>0 && now>=enemies[i].fire{let e=enemies[i];enemies[i].fire=now+Double.random(in:2...4);let angles:[Double]=e.kind==1 ? [-0.25,0.25]:[-0.25,0,0.25];for a in angles{enemyShots.append(ArcadeShot(x:e.x+e.size/2-2,y:e.y+e.size,vx:5*cos(Double.pi/2+a),vy:5*sin(Double.pi/2+a)))}}
  }
  for i in shots.indices{shots[i].x+=shots[i].vx*s;shots[i].y+=shots[i].vy*s};for i in enemyShots.indices{enemyShots[i].x+=enemyShots[i].vx*s;enemyShots[i].y+=enemyShots[i].vy*s}
  shots.removeAll{$0.y < -10 || $0.y > h || $0.x < -4 || $0.x > w};enemyShots.removeAll{$0.y < -10 || $0.y > h || $0.x < -4 || $0.x > w}
  for i in shots.indices.reversed(){let b=shots[i];if let j=enemies.firstIndex(where:{$0.rect.hits(b.rect)}){shots.remove(at:i);enemies[j].hp-=1;if enemies[j].hp<=0{let e=enemies.remove(at:j);bursts.append(ArcadeBurst(x:e.x+e.size/2,y:e.y+e.size/2,time:now));score += [1,5,10][e.kind];if e.kind>0 && Double.random(in:0..<1)>0.7{powers.append(ArcadePower(x:e.x+e.size/2-15,y:e.y+e.size/2-15,kind:Int.random(in:0...1)))}}}}
  let player=ArcadeRect(x:ship.x,y:ship.y,w:30,h:30)
  if now>=shield{if let j=enemyShots.firstIndex(where:{$0.rect.hits(player)}){enemyShots.remove(at:j);hp-=1;shield=now+2}else if let j=enemies.firstIndex(where:{$0.rect.hits(player)}){enemies.remove(at:j);hp-=1;shield=now+2};if hp<=0{ended=true;return}}
  for i in powers.indices.reversed(){powers[i].y+=2*s;if player.hits(powers[i].rect){let p=powers.remove(at:i);if p.kind==1{powered=now+10}else{hp=min(3,hp+1)}}else if powers[i].y>h{powers.remove(at:i)}}
  bursts.removeAll{now-$0.time>=0.18}
 }
}
enum SudokuDifficulty:String,CaseIterable,Identifiable{
 case easy,medium,hard
 var id:String{rawValue}
 var title:String{switch self{case .easy:return "简单";case .medium:return "普通";case .hard:return "困难"}}
 var points:Int{switch self{case .easy:return 100;case .medium:return 200;case .hard:return 300}}
 var seed:String{switch self{case .easy:return "530070000600195000098000060800060003400803001700020006060000280000419005000080079";case .medium:return "200080300060070084030500209000105408000000000402706000301007040720040060004010003";case .hard:return "800000000003600000070090200050007000000045700000100030001000068008500010090000400"}}
}
struct SudokuRound{
 let difficulty:SudokuDifficulty;let givens:[Int];var values:[Int];var selected=0;var ended=false
 static let units:[[Int]]={var groups=[[Int]]();for r in 0..<9{groups.append((0..<9).map{r*9+$0})};for c in 0..<9{groups.append((0..<9).map{$0*9+c})};for b in 0..<9{let r=b/3*3,c=b%3*3;groups.append((0..<9).map{i in (r+i/3)*9+c+i%3})};return groups}()
 static func legalPuzzle(_ p:String)->Bool{let a=p.compactMap{$0.wholeNumberValue};guard p.utf8.count==81,a.count==81,a.contains(0),a.contains(where:{$0>0}) else{return false};return units.allSatisfy{u in let used=u.map{a[$0]}.filter{$0 != 0};return used.count==Set(used).count}}
 static func local(_ d:SudokuDifficulty)->String{let source=d.seed.compactMap{$0.wholeNumberValue},digits=[0]+Array(1...9).shuffled();func axes()->[Int]{Array(0..<3).shuffled().flatMap{b in Array(0..<3).shuffled().map{b*3+$0}}};let rows=axes(),cols=axes(),flip=Bool.random();return rows.flatMap{r in cols.map{c in String(digits[source[flip ? c*9+r:r*9+c]])}}.joined()}
 init(difficulty:SudokuDifficulty = .easy,puzzle:String?=nil){self.difficulty=difficulty;let p=puzzle.flatMap{Self.legalPuzzle($0) ? $0:nil} ?? Self.local(difficulty);givens=p.compactMap{$0.wholeNumberValue};values=givens;selected=givens.firstIndex(of:0) ?? 0}
 var conflicts:Set<Int>{var out=Set<Int>();for u in Self.units{var seen=[Int:Int]();for i in u where values[i] != 0{if let before=seen[values[i]]{out.insert(before);out.insert(i)}else{seen[values[i]]=i}}};return out}
 var solved:Bool{Self.units.allSatisfy{Set($0.map{values[$0]})==Set(1...9)}}
 var score:Int{ended && solved ? difficulty.points:0}
 var filled:Int{values.filter{$0 != 0}.count}
 mutating func select(_ i:Int){if values.indices.contains(i){selected=i}}
 mutating func enter(_ v:Int){guard !ended,(0...9).contains(v),givens[selected]==0 else{return};values[selected]=v;if solved{ended=true}}
}
struct ArcadeSession{
 let kind:ArcadeKind;var phase:ArcadePhase = .ready
 var snake=SnakeRound();var merge=MergeRound();var blocks=BlockRound();var bricks=BrickRound();var thunder:ThunderRound;var sudoku:SudokuRound
 init(kind:ArcadeKind,map:Int=1,speed:Int=1,difficulty:SudokuDifficulty = .easy,puzzle:String?=nil){self.kind=kind;thunder=ThunderRound(map:map,speedIndex:speed);sudoku=SudokuRound(difficulty:difficulty,puzzle:puzzle)}
 var score:Int{switch kind{case .thunder:return thunder.score;case .snake:return snake.score;case .blocks:return blocks.score;case .bricks:return bricks.score;case .merge:return merge.score;case .sudoku:return sudoku.score}}
 var boardSize:CGSize{switch kind{case .thunder:return CGSize(width:CGFloat(thunder.width),height:CGFloat(thunder.height));case .snake:return CGSize(width:17,height:17);case .blocks:return CGSize(width:10,height:20);case .bricks:return CGSize(width:360,height:420);case .merge:return CGSize(width:4,height:4);case .sudoku:return CGSize(width:9,height:9)}}
 var ended:Bool{switch kind{case .thunder:return thunder.ended;case .snake:return snake.ended;case .blocks:return blocks.ended;case .bricks:return bricks.ended;case .merge:return merge.ended;case .sudoku:return sudoku.ended}}
 var note:String{switch kind{case .thunder:return "第 \(thunder.wave) 波 · 生命 \(thunder.hp)/3"+(thunder.powered>thunder.clock ? " · 超级射击":"");case .snake:return snake.won ? "填满棋盘，通关！":"吃球 \(snake.eaten) 个 · 当前球 \(SnakeRound.fruitPoints(snake.age)) 分";case .blocks:return "消除 \(blocks.lines) 行 · 等级 \(1+blocks.lines/10) · 下一个："+["I","O","T","S","Z","J","L"][blocks.next];case .bricks:return "第 \(bricks.level) 关 · 剩余 \(bricks.lives) 球";case .merge:return merge.won ? "已达成 2048，继续合并！":"最高数字 \(merge.board.max() ?? 0)";case .sudoku:return sudoku.ended ? "数独完成！":"已填 \(sudoku.filled)/81 · \(sudoku.conflicts.isEmpty ? "无冲突":"有重复数字")"}}
 mutating func tick(_ elapsed:Double){guard phase == .running else{return};let dt=arcadeClamp(elapsed,0,0.05);switch kind{case .thunder:thunder.tick(dt);case .snake:snake.tick(dt);case .blocks:blocks.tick(dt);case .bricks:bricks.tick(dt);case .merge,.sudoku:break};checkEnd()}
 mutating func input(_ d:ArcadeDirection){guard phase == .running else{return};switch kind{case .thunder:thunder.shift(Double(d.dx)*22,Double(d.dy)*22);case .snake:snake.input(d);case .blocks:blocks.input(d);case .bricks:if d.dx != 0{bricks.move(bricks.bat+37+Double(d.dx)*22)}else if d == .up{bricks.serve()};case .merge:merge.input(d);case .sudoku:break};checkEnd()}
 mutating func secondary(){guard phase == .running else{return};if kind == .blocks{blocks.drop()}else if kind == .bricks{bricks.serve()};checkEnd()}
 mutating func fill(_ v:Int){guard phase == .running,kind == .sudoku else{return};sudoku.enter(v);checkEnd()}
 mutating func checkEnd(){if ended{phase = .finished}}
}
