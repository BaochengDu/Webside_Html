const WIDTH = 10, HEIGHT = 20, CELL = 18;
const LEFT = 35, TOP = 34;
const TYPES = [
  {color:'#75dcf3', cells:[[0,1],[1,1],[2,1],[3,1]], size:4},
  {color:'#ffe174', cells:[[0,0],[1,0],[0,1],[1,1]], size:2},
  {color:'#bba7ff', cells:[[1,0],[0,1],[1,1],[2,1]], size:3},
  {color:'#8de2a2', cells:[[1,0],[2,0],[0,1],[1,1]], size:3},
  {color:'#ff8398', cells:[[0,0],[1,0],[1,1],[2,1]], size:3},
  {color:'#8ca7ff', cells:[[0,0],[0,1],[1,1],[2,1]], size:3},
  {color:'#ffb877', cells:[[2,0],[0,1],[1,1],[2,1]], size:3}
];
const blank = () => Array(WIDTH).fill(-1);

export default function blocks(api) {
  let board, piece, bag, next, lines, score, elapsed, dead;
  function choose() {
    if (!bag.length) {
      bag = TYPES.map((_, i) => i);
      for (let i = bag.length-1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i+1));
        [bag[i],bag[j]] = [bag[j],bag[i]];
      }
    }
    return bag.pop();
  }
  function fits(cells, x, y) {
    return cells.every(([a,b]) => {
      const col=x+a, row=y+b;
      return col >= 0 && col < WIDTH && row < HEIGHT && (row < 0 || board[row][col] === -1);
    });
  }
  function finish() {
    dead = true;
    api.end('方块堆满了！再来一局？');
  }
  function spawn() {
    piece = {id:next, cells:TYPES[next].cells, x:3, y:0};
    next = choose();
    if (!fits(piece.cells,piece.x,piece.y)) finish();
  }
  function start() {
    board = Array.from({length:HEIGHT},blank);
    bag = [];
    lines = score = elapsed = 0;
    dead = false;
    api.score(0);
    next = choose();
    spawn();
  }
  function move(dx, dy) {
    const {cells,x,y} = piece;
    if (!fits(cells,x+dx,y+dy)) return false;
    piece.x += dx; piece.y += dy;
    return true;
  }
  function add(n) {
    score += n;
    api.score(score);
  }
  function lock() {
    for (const [a,b] of piece.cells) {
      if (piece.y+b < 0) { finish(); return; }
    }
    for (const [a,b] of piece.cells) board[piece.y+b][piece.x+a] = piece.id;
    board = board.filter(row => row.includes(-1));
    const removed = HEIGHT-board.length;
    while (board.length < HEIGHT) board.unshift(blank());
    if (removed) {
      add([0,100,300,500,800][removed] * (1+Math.floor(lines/10)));
      lines += removed;
    }
    elapsed = 0;
    spawn();
  }
  function rotate() {
    const {id,cells,x,y} = piece;
    if (id === 1) return;
    const s = TYPES[id].size;
    const rotated = cells.map(([a,b]) => [s-1-b,a]);
    for (const [dx,dy] of [[0,0],[-1,0],[1,0],[-2,0],[2,0],[0,-1],[0,-2]]) {
      if (fits(rotated,x+dx,y+dy)) {
        piece.cells = rotated; piece.x += dx; piece.y += dy;
        return;
      }
    }
  }
  function input(action) {
    if (dead || !piece) return;
    if (action === 'left') move(-1,0);
    else if (action === 'right') move(1,0);
    else if (action === 'up' || action === 'rotate') rotate();
    else if (action === 'down') {
      if (move(0,1)) add(1);
      else lock();
      elapsed = 0;
    } else if (action === 'drop') {
      let distance = 0;
      while (move(0,1)) distance++;
      if (distance) add(distance*2);
      lock();
    }
  }
  function tick(dt) {
    if (dead || !piece) return;
    elapsed += dt;
    const step = Math.max(.1, .75 * .83 ** Math.floor(lines/10));
    if (elapsed < step) return;
    elapsed -= step;
    if (!move(0,1)) lock();
  }
  function draw(c) {
    c.fillStyle = '#201932'; c.fillRect(0,0,360,420);
    c.textAlign = 'left';
    c.fillStyle = '#dfd3fe'; c.font = 'bold 12px sans-serif';
    c.fillText('B L O C K S  /  0 3', LEFT, 22);
    function tile(x,y,id,ghost=false,size=CELL) {
      c.fillStyle = TYPES[id].color;
      if (ghost) {
        c.globalAlpha = .25;
        c.fillRect(x+1,y+1,size-2,size-2);
        c.globalAlpha = 1;
      } else {
        c.fillRect(x+1,y+1,size-2,size-2);
        c.fillStyle = 'rgba(255,255,255,.28)'; c.fillRect(x+2,y+2,size-4,2);
      }
    }
    for (let y=0;y<HEIGHT;y++) for (let x=0;x<WIDTH;x++) {
      c.fillStyle = (x+y)%2 ? '#312647' : '#2c2242';
      c.fillRect(LEFT+x*CELL,TOP+y*CELL,CELL,CELL);
      const id = board?.[y][x] ?? -1;
      if (id >= 0) tile(LEFT+x*CELL,TOP+y*CELL,id);
    }
    if (piece && !dead) {
      let ghostY = piece.y;
      while (fits(piece.cells,piece.x,ghostY+1)) ghostY++;
      for (const [a,b] of piece.cells) {
        if (ghostY+b >= 0) tile(LEFT+(piece.x+a)*CELL,TOP+(ghostY+b)*CELL,piece.id,true);
        if (piece.y+b >= 0) tile(LEFT+(piece.x+a)*CELL,TOP+(piece.y+b)*CELL,piece.id);
      }
    }
    c.fillStyle = '#34264e'; c.fillRect(231,36,100,108); c.fillRect(231,158,100,120);
    c.fillStyle = '#dfd3fe'; c.font = 'bold 13px sans-serif';
    c.fillText('下一块',245,58); c.fillText('已消除行数',245,182); c.fillText('等级',245,238);
    c.fillStyle = '#fff0af'; c.font = 'bold 21px sans-serif';
    c.fillText(String(lines || 0),245,210);
    c.fillText(String(1+Math.floor((lines || 0)/10)),245,266);
    if (next !== undefined) {
      const cells=TYPES[next].cells;
      const width=(Math.max(...cells.map(([a])=>a))+1)*17;
      for (const [x,y] of cells) tile(281-width/2+x*17,82+y*17,next,false,17);
    }
    c.fillStyle = '#dfd3fe'; c.font = '12px sans-serif';
    c.fillText('上滑旋转',239,318); c.fillText('左右滑移动',239,340); c.fillText('下滑加速',239,362);
  }
  return {start, input, tick, draw};
}
