/* Arcade only: send lifecycle events to the scoped Android port; never fetch web APIs from the WebView. */
(() => {
 'use strict';
 const q=new URLSearchParams(location.search);
 const current=document.documentElement.dataset.arcade==='thunder'?'thunder':
   ['play','sudoku'].includes(document.documentElement.dataset.arcade)?q.get('game'):null;
 const $=id=>document.getElementById('native-rank-'+id);
 const panel=$('panel'), select=$('game'), status=$('status'), result=$('result'), table=$('rows');
 let port=null,active=null,turn=0,board=0,lastResume=0, sudokuId=0;
 const requests=new Map(), waiters=new Set();
 async function waitForPort(){
  if(port)return;
  await new Promise(resolve=>{
   const check=()=>{clearTimeout(timer);waiters.delete(check);resolve();};
   const timer=setTimeout(check,1300);
   waiters.add(check);
  });
  if(!port)throw new Error('站内排行暂未连接。');
 }
 if(current==='sudoku') window.bowenSudokuRequest=async input=>{
  await waitForPort();
  const id=++sudokuId;
  const request=input.action==='start'
   ? {op:'sudokuRequest',id,action:'start',difficulty:input.difficulty}
   : {op:'sudokuRequest',id,action:'submit',ticket:input.ticket,board:input.board};
  return new Promise((resolve,reject)=>{
   const timeout=setTimeout(()=>{requests.delete(id);reject(new Error('站内排行请求超时。'));},5500);
   requests.set(id,{resolve,reject,timeout});
   try{emit(request);}catch(e){requests.delete(id);clearTimeout(timeout);reject(e);}
  });
 };
 if(current)select.value=current;else panel.open=true;
 const emit=d=>{if(port)port.postMessage(JSON.stringify(d));};
 const games=new Set(['thunder','snake','blocks','bricks','merge','sudoku']);
 const cacheKey=game=>'tongchat-public-rank-v1:'+game;
 function fromDisk(game){
  if(!games.has(game))return null;
  try{const rows=JSON.parse(localStorage.getItem(cacheKey(game)));return Array.isArray(rows)?rows:null;}catch{return null;}
 }
 function paint(rows){
  table.replaceChildren();
  for(const item of rows.slice(0,20)){
   if(!item||typeof item.nickname!=='string')continue;
   const tr=document.createElement('tr');
   for(const value of [item.rank,item.nickname,item.score]){
    const td=document.createElement('td');td.textContent=value??'';tr.append(td);
   }
   table.append(tr);
  }
  status.textContent=rows.length?'':'还没有上榜成绩。';
 }
 function reload(){
  const game=select.value,old=fromDisk(game);
  if(old)paint(old);else table.replaceChildren();
  if(!port){if(!old)status.textContent='打开工具箱后可查看站内榜。';return;}
  if(!old)status.textContent='正在加载榜单…';
  emit({op:'board',id:++board,game});
 }
 function resume(){
  if(document.hidden||!port)return;
  const now=Date.now();if(now-lastResume<10000)return;
  lastResume=now;emit({op:'resume'});
 }
 addEventListener('message',event=>{
  if(event.data!=='bowen-arcade-rank-v1'||!event.ports?.[0])return;
  if(event.origin&&event.origin!=='null'&&event.origin!==location.origin)return;
  if(event.source&&event.source!==window)return;
  port?.close();port=event.ports[0];
  port.onmessage=e=>{
   let d;try{d=JSON.parse(e.data);}catch{return;}
   if(d.type==='sudokuResponse'){
    const promise=requests.get(d.id);if(!promise)return;
    requests.delete(d.id);clearTimeout(promise.timeout);
    if(d.error){const e=new Error(d.error);if(d.http)e.http=d.http;promise.reject(e);}
    else promise.resolve(d.data);
   }else if(d.type==='notice'){
    if((d.id===0&&(!active||active.ended))||d.id===active?.id)result.textContent=d.text||'';
    if(d.changed&&panel.open)reload();
   }else if(d.type==='board'&&d.id===board){
    const game=select.value;
    if(Array.isArray(d.rows)&&games.has(game)){
     const rows=d.rows.slice(0,20);
     try{localStorage.setItem(cacheKey(game),JSON.stringify(rows));}catch{}
     paint(rows);
    }else if(!fromDisk(game))status.textContent=d.error||'暂时无法加载榜单。';
   }
  };
  port.start();for(const resolve of [...waiters])resolve();resume();if(panel.open)reload();
 });
 document.addEventListener('visibilitychange',resume);
 document.addEventListener('bowen-sudoku-ranked',()=>{if(panel.open&&select.value==='sudoku')reload();});
 addEventListener('focus',resume);
 document.addEventListener('bowen-game-start',e=>{
  const {game,eligible=true}=e.detail||{};
  if(game!==current)return;
  active={id:++turn,eligible,ready:!!port,ended:false};
  result.textContent='';
  if(active.ready)emit({op:'start',id:active.id,game,eligible});
 });
 document.addEventListener('bowen-game-end',e=>{
  const {game,score,eligible=true}=e.detail||{};
  if(game!==current||!active||active.ended)return;
  active.ended=true;
  if(!Number.isSafeInteger(score)||score<=0||!eligible||!active.eligible||!active.ready){
   result.textContent='本局只计本机纪录。';return;
  }
  result.textContent='正在核对站内纪录…';
  emit({op:'end',id:active.id,game,score,eligible});
 });
 if(panel.open)reload();
 panel.addEventListener('toggle',()=>{if(panel.open)reload();});
 $('refresh').onclick=reload;select.onchange=reload;
})();
