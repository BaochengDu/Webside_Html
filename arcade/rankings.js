const byId=id=>document.getElementById(id);
const panel=byId('arc-ranking'), select=byId('rank-game'), rows=byId('rank-rows');
const boardStatus=byId('rank-status'), submit=byId('rank-submit'), result=byId('rank-result'), login=byId('rank-login');
const endpoint='/api/game-rank';
const mode=document.documentElement.dataset.arcade;
const current=mode==='thunder'?'thunder':mode==='play'?new URLSearchParams(location.search).get('game'):null;
let active=null, view=0;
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
document.addEventListener('bowen-game-start',e=>{
 const {game,eligible=true}=e.detail||{};
 if(game!==current)return;
 const round={game,eligible,score:0};
 active=round;submit.hidden=true;login.hidden=true;result.textContent='';
 if(eligible)round.ready=call('start',game).then(v=>{round.ticket=v.ticket;},err=>{round.error=err;});
});
document.addEventListener('bowen-game-end',e=>{
 const {game,score,eligible=true}=e.detail||{};
 if(!active||game!==active.game||active.ended)return;
 const round=active;round.ended=true;round.score=score;
 if(!Number.isInteger(score)||score<=0){result.textContent='本局没有可提交的得分。';return;}
 select.value=game;
 if(!round.eligible||!eligible){result.textContent='本局只计本机纪录。雷霆战机的中地图、正常速度可参加站内排名。';return;}
 result.textContent='本局 '+digits.format(score)+' 分。';
 round.ready.then(()=>{
  if(active!==round)return;
  if(round.ticket){submit.hidden=false;submit.disabled=false;}
  else {result.textContent=round.error?.message||'本局暂未取得提交资格。';login.hidden=round.error?.http!==401;}
 });
});
document.querySelectorAll('[data-open-ranking]').forEach(b=>b.addEventListener('click',()=>reveal()));
submit.addEventListener('click',async()=>{
 const round=active;
 if(!round?.ticket||!round.ended||submit.disabled)return;
 submit.disabled=true;
 try{
  const data=await call('submit',round.game,{score:round.score,ticket:round.ticket});
  if(active!==round)return;
  submit.hidden=true;result.textContent=data.status==='recorded'?'已记录，个人最高 '+digits.format(data.best)+' 分。':'已提交，保留已有最高 '+digits.format(data.best)+' 分。';
  select.value=round.game;await showBoard();
 }catch(e){
  if(active!==round)return;
  result.textContent=e.message;login.hidden=e.http!==401;
  submit.disabled=false;if(e.http===401||e.http===422)submit.hidden=true;
 }
});
byId('rank-refresh').addEventListener('click',showBoard);
select.addEventListener('change',showBoard);
panel.addEventListener('toggle',()=>{if(panel.open)void showBoard();});
if(panel.open)void showBoard();
