const W=360,H=420,GAP=8,CELL=74,LEFT=20,TOP=52;
const colors=['#efebf7','#ffeeac','#ffd0a3','#ffb8b6','#f2a6be','#e5aaf7','#c2adff','#a8c4ff','#99e0d1','#a4eaad','#e2f49b','#fce483'];

export default function merge(api){
  let board, points, live, won;
  function spawn(){
    const empty=[];
    board.forEach((v,i)=>{if(!v)empty.push(i);});
    if(empty.length) board[empty[Math.floor(Math.random()*empty.length)]]=Math.random()<0.9?2:4;
  }
  function start(){
    board=Array(16).fill(0);points=0;live=true;won=false;
    spawn();spawn();
    api.score(0);api.note('合并相同数字，挑战 2048');
  }
  function input(action){
    if(!live||!['up','down','left','right'].includes(action)) return;
    const next=board.slice();
    for(let line=0;line<4;line++){
      const ids=Array.from({length:4},(_,i)=>{
        if(action==='left') return line*4+i;
        if(action==='right') return line*4+3-i;
        if(action==='up') return i*4+line;
        return (3-i)*4+line;
      });
      const incoming=ids.map(i=>board[i]).filter(Boolean);
      const out=[];
      for(let i=0;i<incoming.length;i++){
        if(incoming[i]===incoming[i+1]){
          const merged=incoming[i]*2;
          points+=merged;out.push(merged);i++;
          if(merged>=2048&&!won){
            won=true;api.note('达成 2048！还可以继续合并');
          }
        } else out.push(incoming[i]);
      }
      ids.forEach((id,i)=>{next[id]=out[i]||0;});
    }
    if(next.every((v,i)=>v===board[i]))return;
    board=next;spawn();api.score(points);
    const possible=board.some((v,i)=>!v||(i%4<3&&board[i+1]===v)||(i<12&&board[i+4]===v));
    if(!possible){live=false;api.end('棋盘满了，再挑战一次？');}
  }
  function tick(){}
  function draw(ctx){
    ctx.fillStyle='#2d2348';ctx.fillRect(0,0,W,H);
    ctx.fillStyle='#44365f';ctx.fillRect(12,44,336,336);
    const cells=board||Array(16).fill(0);
    for(let i=0;i<16;i++){
      const v=cells[i], x=LEFT+i%4*(CELL+GAP),y=TOP+Math.floor(i/4)*(CELL+GAP);
      ctx.fillStyle=v?colors[Math.min(11,Math.log2(v))]:'#554672';
      ctx.fillRect(x,y,CELL,CELL);
      if(v){
        ctx.fillStyle='#291e44';ctx.font=`800 ${String(v).length>3?21:30}px system-ui,sans-serif`;
        ctx.textAlign='center';ctx.textBaseline='middle';
        ctx.fillText(String(v),x+CELL/2,y+CELL/2);
      }
    }
  }
  return {start,input,tick,draw};
}
