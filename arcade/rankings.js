const byId=id=>document.getElementById(id);
const panel=byId('arc-ranking'), select=byId('rank-game'), rows=byId('rank-rows');
const boardStatus=byId('rank-status'), result=byId('rank-result'), login=byId('rank-login');
const endpoint='/api/game-rank';
const mode=document.documentElement.dataset.arcade;
const current=mode==='thunder'?'thunder':mode==='play'?new URLSearchParams(location.search).get('game'):null;
let active=null, view=0, queue=Promise.resolve();
const roundBests=new Map();
const digits=new Intl.NumberFormat('zh-CN');
if(current) select.value=current;
async function call(action,game,more={}){
 const r=await fetch(endpoint,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({action,game,...more}),cache:'no-store',signal:AbortSignal.timeout(11000)});
 const data=await r.json();
 if(!r.ok){const e=new Error(data.error||'排行榜暂不可用。');e.http=r.status;throw e;}
 return data;
}
async function showBoard(){
 const game=select.value, thisView=++view;
 rows.replaceChildren();boardStatus.textContent='正在加载榜单…';
 try{
  const r=await fetch(endpoint+'?game='+encodeURIComponent(game),{cache:'no-store',signal:AbortSignal.timeout(10000)});
  const data=await r.json();
  if(!r.ok||!Array.isArray(data.rows))throw Error();
  if(view!==thisView)return;
  for(const item of data.rows){
   const tr=document.createElement('tr');
   for(const value of [item.rank,item.nickname,digits.format(item.score)]){
    const td=document.createElement('td');td.textContent=value;tr.append(td);
   }
   rows.append(tr);
  }
  boardStatus.textContent=rows.children.length?'':'还没有上榜成绩，来拿第一个名次。';
 }catch{if(view===thisView)boardStatus.textContent='暂时加载不了排行榜，可以点刷新再试。';}
}
function reveal(){
 panel.open=true;panel.scrollIntoView({block:'start',behavior:'instant'});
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
 if(eligible)round.ready=call('start',game).then(v=>{round.ticket=v.ticket;round.best=v.best;round.player=v.player;},err=>{round.error=err;});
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
  const key=game+':'+round.player;
  const previous=Math.max(round.best||0,roundBests.get(key)||0);
  if(score<=previous){tell(round,'本局 '+digits.format(score)+' 分，站内最高 '+digits.format(previous)+' 分。');return;}
  try{
   const data=await call('submit',game,{score,ticket:round.ticket});
   if(Number.isSafeInteger(data.best))roundBests.set(key,Math.max(previous,data.best));
   tell(round,data.status==='recorded'?'新纪录！已自动更新：'+digits.format(data.best)+' 分。':'站内最高仍是 '+digits.format(data.best)+' 分。');
   if(select.value===game)void showBoard();
  }catch(err){
   tell(round,'本局 '+digits.format(score)+' 分，站内没有确认更新。'+err.message,err.http===401);
  }
 }).catch(()=>tell(round,'暂时未能更新站内纪录。'));
});
document.querySelectorAll('[data-open-ranking]').forEach(b=>b.addEventListener('click',()=>reveal()));
byId('rank-refresh').addEventListener('click',showBoard);
select.addEventListener('change',showBoard);
panel.addEventListener('toggle',()=>{if(panel.open)void showBoard();});
if(panel.open)void showBoard();
