import Foundation
@main struct ArcadeCoreTests{
 static func require(_ condition:Bool,_ name:String){precondition(condition,name);print("PASS",name)}
 static func main(){
  require(ArcadeKind.allCases.map(\.rawValue)==["thunder","snake","blocks","bricks","merge","sudoku"],"catalog order")
  require(SnakeRound.fruitPoints(0)==10 && SnakeRound.fruitPoints(2)==10 && SnakeRound.fruitPoints(2.5)==9 && SnakeRound.fruitPoints(7)==0,"snake timing")
  var snake=SnakeRound();snake.input(.left);require(snake.queue.isEmpty,"snake no reverse");snake.food=ArcadeCell(x:9,y:8);snake.tick(0.18);require(snake.score==10 && snake.body.count==4,"snake growth/score")
  let row=[2,2,2,2]+Array(repeating:0,count:12),merged=MergeRound.moved(row,.left)
  require(Array(merged.0.prefix(4))==[4,4,0,0] && merged.1==8,"2048 one merge per tile")
  let right=MergeRound.moved(row,.right);require(Array(right.0.prefix(4))==[0,0,4,4],"2048 reverse direction")
  var blocks=BlockRound();blocks.board=Array(repeating:-1,count:200);for x in 0..<10 where x != 4{blocks.board[190+x]=0};blocks.kind=0;blocks.x=4;blocks.y=16;blocks.cells=[ArcadeCell(x:0,y:0),ArcadeCell(x:0,y:1),ArcadeCell(x:0,y:2),ArcadeCell(x:0,y:3)];blocks.lock();require(blocks.lines==1 && blocks.score==100 && blocks.board.count==200,"blocks clear line score")
  var bricks=BrickRound();require(bricks.bricks.count==35 && bricks.lives==3,"bricks initial rules");bricks.serve();bricks.ball=ArcadePoint(x:30,y:164);bricks.vx=0;bricks.vy = -200;bricks.tick(0.02);require(bricks.score==10 && bricks.bricks.count==34,"bricks hit and score")
  let solved="534678912672195348198342567859761423426853791713924856961537284287419635345286179"
  for difficulty in SudokuDifficulty.allCases{for _ in 0..<15{require(SudokuRound.legalPuzzle(SudokuRound.local(difficulty)),"sudoku legal local "+difficulty.rawValue)}}
  var sudoku=SudokuRound(difficulty:.easy,puzzle:SudokuDifficulty.easy.seed);for i in sudoku.givens.indices where sudoku.givens[i]==0{sudoku.select(i);sudoku.enter(Array(solved)[i].wholeNumberValue!)};require(sudoku.ended && sudoku.score==100,"sudoku solution score")
  var thunder=ThunderRound(map:1,speedIndex:1);thunder.tick(0.05);require(!thunder.shots.isEmpty && thunder.hp==3,"thunder automatic shots");thunder.shift(-999,-999);require(thunder.ship.x==0 && thunder.ship.y==0,"thunder boundaries")
  var session=ArcadeSession(kind:.snake);let at=session.snake.body;session.tick(1);require(session.snake.body==at,"ready/paused state does not advance");session.phase = .running;for _ in 0..<5{session.tick(0.05)};require(session.snake.body != at,"running advances")
 }
}
