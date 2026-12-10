const W=360,H=420,GAP=8,CELL=74,LEFT=20,TOP=52;
const colors=['#efebf7','#ffeeac','#ffd0a3','#ffb8b6','#f2a6be','#e5aaf7','#c2adff','#a8c4ff','#99e0d1','#a4eaad','#e2f49b','#fce483'];
const SLIDE=115,POP=95;
const xAt=i=>LEFT+(i%4)*(CELL+GAP),yAt=i=>TOP+Math.floor(i/4)*(CELL+GAP);
const ease=p=>1-(1-p)**3;
export default function merge(api){
  let board,points,live,won,motion=null,raf=0;
  let endMessage='';
  const media=typeof matchMedia==='function'?matchMedia('(prefers-reduced-motion: reduce)'):null;
  const canAnimate=()=>!media?.matches&&typeof requestAnimationFrame==='function';
  function spawn(){
    const empty=[];
    board.forEach((v,i)=>{if(!v)empty.push(i);});
    if(!empty.length)return -1;
    const i=empty[Math.floor(Math.random()*empty.length)];
    board[i]=Math.random()<0.9?2:4;
    return i;
  }
  function start(){
    if(raf)cancelAnimationFrame(raf);
    raf=0;motion=null;endMessage='';
    board=Array(16).fill(0);points=0;live=true;won=false;
    spawn();spawn();
    api.score(0);api.note('合并相同数字，挑战 2048');
  }
  function input(action){
    if(!live||!['up','down','left','right'].includes(action))return;
    const next=Array(16).fill(0),paths=[],mergedAt=new Set();
    for(let line=0;line<4;line++){
      const ids=Array.from({length:4},(_,i)=>{
        if(action==='left')return line*4+i;
        if(action==='right')return line*4+3-i;
        if(action==='up')return i*4+line;
        return (3-i)*4+line;
      });
      const incoming=ids.filter(i=>board[i]);
      let out=0;
      for(let i=0;i<incoming.length;i++){
        const from=incoming[i],to=ids[out++],value=board[from];
        paths.push({from,to,value});
        if(value===board[incoming[i+1]]){
          paths.push({from:incoming[++i],to,value});
          const merged=value*2;
          points+=merged;next[to]=merged;mergedAt.add(to);
          if(merged>=2048&&!won){
            won=true;api.note('达成 2048！还可以继续合并');
          }
        }else next[to]=value;
      }
    }
    if(next.every((v,i)=>v===board[i]))return;
    board=next;
    const spawned=spawn();
    motion=canAnimate()?{time:performance.now(),paths,mergedAt,spawned}:null;
    api.score(points);
    const possible=board.some((v,i)=>!v||(i%4<3&&board[i+1]===v)||(i<12&&board[i+4]===v));
    if(!possible){
      live=false;
      endMessage='棋盘满了，再挑战一次？';
      if(!motion){const msg=endMessage;endMessage='';api.end(msg);}
    }
  }
  function tick(){}
  function tile(ctx,value,x,y,scale=1){
    const size=CELL*scale,offset=(CELL-size)/2;
    ctx.fillStyle=colors[Math.min(11,Math.log2(value))];
    ctx.fillRect(x+offset,y+offset,size,size);
    ctx.fillStyle='#291e44';ctx.font='800 '+((String(value).length>3?21:30)*scale)+'px system-ui,sans-serif';
    ctx.textAlign='center';ctx.textBaseline='middle';
    ctx.fillText(String(value),x+CELL/2,y+CELL/2);
  }
  function draw(ctx,now=performance.now()){
    ctx.fillStyle='#2d2348';ctx.fillRect(0,0,W,H);
    ctx.fillStyle='#44365f';ctx.fillRect(12,44,336,336);
    ctx.fillStyle='#554672';
    for(let i=0;i<16;i++)ctx.fillRect(xAt(i),yAt(i),CELL,CELL);
    const elapsed=motion?Math.max(0,now-motion.time):Infinity;
    if(motion&&(!canAnimate()||elapsed>=SLIDE+POP))motion=null;
    if(motion&&elapsed<SLIDE){
      const p=ease(elapsed/SLIDE);
      for(const {from,to,value} of motion.paths)tile(ctx,value,xAt(from)+(xAt(to)-xAt(from))*p,yAt(from)+(yAt(to)-yAt(from))*p);
    }else{
      const p=motion?(elapsed-SLIDE)/POP:1;
      board?.forEach((v,i)=>{
        if(!v)return;
        const scale=motion?.spawned===i ? .58+.42*ease(p) : motion?.mergedAt.has(i) ? 1+.12*Math.sin(Math.PI*p) : 1;
        tile(ctx,v,xAt(i),yAt(i),scale);
      });
    }
    if(motion&&!raf)raf=requestAnimationFrame(ts=>{raf=0;draw(ctx,ts);});
    if(!motion&&endMessage){const msg=endMessage;endMessage='';api.end(msg);}
  }
  return {start,input,tick,draw};
}
