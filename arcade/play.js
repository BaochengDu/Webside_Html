const games={
  snake:{title:'贪吃蛇',code:'02 / SNAKE',hint:'滑动或用选定的电脑键转向。每颗球前 2 秒得 10 分，此后每满 0.2 秒少 1 分，4 秒起得 0 分。',controls:['left','up','down','right'],load:()=>import('./snake.js?v=3')},
  blocks:{title:'俄罗斯方块',code:'03 / BLOCKS',hint:'左右滑动挪方块，上滑旋转，下滑加速。方向键 ↑ 或 W 旋转，空格直落。',controls:['left','right','rotate','down','drop'],load:()=>import('./blocks.js?v=1')},
  bricks:{title:'打砖块',code:'04 / BRICKS',hint:'在游戏区横向拖动挡板，或用 ← → / A D 接球。',controls:['left','right','drop'],load:()=>import('./bricks.js?v=1')},
  merge:{title:'2048',code:'05 / MERGE',hint:'上下左右滑动，或用选定的电脑键，让相同数字合并。',controls:['left','up','down','right'],load:()=>import('./merge.js?v=2')},
};
if(document.documentElement.dataset.arcade==='play'){
  init(new URLSearchParams(location.search).get('game'));
}
async function init(id){
  const item=games[id], $=id=>document.getElementById('arc-'+id);
  document.title=item.title+' · Bowen 小游戏';
  $('title').textContent=item.title;$('code').textContent=item.code;$('hint').textContent=item.hint;
  const canvas=$('canvas'),ctx=canvas.getContext('2d'),stage=canvas.parentElement;
  const start=$('start'), pause=$('pause'), reset=$('reset'), status=$('status'), finish=$('finish'), rank=$('rank-shortcut');
  finish.hidden=id!=='merge';
  const score=$('score'),best=$('best'),overlay=$('overlay'),overlayText=$('overlay-text');
  let state='ready', game, raf=0,last=0, finger=null, high=0,roundScore=0;
  const bestKey='bowen-arcade.best.'+id+(id==='snake'?'.timed':'');
  const keyboard=$('keyboard'),keyPref='bowen-arcade.keys.'+id;
  try{keyboard.value=localStorage.getItem(keyPref)==='wasd'?'wasd':'arrowKeys';}catch{}
  keyboard.onchange=()=>{try{localStorage.setItem(keyPref,keyboard.value);}catch{}};
  try{high=Math.max(0,Number(localStorage.getItem(bestKey))||0);}catch{}
  best.textContent=high; start.disabled=true;
  const announce=message=>{status.textContent=message;};
  const buttons=[];
  const show=(mode,message,label)=>{
    state=mode;
    stage.classList.toggle('active',mode==='running');
    overlay.hidden=mode==='running';
    overlayText.textContent=message;
    start.textContent=label;
    pause.disabled=mode!=='running';
    reset.disabled=mode==='ready';
    finish.disabled=!['running','paused'].includes(mode)||roundScore<=0;rank.hidden=mode!=='ended';
    for(const button of buttons)button.disabled=mode!=='running';
    if(mode!=='running'){cancelAnimationFrame(raf);raf=0;finger=null;}
  };
  const end=message=>{
    if(state==='ended')return;
    show('ended',message,'再来一局');announce(message);
    document.dispatchEvent(new CustomEvent('bowen-game-end',{detail:{game:id,score:roundScore}}));
  };
  finish.onclick=()=>{if(['running','paused'].includes(state)&&roundScore>0)end('本局已结算。');};
  try{
    game=(await item.load()).default({
      score(n){roundScore=n;score.textContent=n;finish.disabled=!['running','paused'].includes(state)||n<=0;if(n>high){high=n;best.textContent=n;try{localStorage.setItem(bestKey,String(n));}catch{}}},
      end,
      note:announce,
    });
  }catch{
    overlayText.textContent='游戏没加载成功。';
    start.disabled=false;start.textContent='重新加载';start.onclick=()=>location.reload();return;
  }
  const paint=()=>game.draw(ctx);
  function frame(now){
    raf=0;
    if(state!=='running')return;
    game.tick(Math.min(.05,(now-last)/1000));last=now;paint();
    if(state==='running'&&id!=='merge')raf=requestAnimationFrame(frame);
  }
  function resume(){
    show('running','','开始游戏');last=performance.now();paint();
    if(id!=='merge')raf=requestAnimationFrame(frame);
    canvas.focus({preventScroll:true});
  }
  function begin(){
    if(raf)cancelAnimationFrame(raf);raf=0;announce('');start.disabled=false;
    document.dispatchEvent(new CustomEvent('bowen-game-start',{detail:{game:id}}));
    game.start();resume();
  }
  start.onclick=()=>state==='paused'?resume():begin();
  reset.onclick=begin;
  const doPause=()=>{
    if(state==='running'){show('paused','已暂停','继续游戏');announce('已暂停');}
  };
  pause.onclick=doPause;
  const input=action=>{if(state==='running'){game.input(action);paint();}};
  const labels={left:['←','向左'],right:['→','向右'],up:['↑','向上'],down:['↓',id==='blocks'?'下移':'向下'],rotate:['旋转','旋转方块'],drop:id==='bricks'?['发球','发球']:['直落','方块直落']};
  for(const action of item.controls){
    const b=document.createElement('button');b.className='btn';b.type='button';
    b.textContent=labels[action][0];b.setAttribute('aria-label',labels[action][1]);b.disabled=true;
    b.onclick=()=>input(action);$('controls').append(b);buttons.push(b);
  }
  document.addEventListener('keydown',e=>{
    if(e.altKey||e.ctrlKey||e.metaKey||state!=='running'||/^(SELECT|INPUT|TEXTAREA)$/.test(e.target.tagName||''))return;
    const layout=keyboard.value==='wasd'?{a:'left',d:'right',w:'up',s:'down'}:{ArrowLeft:'left',ArrowRight:'right',ArrowUp:'up',ArrowDown:'down'};
    const keys={...layout,' ':'drop'},key=e.key.length===1?e.key.toLowerCase():e.key;
    if(e.key==='Escape'){e.preventDefault();doPause();start.focus();return;}
    if(e.key===' ' && e.target instanceof HTMLButtonElement)return;
    if(keys[key] && (e.key!==' ' || id==='blocks'||id==='bricks')){
      e.preventDefault();if(!e.repeat||!['merge','snake'].includes(id))input(keys[key]);
    }
  });
  function setPaddle(e){
    const rect=canvas.getBoundingClientRect();
    game.pointer((e.clientX-rect.left)*360/rect.width,(e.clientY-rect.top)*420/rect.height);paint();
  }
  canvas.addEventListener('pointerdown',e=>{
    if(state!=='running'||finger||!e.isPrimary||e.button!==0)return;
    finger={id:e.pointerId,x:e.clientX,y:e.clientY};canvas.setPointerCapture(e.pointerId);
    if(game.pointer)setPaddle(e);
  });
  canvas.addEventListener('pointermove',e=>{
    if(state!=='running'||finger?.id!==e.pointerId)return;
    if(game.pointer){setPaddle(e);return;}
    if(id==='merge')return;
    const x=e.clientX-finger.x,y=e.clientY-finger.y;
    if(Math.max(Math.abs(x),Math.abs(y))>=22){
      input(Math.abs(x)>Math.abs(y)?(x>0?'right':'left'):(y>0?'down':'up'));
      if(finger){finger.x=e.clientX;finger.y=e.clientY;}
    }
  });
  canvas.addEventListener('pointerup',e=>{
    if(finger?.id!==e.pointerId)return;
    const x=e.clientX-finger.x,y=e.clientY-finger.y;
    finger=null;
    if(!game.pointer&&Math.max(Math.abs(x),Math.abs(y))>15)
      input(Math.abs(x)>Math.abs(y)?(x>0?'right':'left'):(y>0?'down':'up'));
  });
  for(const event of ['pointercancel','lostpointercapture'])
    canvas.addEventListener(event,e=>{if(finger?.id===e.pointerId)finger=null;});
  document.addEventListener('visibilitychange',()=>{if(document.hidden)doPause();});
  window.addEventListener('pagehide',doPause);
  ctx.fillStyle='#1b1533';ctx.fillRect(0,0,360,420);
  start.disabled=false;
}
