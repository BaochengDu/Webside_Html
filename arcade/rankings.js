import {previews} from '/web-preview-cache.mjs?v=1';
const byId=id=>document.getElementById(id);
const panel=byId('arc-ranking'), select=byId('rank-game'), rows=byId('rank-rows');
const boardStatus=byId('rank-status'), result=byId('rank-result'), login=byId('rank-login');
const myRank=byId('rank-self');
const endpoint='/api/game-rank';
const mode=document.documentElement.dataset.arcade;
const current=mode==='thunder'?'thunder':mode==='sudoku'?'sudoku':mode==='play'?new URLSearchParams(location.search).get('game'):null;
let active=null, view=0, queue=Promise.resolve();
const digits=new Intl.NumberFormat('zh-CN');
if(current) select.value=current;
async function call(action,game,more={}){
 const r=await fetch(endpoint,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({action,game,...more}),cache:'no-store',keepalive:action==='submit',signal:AbortSignal.timeout(11000)});
 const data=await r.json();
 if(!r.ok){const e=new Error(data.error||'排行榜暂不可用。');e.http=r.status;throw e;}
 return data;
}
function renderBoard(data){
 rows.replaceChildren();
 for(const item of data){
  const tr=document.createElement('tr');
  const rank=document.createElement('td'),name=document.createElement('td'),score=document.createElement('td');
  rank.textContent=item.rank;name.textContent=item.nickname;score.textContent=digits.format(item.score);
  tr.append(rank,name,score);rows.append(tr);
 }
}
async function showBoard(){
 const game=select.value, thisView=++view,started=Date.now(),key='rank-top10:'+game,cached=previews.get(key);
 renderBoard(cached||[]);
 myRank.textContent='';
 boardStatus.textContent=cached?'显示上次榜单，正在刷新…':'正在加载榜单…';
 try{
  const r=await fetch(endpoint+'?game='+encodeURIComponent(game),{cache:'no-store',signal:AbortSignal.timeout(10000)});
  const data=await r.json();
  if(!r.ok||!Array.isArray(data.rows)){const e=new Error();e.status=r.status;throw e;}
  const top=data.rows.slice(0,10).map(({rank,nickname,score})=>({rank,nickname,score}));
  previews.put(key,top,started);
  if(view!==thisView)return;
  renderBoard(top);
  myRank.textContent=data.self?'我的排名：第 '+digits.format(data.self.rank)+' 名 · '+digits.format(data.self.score)+' 分':'我的排名：暂无。登录并取得上榜成绩后显示。';
  boardStatus.textContent=rows.children.length?'':'还没有上榜成绩，来拿第一个名次。';
 }catch(error){
  if([401,403,404].includes(error.status))previews.drop(key);
  if(view!==thisView)return;
  if([401,403,404].includes(error.status))renderBoard([]);
  boardStatus.textContent=previews.get(key)?'暂未更新，显示上次榜单。':'暂时加载不了排行榜，可以点刷新再试。';
 }
}
function tell(round,message,needsLogin=false){
 if(active!==round)return;
 result.textContent=message;login.hidden=!needsLogin;
}
document.addEventListener('bowen-game-start',e=>{
 const {game,eligible=true}=e.detail||{};
 if(game!==current)return;
 const round={game,eligible};
 active=round;login.hidden=true;result.textContent='';
 if(eligible)round.ready=call('start',game).then(v=>{round.ticket=v.ticket;},err=>{round.error=err;});
});
document.addEventListener('bowen-game-end',e=>{
 const {game,score,eligible=true}=e.detail||{};
 if(!active||game!==active.game||active.ended)return;
 const round=active;round.ended=true;
 if(!Number.isInteger(score)||score<=0){tell(round,'本局没有可计入榜单的得分。');return;}
 if(!round.eligible||!eligible){tell(round,'本局只计本机纪录。雷霆战机的中地图、正常速度可参加站内排名。');return;}
 tell(round,'正在核对站内纪录…');
 queue=queue.then(async()=>{
  await round.ready;
  if(!round.ticket){tell(round,round.error?.http===401?'本局只记在这台设备。登录后开一局才能上榜。':round.error?.message||'本局暂未取得排名资格。',round.error?.http===401);return;}
  try{
   let data;
   const submit=()=>call('submit',game,{score,ticket:round.ticket});
   try{data=await submit();}
   catch(err){if(err.http!==409)throw err;await new Promise(resolve=>setTimeout(resolve,2200));data=await submit();}
   tell(round,data.status==='recorded'?'新纪录！已自动更新：'+digits.format(data.best)+' 分。':'站内最高仍是 '+digits.format(data.best)+' 分。');
   if(select.value===game)void showBoard();
  }catch(err){
   tell(round,'本局 '+digits.format(score)+' 分，站内没有确认更新。'+err.message,err.http===401);
  }
 }).catch(()=>tell(round,'暂时未能更新站内纪录。'));
});
document.addEventListener('bowen-sudoku-ranked',()=>{if(panel.open&&select.value==='sudoku')void showBoard();});
byId('rank-refresh').addEventListener('click',showBoard);
select.addEventListener('change',showBoard);
panel.addEventListener('toggle',()=>{if(panel.open)void showBoard();});
if(panel.open)void showBoard();
