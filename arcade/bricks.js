const W = 360, H = 420, R = 6, BAT_W = 74, BAT_Y = 378;
const shades = ['#ff9bbb','#ffc09f','#ffe083','#abe6ce','#bdacf8'];
const bound = (v,lo,hi) => Math.max(lo,Math.min(hi,v));

export default function bricks(api) {
  let bat, ball, rows, lives, points, round, wait, live, aim;
  const resetBall = () => {
    ball = {x:bat+BAT_W/2,y:BAT_Y-R-1,vx:0,vy:0};
    wait = 1.05;
  };
  function level() {
    rows = Array.from({length:35},(_,i)=>({
      x:14+i%7*48,y:52+Math.floor(i/7)*22,w:44,h:16,color:shades[Math.floor(i/7)]
    }));
    resetBall();
    status();
  }
  function status(){api.note(`第 ${round} 关 · 剩余 ${lives} 球`);}
  function serve(){
    if(!wait) return;
    wait=0;
    ball.vx=145*aim;
    ball.vy=-(205+Math.min(round-1,9)*20);
    aim=-aim;
  }
  function start(){
    bat=(W-BAT_W)/2; lives=3; points=0; round=1; aim=1; live=true;
    api.score(0);
    level();
  }
  function pointer(x){
    if(live && Number.isFinite(x)) bat=bound(x-BAT_W/2,4,W-BAT_W-4);
  }
  function input(act){
    if(!live) return;
    if(act==='left'||act==='right') pointer(bat+BAT_W/2+(act==='left'?-22:22));
    if(act==='up'||act==='drop') serve();
  }
  function tick(dt){
    if(!live) return;
    if(wait){
      ball.x=bat+BAT_W/2;
      if(dt>=wait) serve(); else wait-=dt;
      return;
    }
    const n=Math.max(1,Math.ceil(dt*160));
    const d=dt/n;
    for(let i=0;i<n;i++){
      const ox=ball.x,oy=ball.y;
      ball.x+=ball.vx*d; ball.y+=ball.vy*d;
      if(ball.x<R||ball.x>W-R){
        ball.x=bound(ball.x,R,W-R);
        ball.vx*=-1;
      }
      if(ball.y<R){ball.y=R;ball.vy=Math.abs(ball.vy);}
      if(ball.vy>0&&oy+R<=BAT_Y&&ball.y+R>=BAT_Y&&ball.x>=bat-R&&ball.x<=bat+BAT_W+R){
        ball.y=BAT_Y-R;
        const pos=bound((ball.x-bat-BAT_W/2)/(BAT_W/2),-1,1);
        const speed=Math.min(440,Math.hypot(ball.vx,ball.vy)*1.025);
        ball.vx=Math.sin(pos*1.02)*speed;
        ball.vy=-Math.cos(pos*1.02)*speed;
      }
      const hit=rows.findIndex(b=>{
        const x=ball.x-bound(ball.x,b.x,b.x+b.w), y=ball.y-bound(ball.y,b.y,b.y+b.h);
        return x*x+y*y<=R*R;
      });
      if(hit!==-1){
        const b=rows[hit];
        if(oy<=b.y-R||oy>=b.y+b.h+R){
          ball.y=oy;ball.vy*=-1;
        } else if(ox<=b.x-R||ox>=b.x+b.w+R){
          ball.x=ox;ball.vx*=-1;
        } else {
          ball.y=oy;ball.vy*=-1;
        }
        rows.splice(hit,1);
        points+=10;api.score(points);
        if(!rows.length){round++;level();return;}
      }
      if(ball.y>H+R){
        lives--;status();
        if(!lives){live=false;api.end('球用完啦，再来一局？');}
        else resetBall();
        return;
      }
    }
  }
  function draw(ctx){
    ctx.fillStyle='#1c1838';ctx.fillRect(0,0,W,H);
    ctx.fillStyle='#393157';
    for(let x=14;x<W;x+=16) for(let y=13;y<H;y+=16) ctx.fillRect(x,y,1.5,1.5);
    if(!ball) return;
    for(const b of rows){
      ctx.fillStyle='#110d24';ctx.fillRect(b.x,b.y+3,b.w,b.h);
      ctx.fillStyle=b.color;ctx.fillRect(b.x,b.y,b.w,b.h);
      ctx.fillStyle='#ffffff4d';ctx.fillRect(b.x+3,b.y+2,b.w-6,3);
    }
    ctx.fillStyle='#120f26';ctx.fillRect(bat,BAT_Y+4,BAT_W,12);
    ctx.fillStyle='#cfb8ff';ctx.fillRect(bat,BAT_Y,BAT_W,12);
    ctx.fillStyle='#fff1aa';ctx.beginPath();ctx.arc(ball.x,ball.y,R,0,Math.PI*2);ctx.fill();
  }
  return {start,input,tick,draw,pointer};
}
