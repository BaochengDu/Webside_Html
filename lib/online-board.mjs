/** Pure board rules; never treat caller-supplied state as authoritative over a room. */
const GAME = (title, players, width, height, goal, ranked = false) => Object.freeze({
  title, players: Object.freeze(players), width, height, goal, ranked,
  rankedPlayers: Object.freeze(ranked ? [2] : []),
});
export const games = Object.freeze({
  gomoku: GAME('五子棋', [2, 3], 15, 15, 5, true),
  tictactoe: GAME('井字棋', [2], 3, 3, 3),
  connect4: GAME('四子棋', [2], 7, 6, 4, true),
  reversi: GAME('黑白棋', [2], 8, 8, null),
  memory: GAME('记忆翻牌', [2, 3], 4, 4, null),
});
const EMPTY = -1;
const AXES = [[1, 0], [0, 1], [1, 1], [1, -1]];
const own = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
function fail(code) { const e = new Error(code); e.code = code; throw e; }

export function newGame(game, players) {
  if (!own(games, game)) fail('game');
  const g = games[game];
  players ??= g.players[0];
  if (!g.players.includes(players)) fail('players');
  const {width, height} = g;
  const board = Array(width * height).fill(EMPTY);
  const state = {game, players, width, height, turn: 0, board, winner: null, status: 'playing', ply: 0, lastMove: null};
  if (game === 'reversi') {
    board[27] = board[36] = 1;
    board[28] = board[35] = 0;
    state.scores = [2,2];
  }
  if (game === 'memory') {
    const cards = board.map((_,i) => Math.floor(i/2));
    for(let i=cards.length-1;i>0;i--){
      const range=i+1, limit=2**32-((2**32)%range), draw=new Uint32Array(1);
      do {
        if(globalThis.crypto?.getRandomValues)globalThis.crypto.getRandomValues(draw);
        else draw[0]=Math.floor(Math.random()*2**32);
      } while(draw[0]>=limit);
      const j=draw[0]%range;
      [cards[i],cards[j]]=[cards[j],cards[i]];
    }
    Object.assign(state, {cards, scores: Array(players).fill(0), reveal: [], seen: []});
  }
  return state;
}
function inside(s, x, y) { return x >= 0 && x < s.width && y >= 0 && y < s.height; }
function cell(s, x, y) { return y * s.width + x; }
function validSeat(s, seat) { return Number.isSafeInteger(seat) && seat >= 0 && seat < s.players; }

/** For both line games and gravity games, board is row-major with row 0 at top. */
function landing(s, column) {
  if (!Number.isSafeInteger(column) || column < 0 || column >= s.width) return EMPTY;
  for (let y = s.height - 1; y >= 0; --y) if (s.board[cell(s, column, y)] === EMPTY) return cell(s, column, y);
  return EMPTY;
}
function lineFrom(s, index, seat, goal) {
  const x = index % s.width, y = Math.floor(index / s.width);
  for (const [dx, dy] of AXES) {
    const line = [index];
    for (const d of [-1, 1]) {
      for (let i = 1, xx = x + d * dx, yy = y + d * dy;
        inside(s, xx, yy) && s.board[cell(s, xx, yy)] === seat;
        ++i, xx = x + d * i * dx, yy = y + d * i * dy) {
        if (d === -1) line.unshift(cell(s, xx, yy));
        else line.push(cell(s, xx, yy));
      }
    }
    if (line.length >= goal) return line;
  }
  return null;
}

function flips(s, seat, i) {
  if(s.board[i]!==EMPTY)return [];
  const x=i%s.width, y=Math.floor(i/s.width), all=[];
  for(const [dx,dy] of AXES)for(const d of [-1,1]){
    const path=[];let xx=x+dx*d, yy=y+dy*d;
    while(inside(s,xx,yy)&&s.board[cell(s,xx,yy)]===1-seat){
      path.push(cell(s,xx,yy));xx+=dx*d;yy+=dy*d;
    }
    if(path.length&&inside(s,xx,yy)&&s.board[cell(s,xx,yy)]===seat)all.push(...path);
  }
  return all;
}
function bestScore(s){
  const high=Math.max(...s.scores);
  s.winners=s.scores.flatMap((score,i)=>score===high?[i]:[]);
  s.winner=s.winners.length===1?s.winners[0]:null;
  s.status=s.winners.length===1?'won':'draw';
}
function playReversi(s,seat,i){
  const captures=flips(s,seat,i);
  if(!captures.length)fail('move');
  const board=s.board.slice(), next={...s,board,ply:s.ply+1,lastMove:i,turn:1-seat,passed:null};
  board[i]=seat;for(const x of captures)board[x]=seat;
  next.scores=board.reduce((n,x)=>{if(x!==EMPTY)n[x]++;return n;},[0,0]);
  if(!legalMoves(next).length){
    next.turn=seat;
    if(!legalMoves(next).length)bestScore(next);
    else next.passed=1-seat;
  }
  return next;
}
function playMemory(s,seat,i){
  const reveal=s.reveal.length===1?s.reveal.slice():[];
  if(reveal.includes(i))fail('occupied');
  if(!Array.isArray(s.cards)||s.cards.length!==s.board.length)fail('game');
  reveal.push(i);
  const seen=s.seen.includes(i)?s.seen:[...s.seen,i];
  const next={...s,ply:s.ply+1,lastMove:i,reveal,seen};
  if(reveal.length===1)return next;
  const [left,right]=reveal;
  if(s.cards[left]!==s.cards[right]){
    next.turn=(seat+1)%s.players;
    return next;
  }
  next.board=s.board.slice();
  next.board[left]=next.board[right]=seat;
  next.scores=s.scores.slice();next.scores[seat]++;
  if(!next.board.includes(EMPTY))bestScore(next);
  return next;
}
/** Return only card faces already visible to every seat. Never return shuffled state to a client. */
export function playerView(s, seat) {
  if(!s||s.game!=='memory')return s;
  if(!validSeat(s,seat))fail('turn');
  const {cards,seen,...visible}=s;
  return {...visible,faces:s.board.map((owner,i)=>owner!==EMPTY||s.reveal.includes(i)?cards[i]:null)};
}
export function legalMoves(s) {
  if (!s || !own(games, s.game) || s.status !== 'playing') return [];
  if (s.game === 'reversi') return s.board.flatMap((v,i)=>v===EMPTY&&flips(s,s.turn,i).length?[i]:[]);
  if (s.game === 'memory') return s.board.flatMap((v,i)=>v===EMPTY&&!(s.reveal.length===1&&s.reveal[0]===i)?[i]:[]);
  if (s.game === 'connect4') return Array.from({length:s.width}, (_, i) => i).filter(i => landing(s, i) !== EMPTY);
  return s.board.flatMap((v, i) => v === EMPTY ? [i] : []);
}
export function playMove(s, seat, move) {
  if (!s || !own(games, s.game)) fail('game');
  if (s.status !== 'playing') fail('finished');
  if (!validSeat(s, seat) || seat !== s.turn) fail('turn');
  if (!Number.isSafeInteger(move) || move < 0 || move >= (s.game === 'connect4' ? s.width : s.board.length)) fail('move');
  const index = s.game === 'connect4' ? landing(s, move) : move;
  if (index === EMPTY || s.board[index] !== EMPTY) fail('occupied');
  if(s.game==='reversi')return playReversi(s,seat,index);
  if(s.game==='memory')return playMemory(s,seat,index);
  const board = s.board.slice();
  board[index] = seat;
  const next = {...s, board, ply: s.ply + 1, lastMove: index, turn: (seat + 1) % s.players};
  const line = lineFrom(next, index, seat, games[s.game].goal);
  if (line) { next.status = 'won'; next.winner = seat; next.winningLine = line; }
  else if (!board.includes(EMPTY)) next.status = 'draw';
  return next;
}

function wouldWin(s, seat, i) {
  const copy = s.board.slice(); copy[i] = seat;
  return !!lineFrom({...s, board:copy}, i, seat, games[s.game].goal);
}
function nearby(s, i, distance) {
  const x = i % s.width, y = Math.floor(i / s.width);
  for (let dy = -distance; dy <= distance; dy++)
    for (let dx = -distance; dx <= distance; dx++)
      if (inside(s, x + dx, y + dy) && s.board[cell(s,x + dx,y + dy)] !== EMPTY) return true;
  return false;
}
function shapeScore(s, i, seat) {
  const x = i % s.width, y = Math.floor(i / s.width);
  let sum = 0;
  for (const [dx,dy] of AXES) {
    let n = 1, open = 0;
    for (const sign of [-1,1]) {
      let j = 1;
      while (inside(s,x+j*sign*dx,y+j*sign*dy) && s.board[cell(s,x+j*sign*dx,y+j*sign*dy)] === seat) { ++n; ++j; }
      if (inside(s,x+j*sign*dx,y+j*sign*dy) && s.board[cell(s,x+j*sign*dx,y+j*sign*dy)] === EMPTY) ++open;
    }
    if (open || n >= games[s.game].goal) sum += (8 ** n) * (open === 2 ? 2 : 1);
  }
  return sum;
}
function tttScore(s, seat, depth = 0) {
  if (s.status === 'won') return s.winner === seat ? 10-depth : depth-10;
  if (s.status === 'draw') return 0;
  const values = legalMoves(s).map(move => tttScore(playMove(s, s.turn, move), seat, depth+1));
  return s.turn === seat ? Math.max(...values) : Math.min(...values);
}

/** Deterministic AI. It never supplies an online score and never reads account data. */
export function npcMove(s, seat) {
  if (!s || !own(games, s.game)) fail('game');
  if (s.status !== 'playing') return null;
  if (!validSeat(s, seat) || seat !== s.turn) fail('turn');
  let moves = legalMoves(s);
  if (!moves.length) return null;
  if(s.game==='reversi'){
    const corner=new Set([0,s.width-1,s.width*(s.height-1),s.width*s.height-1]);
    const dangerous=new Set([1,8,9,6,14,15,48,49,57,54,55,62]);
    return moves.map(m=>{
      const n=playReversi(s,seat,m);
      return {m,value:corner.has(m)?10000:n.status==='won'?(n.winner===seat?9000:-9000):
        (dangerous.has(m)?-40:0)+n.scores[seat]-3*legalMoves(n).length};
    }).sort((a,b)=>b.value-a.value || a.m-b.m)[0].m;
  }
  if(s.game==='memory'){
    const known=moves.filter(m=>s.seen.includes(m));
    if(s.reveal.length===1){
      const found=known.find(m=>s.cards[m]===s.cards[s.reveal[0]]);
      if(found!==undefined)return found;
    }else{
      const pair=known.find(m=>known.some(n=>n!==m&&s.cards[m]===s.cards[n]));
      if(pair!==undefined)return pair;
    }
    return moves.find(m=>!s.seen.includes(m))??moves[0];
  }
  if (s.game === 'tictactoe') {
    const ranked=moves.map(m => [m,tttScore(playMove(s,seat,m),seat)]);
    return ranked.sort((a,b) => b[1]-a[1] || Number(b[0]===4)-Number(a[0]===4) || a[0]-b[0])[0][0];
  }
  const where=m => s.game === 'connect4' ? landing(s,m) : m;
  const cx=(s.width-1)/2, cy=(s.height-1)/2;
  const center=i => Math.abs(i%s.width-cx)+Math.abs(Math.floor(i/s.width)-cy);
  if (s.game === 'gomoku') {
    if (!s.ply) return cell(s,Math.floor(cx),Math.floor(cy));
    moves=moves.filter(m=>nearby(s,m,2));
  }
  const opponents=Array.from({length:s.players},(_,i)=>i).filter(i=>i!==seat);
  for (const m of moves) if (wouldWin(s,seat,where(m))) return m;
  const evaluated=moves.map(m=>{
    const i=where(m);
    const block=opponents.reduce((n,p)=>n+Number(wouldWin(s,p,i)),0);
    const defense=Math.max(...opponents.map(p=>shapeScore(s,i,p)));
    let counter=0;
    if(s.game==='connect4') {
      const after=playMove(s,seat,m);
      if(after.status==='playing') counter=legalMoves(after).reduce((n,b)=>n+Number(wouldWin(after,after.turn,landing(after,b))),0);
    }
    return {m, block, counter, value:shapeScore(s,i,seat)+0.85*defense-center(i)/2};
  });
  evaluated.sort((a,b)=>a.counter-b.counter || b.block-a.block || b.value-a.value || a.m-b.m);
  return evaluated[0].m;
}
