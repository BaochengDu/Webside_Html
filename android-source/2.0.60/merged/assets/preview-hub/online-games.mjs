import {games,newGame,playMove,playerView,npcMove,legalMoves} from './online-board.mjs';
import {inviteText} from './game-invite.mjs';
const $=id=>document.getElementById(id),dom={games:$('games'),notice:$('notice'),arena:$('arena'),seats:$('seats'),turn:$('turn'),table:$('table'),lounge:$('lounge')};
const all={...games,landlord:{title:'斗地主',players:[3]}},titles={gomoku:'五子棋',tictactoe:'井字棋',connect4:'四子棋',reversi:'黑白棋',memory:'记忆翻牌',landlord:'斗地主'};
const params=new URLSearchParams(location.search),style=params.get('theme');
const embedded=params.get('app')==='1'||style==='light'||style==='dark';
if(embedded) $('login-help').textContent='真人对局需要登录。在潼Chat 内登录后，再返回棋室。';
document.documentElement.dataset.theme=style==='dark'?'dark':'light';
let picked='gomoku', mode=null,game=null,room=null,loop=null,busy=false,epoch=0,npcTimer=null,memoryTimer=null,memoryCovered=-1,dropSnapshot=null,selected=new Set();
let nativeRoomHistory=false;
let rankView=0,hintIndex=0,connectionLost=false,lastEffectKey='',lastSpringKey='',activeSwipe=false;
let rematch=null,rematchTimer=null,rematchBusy=false,rematchExpired=false,rematchMessage='';
const message=(copy='')=>{dom.notice.textContent=copy;dom.notice.hidden=!copy;};
function node(tag,txt){
 const n=document.createElement(tag);if(txt!==undefined)n.textContent=txt;return n;
}
function button(txt,fn,cls){const b=node('button',txt);b.type='button';if(cls)b.className=cls;b.onclick=fn;return b;}
const seatButtons=[...dom.seats.querySelectorAll('[data-seats]')];
let seatCount=all[picked].players[0];
const choice=()=>seatCount;
function setSeats(count){
 const available=all[picked].players;
 seatCount=available.includes(count)?count:available[0];
 $('seats-label').hidden=available.length<2;
 for(const b of seatButtons){
  const value=Number(b.dataset.seats);
  b.hidden=!available.includes(value);
  b.setAttribute('aria-pressed',String(value===seatCount));
 }
}
for(const b of seatButtons)b.onclick=()=>setSeats(Number(b.dataset.seats));
const gameCards={
 gomoku:['GOMOKU','凑成五子连线，可约两人或三人对局。','M4 5h16M4 12h16M4 19h16M5 4v16M12 4v16M19 4v16M5 5h.01M12 12h.01M19 19h.01'],
 tictactoe:['TIC TAC TOE','九格里抢先连成一条线。','M9 3v18M15 3v18M3 9h18M3 15h18M4.5 4.5l3 3m0-3-3 3M17 18a1 1 0 1 0 2 0 1 1 0 0 0-2 0Z'],
 connect4:['CONNECT FOUR','把棋子落进棋架，先连四颗就赢。','M4 4h16v16H4zM8 8h.01M12 8h.01M16 8h.01M8 12h.01M12 12h.01M16 12h.01M8 16h.01M12 16h.01M16 16h.01'],
 reversi:['REVERSI','夹住对方棋子，把棋盘翻成你的颜色。','M13 9a5 5 0 1 0-10 0 5 5 0 0 0 10 0Zm8 6a5 5 0 1 0-10 0 5 5 0 0 0 10 0ZM5 9h6'],
 memory:['MEMORY','翻出相同图案，看看谁记得更牢。','M3 5h7v14H3zM14 5h7v14h-7zM6.5 9v6m-2-3h4m9-3v6m-2-3h4'],
 landlord:['LANDLORD','三人真人联网，一位地主对两位农民。','m6 5 7-2 5 14-7 2zM4 9l-1 12 8 1m7-16 3 11-4 1M10 8l4 6']
};
function gameIcon(d){
 const ns='http://www.w3.org/2000/svg',svg=document.createElementNS(ns,'svg'),path=document.createElementNS(ns,'path');
 svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');path.setAttribute('d',d);svg.append(path);return svg;
}
function resetRank(){
 rankView++;$('rank').hidden=true;$('rank-button').setAttribute('aria-expanded','false');$('rank-button').disabled=false;
}
function gameMenu(focus=true){
 resetRank();
 document.documentElement.dataset.view='lobby';
 $('game-options').hidden=true;dom.games.hidden=false;$('lounge-title').hidden=false;
 if(focus)(dom.games.querySelector('[data-game="'+picked+'"]')||$('lounge-title')).focus();
}
function choose(id){
 picked=id;document.documentElement.dataset.view='mode';dom.games.hidden=true;$('lounge-title').hidden=true;$('game-options').hidden=false;
 $('game-title').textContent=titles[id];$('game-title').focus();
 $('game-selected-icon').replaceChildren(gameIcon(gameCards[id][2]));
 $('game-options').dataset.game=id;$('game-summary').textContent=gameCards[id][1];
 setSeats(all[id].players[0]);
 $('npc').hidden=id==='landlord';$('game-note').textContent=id==='landlord'?'仅限三人真人对局':'真人对局需要潼Chat 账号';
 resetRank();message();
}
Object.keys(all).forEach((id,index)=>{
 const [tag,description,icon]=gameCards[id],b=button('',()=>choose(id),'game-tile');
 b.dataset.game=id;b.setAttribute('aria-label',titles[id]);b.setAttribute('aria-describedby','game-desc-'+id);
 const badge=node('span');badge.className='game-icon';badge.append(gameIcon(icon));
 const copy=node('span'),label=node('span',String(index+1).padStart(2,'0')+' / '+tag),title=node('strong',titles[id]),desc=node('span',description);
 copy.className='game-copy';label.className='game-kicker';desc.className='game-desc';desc.id='game-desc-'+id;
 const arrow=node('span','↗');arrow.className='game-arrow';arrow.setAttribute('aria-hidden','true');
 copy.append(label,title,desc);b.append(badge,copy,arrow);dom.games.append(b);
});
$('change-game').onclick=()=>{message();gameMenu();};
async function api(payload,path='/api/online-games'){
 const request=async()=>{
  const r=await fetch(path,{method:'POST',headers:{'Content-Type':'application/json'},credentials:'same-origin',cache:'no-store',body:JSON.stringify(payload),signal:AbortSignal.timeout(10000)});
  let d;try{d=await r.json();}catch{throw Error('暂时连不上棋室。人机练习仍可使用。');}
  if(!r.ok){const e=Error(d.error||'暂时无法连接。');e.status=r.status;e.code=d.code;throw e;}return d;
 };
 try{const value=await request();if(path==='/api/online-games')$('login-help').hidden=true;return value;}
 catch(e){
  // Only a first, explicit authentication rejection is safe to retry: the server
  // rejects it before a room operation. Never retry a network error or a move.
  if(!embedded||path!=='/api/online-games'||e.status!==401||e.code!=='login'||
     !['join','create','match','rank','resume'].includes(payload.action))throw e;
  await new Promise(ok=>setTimeout(ok,700));
  const value=await request();$('login-help').hidden=true;return value;
 }
}
function fail(e){
 if(e.status===401){
  $('login-help').hidden=false;
  if(embedded){message('暂时没接上 App 的登录状态。已登录的话，返回后重新打开棋室再试。');return;}
 }
 message(e.message);
}
function resetRematch(){
 clearTimeout(rematchTimer);rematchTimer=null;rematch=null;rematchBusy=false;rematchExpired=false;rematchMessage='';
}
function open(modeName){
 resetRematch();hintIndex=0;connectionLost=false;lastEffectKey='';lastSpringKey='';
 mode=modeName;document.documentElement.dataset.view='table';memoryCovered=-1;dropSnapshot=null;selected.clear();dom.lounge.hidden=true;dom.table.hidden=false;$('friend-picker').hidden=true;
 $('result').textContent='';message();dom.arena.replaceChildren();
}
function releaseNativeRoomHistory(){
 if(!nativeRoomHistory)return;
 nativeRoomHistory=false;
 if(history.state?.tongchatRoomGuard)history.back();
}
function guardNativeRoomHistory(){
 if(params.get('app')!=='1'||nativeRoomHistory)return;
 nativeRoomHistory=true;
 if(!history.state?.tongchatRoomGuard)history.pushState({tongchatRoomGuard:true},'');
}
window.addEventListener('popstate',()=>{
 if(!nativeRoomHistory||mode!=='online'||room?.status!=='playing')return;
 // Android WebView hardware back can navigate history before closing the game.
 // Keep the same document in the current round and ask for explicit forfeiture.
 if(!history.state?.tongchatRoomGuard)history.pushState({tongchatRoomGuard:true},'');
 void requestLeave();
});
function leave(){
 releaseNativeRoomHistory();
 resetRematch();
 document.documentElement.classList.remove('land-active');$('land-rules').hidden=true;$('land-rules').open=false;
 epoch++;clearTimeout(loop);clearTimeout(npcTimer);clearTimeout(memoryTimer);loop=null;busy=false;
 const old=room;mode=null;room=null;game=null;selected.clear();dom.table.hidden=true;dom.lounge.hidden=false;message();gameMenu();
 if(old?.status==='lobby')void api({action:'cancel',room:old.id}).catch(()=>{});
}
async function requestLeave(){
 if(mode!=='online'||room?.status!=='playing'){if(onlineSettled())await leaveRematch(false);else leave();return;}
 if(busy)return;
 const dialog=$('leave-confirm');if(!dialog.open)dialog.showModal();
}
$('back').onclick=requestLeave;
$('stay-game').onclick=()=>$('leave-confirm').close();
$('forfeit-game').onclick=async()=>{
 if(busy||!room)return;busy=true;const token=epoch;
 $('forfeit-game').disabled=true;
 try{await api({action:'resign',room:room.id});if(token===epoch){$('leave-confirm').close();leave();}}
 catch(e){if(token===epoch){$('leave-confirm').close();fail(e);}}
 finally{$('forfeit-game').disabled=false;if(token===epoch){busy=false;schedule();}}
};
window.addEventListener('beforeunload',e=>{if(mode==='online'&&room?.status==='playing'&&!(room.forfeits||[]).includes(room.seat)){e.preventDefault();e.returnValue='';}});
async function resumeOnline(){
 if(busy||mode||validLinked)return;busy=true;const token=++epoch;
 try{const resumed=await api({action:'resume'});if(token!==epoch||mode)return;open('online');room=resumed;game=resumed.state;rememberEffect(game);draw();schedule();}
 catch(e){if(e.status!==404&&e.status!==401&&token===epoch)message('暂时无法检查未完成对局，可稍后重试。');}
 finally{if(token===epoch)busy=false;}
}
$('npc').onclick=()=>{if(picked==='landlord')return;open('npc');game=newGame(picked,choice());draw();};
async function enter(action,code,fromInvite=false){
 if(busy)return;busy=true;message();const now=++epoch;
 try{
   const r=await api(action==='join'?{action,code}:{action,game:picked,seats:choice()});if(now!==epoch)return;
   open('online');room=r;game=r.state;rememberEffect(game);draw();schedule();
 }catch(e){
   if(now!==epoch)return;
   if(fromInvite&&e.status===404&&e.code==='missing'){
     if(params.get('app')==='1'){
       location.assign('/android-feature-trials/index.html?expiredInvite='+encodeURIComponent(code));
       return;
     }
     message('邀请已过期。请让好友发一张新的邀请。');
     return;
   }
   if(fromInvite&&e.status!==401){
     message(e.message);
     $('lounge').querySelector('.join').hidden=false;
     return;
   }
   fail(e);
 }
 finally{if(now===epoch)busy=false;}
}
$('friends').onclick=()=>enter('create');$('match').onclick=()=>enter('match');
$('join').onclick=()=>{const code=$('code').value.trim().toUpperCase();if(!/^[A-Z0-9]{12}$/.test(code)){message('请填写 12 位邀请码。');return;}enter('join',code);};
$('rank-button').onclick=async()=>{
 if(!$('rank').hidden){resetRank();return;}
 const id=picked,view=++rankView,format=new Intl.NumberFormat('zh-CN');
 const panel=$('rank'),status=$('rank-status'),mine=$('rank-self'),table=$('rank-table'),rows=$('rank-rows'),toggle=$('rank-button');
 panel.hidden=false;toggle.setAttribute('aria-expanded','true');
 $('rank-title').textContent=titles[id]+'排行榜 · 前 10';
 mine.textContent='';status.textContent='正在加载排行榜…';rows.replaceChildren();table.hidden=true;
 try{
  const res=await fetch('/api/online-games?game='+encodeURIComponent(id),{credentials:'same-origin',cache:'no-store',signal:AbortSignal.timeout(10000)});
  const data=await res.json();
  if(!res.ok||!Array.isArray(data.rows))throw Error();
  if(view!==rankView||picked!==id)return;
  for(const item of data.rows.slice(0,10)){
   const tr=node('tr');tr.append(node('td',format.format(item.rank)),node('td',item.nickname),node('td',format.format(item.score)));rows.append(tr);
  }
  table.hidden=!rows.children.length;
  status.textContent=table.hidden?'还没有上榜成绩。':'';
  mine.textContent=data.self?'我的排名：第 '+format.format(data.self.rank)+' 名 · '+format.format(data.self.score)+' 分':'我的排名：暂无。登录并取得上榜成绩后显示。';
 }catch{
  if(view===rankView)status.textContent='暂时加载不了排行榜，关掉后重新打开试试。';
 }
};
const linked=params.get('join');
const validLinked=/^[A-Z0-9]{12}$/.test(linked||'')?linked:null;
if(validLinked){
 $('code').value=validLinked;
 const tray=$('lounge').querySelector('.join');
 tray.hidden=true;
 message('正在加入好友房…');
 void enter('join',validLinked,true);
}

function schedule(){
 clearTimeout(loop);if(!room||!['lobby','playing'].includes(room.status)||mode!=='online')return;
 const token=epoch,id=room.id;
 loop=setTimeout(async()=>{
  try{
   if(document.hidden||busy||activeSwipe){schedule();return;}
   const update=await api({action:'get',room:id});if(token!==epoch||room?.id!==id)return;
   const changed=update.revision!==room.revision;const recovered=connectionLost;connectionLost=false;room=update;game=update.state;if(changed||recovered){if(changed){selected.clear();hintIndex=0;}draw();if(recovered)message('已恢复连接');}
  }catch(e){if(token!==epoch)return;if(e.status===401){fail(e);return;}if(e.status===404){message(e.message);return;}connectionLost=true;message('连接暂不稳定，正在重连…');}
  if(token===epoch)schedule();
 },room.status==='lobby'?2200:1800);
}
function onlineTurn(){return game?.status==='playing'&&game.turn===room?.seat&&!(room?.forfeits||[]).includes(room.seat);}
async function move(value){
 if(!game||game.status!=='playing'||busy||memoryPairPending(game))return;
 if(mode==='npc'){
   if(game.turn!==0)return;
   try{game=playMove(game,0,value);}catch{message(game?.game==='memory'?'这张牌暂时不能翻。':'这个位置现在不能下。');return;}
   draw();npc();return;
 }
 if(!onlineTurn())return;
 busy=true;const token=epoch;
 try{
  const r=await api({action:'move',room:room.id,revision:room.revision,move:value});
  if(token!==epoch)return;room=r;game=r.state;selected.clear();hintIndex=0;draw();message();
 }catch(e){if(token===epoch)message(e.message);}
 finally{if(token===epoch){busy=false;schedule();}}
}
function npc(){
 clearTimeout(npcTimer);if(mode!=='npc'||game?.status!=='playing'||game.turn===0)return;
 const token=epoch;npcTimer=setTimeout(()=>{
  if(token!==epoch||mode!=='npc'||game.turn===0||game.status!=='playing')return;
  const seat=game.turn,m=npcMove(game,seat);
  if(m!==null){game=playMove(game,seat,m);draw();npc();}
 },game.game==='memory'?(memoryPairPending(game)?1500:600):380);
}
const landRanks=['3','4','5','6','7','8','9','10','J','Q','K','A','2'];
const landSuits=['♠','♥','♣','♦'],landSuitNames=['黑桃','红桃','梅花','方块'];
function landCard(c,buttonCard=false){
 const joker=c>=52,rank=joker?(c===52?'小王':'大王'):landRanks[Math.floor(c/4)];
 const b=node(buttonCard?'button':'span');
 b.className='land-card'+(c===53||!joker&&[1,3].includes(c%4)?' land-red':'')+(joker?' land-joker':'');
 b.setAttribute('aria-label',joker?rank:landSuitNames[c%4]+rank);
 if(buttonCard)b.type='button';
 const r=node('span',rank);r.className='land-rank';r.setAttribute('aria-hidden','true');b.append(r);
 if(!joker){
  const suit=node('span',landSuits[c%4]);suit.className='land-suit';suit.setAttribute('aria-hidden','true');b.append(suit);
 }
 return b;
}
const landKind={straight:'顺子','pair-run':'连对',airplane:'飞机','airplane-singles':'飞机带单','airplane-pairs':'飞机带对','triple-single':'三带一','triple-pair':'三带二','four-singles':'四带二','four-pairs':'四带两对',bomb:'炸弹',rocket:'王炸'};
function landRankLabel(n){return landRanks[n-3]||(n===16?'小王':n===17?'大王':'');}
function landPlayLabel(type,rank){
 const name=landRankLabel(rank);
 if(type==='pair')return '出了一对 '+name;
 if(type==='single')return '出了一张 '+name;
 if(type==='triple')return '出了三个 '+name;
 return '出了'+(landKind[type]||'牌');
}
const onlineSettled=()=>mode==='online'&&[2,3].includes(room?.seats)&&['won','draw'].includes(room.status);
const roomIdPattern=/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i;
function readRematch(raw){
 if(!raw||!['ready','present'].every(k=>Array.isArray(raw[k])&&raw[k].length===room.seats&&raw[k].every(x=>typeof x==='boolean'))||
    typeof raw.solo!=='boolean'||!(raw.target===null||typeof raw.target==='string'&&roomIdPattern.test(raw.target)))throw Error('续局状态还没准备好，请再试一次。');
 return {ready:raw.ready,present:raw.present,target:raw.target,solo:raw.solo};
}
async function followRematch(target,roundEpoch){
 const next=await api({action:'get',room:target});
 if(roundEpoch!==epoch||!onlineSettled())return false;
 if(next.id!==target||next.game!==room.game||next.seats!==room.seats)throw Error('新一局正在准备，请稍候。');
 epoch++;open('online');room=next;game=next.state;picked=next.game;draw();schedule();
 return true;
}
function scheduleRematch(){
 if(rematchTimer!==null||!onlineSettled()||rematchExpired)return;
 const at=epoch,old=room.id;
 rematchTimer=setTimeout(async()=>{
  rematchTimer=null;
  if(at!==epoch||!onlineSettled())return;
  if(document.hidden||rematchBusy){scheduleRematch();return;}
  try{
   const next=readRematch(await api({action:'rematch_status',room:old}));
   if(at!==epoch||rematchBusy||!onlineSettled())return;
   const changed=JSON.stringify(next)!==JSON.stringify(rematch);
   rematch=next;if(changed)draw();
   if(next.target&&!rematchBusy){
    rematchBusy=true;
    try{await followRematch(next.target,at);}
    finally{if(at===epoch)rematchBusy=false;}
   }
  }catch(e){
   if(at!==epoch)return;
   if(e.status===401){fail(e);return;}
   if(e.status===404){rematchExpired=true;draw();return;}
   // Keep the last confirmed display on a transient polling failure.
  }finally{if(at===epoch)scheduleRematch();}
 },1550);
}
async function readyForRematch(){
 if(rematchBusy||!onlineSettled()||rematch?.ready?.[room.seat]||rematch?.solo)return;
 const at=epoch,old=room.id;rematchBusy=true;rematchMessage='';draw();
 try{
  const next=readRematch(await api({action:'rematch_ready',room:old}));
  if(at!==epoch)return;
  rematch=next;
  if(next.target)await followRematch(next.target,at);
 }catch(e){
  if(at===epoch)rematchMessage=e.status===401?'登录状态没接上，请返回再试。':(e.message||'暂时没有准备成功，请重试。');
 }finally{if(at===epoch){rematchBusy=false;draw();}}
}
async function leaveRematch(queue){
 if(rematchBusy||!onlineSettled())return;
 const at=epoch,old=room.id,chosen=room.game,capacity=room.seats;rematchBusy=true;rematchMessage='';draw();
 try{
  const next=await api({action:'rematch_leave',room:old});
  if(at!==epoch)return;
  // If the table was filled in the same instant as the leave click, do not
  // pretend the next room was cancelled. Open the already committed round.
  if(next?.target){
   await followRematch(next.target,at);
   message('新一局刚刚配齐，已开始。');
   return;
  }
 }catch(e){
  if(at!==epoch)return;
  if(e.status!==404){
   rematchBusy=false;rematchMessage='暂时没能通知牌桌你已退出，请再试一次。';draw();return;
  }
 }
 if(at===epoch){leave();if(queue){choose(chosen);setSeats(capacity);await enter('match');}}
}
function renderRematchActions(parent,self){
 const wrap=node('div');wrap.className='land-rematch';
 const solo=rematch?.solo===true||rematchExpired;
 const meReady=rematch?.ready?.[self]===true;
 const vacant=rematch?.present?.some(x=>!x)===true;
 const readyCount=rematch?.ready?.filter(Boolean).length??0;
 const waiting=node('p',solo?(rematchExpired?'续局等待已结束，要重新匹配吗？':(room.seats===2?'和你对局的玩家已退出，要重新匹配吗？':'和你一起玩的两位玩家都已退出，要重新匹配吗？')):
   meReady?(vacant?(room.access==='public'?(readyCount>=2?'已准备，等待匹配玩家补位。':'已准备，等另一位玩家准备后再补位。'):'已准备。好友房不会自动补入陌生人。'):'已准备，等其他玩家准备。'):'');
 waiting.className='land-rematch-note';waiting.setAttribute('role','status');if(waiting.textContent)wrap.append(waiting);
 const actions=node('div');actions.className='land-rematch-actions';
 const repeat=button(solo?'重新匹配':meReady?'已准备':'再来一局',solo?()=>leaveRematch(true):readyForRematch,'primary');
 const back=button('返回游戏菜单',()=>leaveRematch(false));
 repeat.disabled=rematchBusy||(!solo&&meReady);back.disabled=rematchBusy;actions.append(repeat,back);wrap.append(actions);
 if(rematchMessage){const error=node('p',rematchMessage);error.className='land-rematch-note';error.setAttribute('role','status');wrap.append(error);}
 parent.append(wrap);
}
function landSeat(st,i,self){
 const local=i===self, role=st.landlord===null?'':i===st.landlord?'地主':'农民';
 const presence=presenceLabel(i);
 const name=local?'你':seatLabel(i,self);
 const seat=node('div');seat.className='land-seat';seat.dataset.seat=local?'self':i===(self+1)%3?'left':'right';
 if(!local&&onlineSettled()&&rematch?.present?.[i]===false){
  seat.classList.add('land-seat-empty');seat.setAttribute('aria-label','空位');return seat;
 }
 const active=st.status==='playing'&&st.turn===i;seat.classList.toggle('is-turn',active);
 const avatar=node('span',Array.from(name)[0]||'·');avatar.className='land-avatar';avatar.setAttribute('aria-hidden','true');
 const copy=node('div');copy.className='land-seat-copy';
 const n=node('strong',local&&role?'你 · '+role:name);n.className='land-name';copy.append(n);
 if(!local){
  const meta=node('div');meta.className='land-seat-meta';
  if(role){const tag=node('span',role);tag.className='land-tag'+(role==='地主'?' land-role':'');meta.append(tag);}
  const count=node('span',st.handCounts[i]+' 张');count.className='land-count';meta.append(count);copy.append(meta);
 }
 seat.append(avatar,copy);
 const pass=st.lastPlay&&st.passCount===1&&(st.lastPlay.seat+1)%3===i;
 const bid=st.phase==='bidding'?st.bids[i]:null;
 const ready=onlineSettled()&&rematch?.ready?.[i];
 const action=presence|| (ready?'已准备':pass?'过':active?(local?'轮到你':st.phase==='bidding'?'叫分中':'出牌中'):bid===0?'不叫':bid?bid+' 分':'');
 if(action){const flag=node('span',action);flag.className='land-seat-flag'+(pass?' is-pass':'')+(ready?' is-ready':'');seat.append(flag);}
 return seat;
}
function landSelectionLabel(){
 const len=selected.size;
 if(!len)return '点击或滑动选牌，再滑动取消';
 const cards=[...selected],rank=c=>c>=52?c:Math.floor(c/4);
 const pair=len===2&&rank(cards[0])===rank(cards[1]);
 return '已选 '+len+' 张'+(pair?' · 对 '+landRanks[rank(cards[0])]:'');
}
function landOutcome(st,self){
 const forfeited=(room?.forfeits||[]).includes(self),draw=st.status==='draw'&&!forfeited,win=!forfeited&&!draw&&
   (st.forcedWinnerSeat!=null&&st.winningSide==null?self===st.forcedWinnerSeat:st.winningSide==='landlord'?self===st.landlord:st.winningSide==='farmers'&&self!==st.landlord);
 const side=st.winningSide==='landlord'?'地主':st.winningSide==='farmers'?'农民':'胜方';
 const report=node('div');report.className='land-outcome';report.dataset.outcome=draw?'draw':win?'win':'loss';
 report.setAttribute('role','status');report.setAttribute('aria-atomic','true');
 const tag=node('p','本局结算');tag.className='land-outcome-kicker';
 const title=node('h3',draw?'平局':win?'你获胜':'你输了');title.className='land-outcome-title';
 const settledSeats=st.winningSide==='landlord'?[st.landlord]:[0,1,2].filter(i=>i!==st.landlord);
 const namedWinners=settledSeats.filter(i=>rematch?.present?.[i]!==false).map(i=>seatLabel(i,self));
 const lossDetail=namedWinners.length?namedWinners.join('、')+' 获胜（'+side+'）':side+'获胜';
 const detail=node('p',forfeited?'已判负 · 本局不能继续操作':draw?'本局未分胜负':win?(st.winningSide?'你是'+side:'对手退出，本局胜利'):lossDetail);detail.className='land-outcome-detail';
 report.append(tag,title,detail);
 const rank=room?.rank_result;
 if(rank?.eligible){
  const change=rank.deltas?.[self],current=rank.ratings?.[self];
  if(Number.isFinite(change)&&Number.isFinite(current)){
   const line=node('p','段位 '+(change>=0?'+':'')+change+' · 当前 '+current+' 分');line.className='land-outcome-points';report.append(line);
  }
 }else if(rank?.reason==='pair_limit'||draw){
  const line=node('p',draw?'本局不计分':'今日同对手计分局数已达上限');line.className='land-outcome-points';report.append(line);
 }
 renderRematchActions(report,self);
 return report;
}
function landlord(st){
 const self=room.seat,mine=onlineTurn(),playing=st.phase==='playing';
 const panel=node('div');panel.className='land-room';
 const info=node('div');info.className='land-info';
 const presentCount=onlineSettled()&&rematch?rematch.present.filter(Boolean).length:room.joined;
 const modeTag=node('span',(room.access==='public'?'公开匹配':'好友房')+' · '+presentCount+'/'+room.seats+' 人');modeTag.className='land-tag';
 const bottom=node('div');bottom.className='land-bottom';bottom.append(node('span','底牌'));
 if(st.bottom.length){for(const card of st.bottom)bottom.append(landCard(card));}
 else for(let i=0;i<3;i++){const back=node('span','✦');back.className='land-back';back.setAttribute('aria-label','未公开的底牌');bottom.append(back);}
 info.append(modeTag,bottom);panel.append(info);
 const seats=node('div');seats.className='land-opponents';
 seats.append(landSeat(st,(self+1)%3,self),landSeat(st,(self+2)%3,self));panel.append(seats);
 const table=node('div');table.className='land-felt';
 const central=node('div');central.className='land-center';
 const settled=st.status!=='playing';
 if(settled)table.classList.add('land-felt-settled');
 const tag=node('p',st.lastPlay?(settled?'桌面 · 最后一手':'桌面 · 上一手'):st.phase==='bidding'?'叫地主':'桌面');tag.className='land-felt-tag';
 let playTitle=st.status!=='playing'?'本局结束':st.phase==='bidding'?(st.highestBid?'当前叫分：'+st.highestBid+' 分':'等待首轮叫分'):'新一轮 · 等待首出';
 if(st.lastPlay){
  const prev=st.lastPlay,who=seatLabel(prev.seat,self);
  playTitle=who+landPlayLabel(prev.combo?.type,prev.combo?.rank);
 }
 const headline=node('p',playTitle);headline.className='land-play-title';
 central.append(tag,headline);
 if(st.lastPlay){
  const cards=node('div');cards.className='land-last-cards';cards.dataset.count=st.lastPlay.cards.length;
  cards.dataset.group=st.lastPlay.cards.length>10?'large':st.lastPlay.cards.length>5?'medium':'small';
  cards.setAttribute('aria-label',settled?'最后一手':'上一手');
  for(const card of st.lastPlay.cards)cards.append(landCard(card));
  central.append(cards);
 }else if(!settled){
  const n=node('span',st.phase==='bidding'?'叫到 3 分直接成为地主':'先出牌的人不能过牌');n.className='land-center-hint';central.append(n);
 }
 if(settled)central.append(landOutcome(st,self));
 table.append(central,landSeat(st,self,self));panel.append(table);
 const tray=node('div');tray.className='land-tray';
 const handtitle=node('div');handtitle.className='land-hand-title';
 handtitle.append(node('strong','我的手牌'),node('span',st.hand.length+' 张'));
 const hand=node('div');hand.className='hand land-hand';
 const count=Math.max(1,st.hand.length);
 hand.style.setProperty('--count',String(count));
 hand.style.setProperty('--interval','calc((100% - var(--hand-card-w)) / '+Math.max(1,count-1)+')');
 const feedback=node('p',playing?landSelectionLabel():st.phase==='bidding'?(mine?'轮到你叫分':'等待其他人叫分'):'本局已结束');feedback.className='land-feedback';
 let playButton;const cardButtons=[];
 const refreshSelection=()=>{cardButtons.forEach(b=>b.setAttribute('aria-pressed',String(selected.has(Number(b.dataset.card)))));feedback.textContent=landSelectionLabel();if(playButton)playButton.disabled=!mine||!selected.size;};
 for(const [i,c] of st.hand.entries()){
  const b=landCard(c,true);
  b.dataset.card=String(c);cardButtons.push(b);b.style.setProperty('--i',String(i));b.setAttribute('aria-pressed',String(selected.has(c)));b.disabled=!mine||!playing;
  b.onclick=()=>{
   if(busy||!onlineTurn()||b._skipClick)return;
   if(selected.has(c))selected.delete(c);else selected.add(c);refreshSelection();message();
  };
  hand.append(b);
 }
 if(mine&&playing){
  let swipe=null;
  const indexAt=x=>{let result=-1;cardButtons.forEach((b,i)=>{const a=b.getBoundingClientRect();if(x>=a.left&&x<=a.right)result=i;});return result;};
  const setIndex=i=>{if(i<0||swipe.visited.has(i))return;swipe.visited.add(i);const c=st.hand[i];if(swipe.select)selected.add(c);else selected.delete(c);};
  hand.addEventListener('pointerdown',e=>{if(e.button!==0||busy||!onlineTurn())return;const i=indexAt(e.clientX);if(i<0)return;swipe={id:e.pointerId,last:i,select:!selected.has(st.hand[i]),visited:new Set()};activeSwipe=true;hand.setPointerCapture(e.pointerId);setIndex(i);refreshSelection();e.preventDefault();});
  hand.addEventListener('pointermove',e=>{if(!swipe||swipe.id!==e.pointerId)return;const i=indexAt(e.clientX);if(i<0)return;for(let j=Math.min(i,swipe.last);j<=Math.max(i,swipe.last);j++)setIndex(j);swipe.last=i;refreshSelection();});
  const end=e=>{if(!swipe||swipe.id!==e.pointerId)return;swipe=null;activeSwipe=false;for(const b of cardButtons){b._skipClick=true;setTimeout(()=>b._skipClick=false,100);}refreshSelection();};
  hand.addEventListener('pointerup',end);hand.addEventListener('pointercancel',end);hand.addEventListener('lostpointercapture',end);
 }
 tray.append(handtitle,hand,feedback);
 if(st.phase==='bidding'){
  const row=node('div');row.className='land-actions land-bids';
  for(const v of [0,1,2,3]){const b=button(v?v+' 分':'不叫',()=>move({type:'bid',value:v}),v===3?'primary':'');b.disabled=!mine||(v!==0&&v<=st.highestBid);row.append(b);}
  tray.append(row);
 }else if(playing){
  const actions=node('div');actions.className='land-actions';
  playButton=button('出牌',()=>move({type:'play',cards:[...selected]}),'primary');
  const pass=button('过牌',()=>move({type:'pass'}));
  playButton.disabled=!mine||!selected.size;pass.disabled=!mine||!st.lastPlay||st.lastPlay.seat===self;
  const hints=Array.isArray(room.hints)?room.hints:[];const hint=button('提示',()=>{if(!hints.length||busy||!onlineTurn())return;selected=new Set(hints[hintIndex++%hints.length]);refreshSelection();feedback.textContent='提示 '+((hintIndex-1)%hints.length+1)+' / '+hints.length+' · '+landSelectionLabel();});hint.disabled=!mine||!hints.length;actions.append(hint,playButton,pass);tray.append(actions);
 }
 if(!settled||st.hand.length)panel.append(tray);dom.arena.append(panel);showLandEffect(st,table);
}
function presenceLabel(seat){return (room?.forfeits||[]).includes(seat)?'已判负':(room?.disconnected||[]).includes(seat)?'掉线 · AI托管':'';}
function playEffectKey(st){const p=st?.lastPlay;return p?room?.id+':'+p.seat+':'+p.cards.join(','):'';}
function rememberEffect(st){if(st?.game==='landlord'){lastEffectKey=playEffectKey(st);lastSpringKey=st.spring?room?.id+':'+st.spring:'';}}
function showLandEffect(st,table){
 const key=playEffectKey(st),springKey=st.spring?room?.id+':'+st.spring:'';
 let kind='';
 if(key&&key!==lastEffectKey){lastEffectKey=key;const t=st.lastPlay?.combo?.type;if(t?.startsWith('airplane'))kind='plane';else if(t==='bomb'||t==='rocket')kind=t;}
 if(springKey&&springKey!==lastSpringKey){lastSpringKey=springKey;kind='spring';}
 if(!kind)return;
 const effects={plane:['✈','飞机'],bomb:['💥','炸弹'],rocket:['🚀','王炸'],spring:['🌸',st.spring==='anti-spring'?'反春':'春天']};
 const overlay=node('div');overlay.className='game-effect effect-'+kind;overlay.setAttribute('aria-hidden','true');
 const symbol=node('span',effects[kind][0]);symbol.className='effect-symbol';overlay.append(symbol,node('strong',effects[kind][1]));if(kind==='rocket')overlay.append(node('span','☁'));table.append(overlay);setTimeout(()=>overlay.remove(),1800);
}
function seatLabel(seat,self){
 if(seat===self)return '你';
 if(mode==='npc')return game?.players===3?'NPC '+(seat+1):'NPC';
 const name=room?.player_names?.[seat]?.replace(/（(?:掉线托管|已判负)）$/,'');
 return typeof name==='string'&&name.trim()?name.trim():game?.players===3?(seat===(self+1)%3?'左侧对手':'右侧对手'):'对手';
}
function winners(st,self){
 if(st.game!=='landlord'){if(st.winner===self)return '你获胜';const name=mode==='npc'?'NPC':seatLabel(st.winner,self);return name+' 获胜';}
 const farmerWin=st.winningSide==='farmers';
 const won=farmerWin?[0,1,2].filter(n=>n!==st.landlord):[st.landlord];
 const others=won.filter(n=>n!==self).map(n=>seatLabel(n,self));
 if(won.includes(self))return farmerWin?'你获胜（农民）':'你获胜（地主）';
 return others.join('、')+' 获胜（'+(farmerWin?'农民':'地主')+'）';
}
function memoryPairPending(st){
 return st.game==='memory'&&st.reveal?.length===2&&st.reveal.every(i=>st.board[i]===-1)&&memoryCovered!==st.ply;
}
function presentMemory(st){
 clearTimeout(memoryTimer);
 if(!memoryPairPending(st))return false;
 const ply=st.ply,token=epoch;
 memoryTimer=setTimeout(()=>{
  if(token!==epoch||game?.game!=='memory'||game.ply!==ply)return;
  memoryCovered=ply;draw();
 },1250);
 return true;
}
function board(st,parent){
 const local=mode==='npc',seat=local?0:room.seat;
 // st is the authoritative local board or the already-sanitized remote view.
 const view=local?playerView(st,seat):st,pending=memoryPairPending(st);
 const can=st.status==='playing'&&st.turn===seat&&!pending&&(local||!(room?.forfeits||[]).includes(seat));
 const zone=node('div');zone.className='board w'+st.width+' board-'+st.game;
 if(st.game==='gomoku'){
  const ns='http://www.w3.org/2000/svg',grid=document.createElementNS(ns,'svg'),lines=document.createElementNS(ns,'path');
  grid.setAttribute('viewBox','0 0 15 15');grid.setAttribute('class','gomoku-grid');grid.setAttribute('aria-hidden','true');
  lines.setAttribute('d',Array.from({length:15},(_,i)=>'M.5 '+(i+.5)+'H14.5 M'+(i+.5)+' .5V14.5').join(' '));
  grid.append(lines);zone.append(grid);
 }
 const moves=can?new Set(legalMoves(st)):null;
 const labels=st.game==='tictactoe'?['×','○']:['●','○','◆'];
 let falling=-1;
 if(st.game==='connect4'){
  if(dropSnapshot&&st.ply===dropSnapshot.ply+1&&Number.isInteger(st.lastMove)&&
     dropSnapshot.board[st.lastMove]===-1&&st.board[st.lastMove]>=0)falling=st.lastMove;
  dropSnapshot={ply:st.ply,board:st.board.slice()};
 }
 for(let i=0;i<st.board.length;i++){
  const col=i%st.width,row=Math.floor(i/st.width),owner=st.board[i],memory=st.game==='memory';
  const v=memory&&!(owner<0&&memoryCovered===st.ply)?view.faces?.[i]:null;
  const face=memory?(v==null?'✦':['🍋','🍎','🌙','🌻','🎈','⭐','🍀','🍒'][v]||String(v)):(owner<0?'':labels[owner]);
  const target=st.game==='connect4'?col:i;
  const b=button('',()=>move(target));b.dataset.row=row;b.dataset.col=col;
  const visible=memory?v!=null:owner>=0;
  const piece=node('span',st.game==='gomoku'||st.game==='connect4'?'':face);piece.className='board-piece';piece.setAttribute('aria-hidden','true');b.append(piece);
  b.setAttribute('aria-label',st.game==='connect4'?'第 '+(col+1)+' 列':
     '第 '+(row+1)+' 行第 '+(col+1)+' '+(st.game==='gomoku'?'个交点':'列')+(visible?' '+face:''));
  b.disabled=!can||!moves.has(target);
  if(memory&&visible)b.classList.add('face-up');
  if(st.game==='reversi'&&moves?.has(i)&&owner<0)b.classList.add('can-land');
  if(owner>=0)b.classList.add('p'+owner);
  if(st.winningLine?.includes(i))b.classList.add('winning');
  if(st.lastMove===i)b.classList.add('last');
  if(falling===i)piece.classList.add('drop','drop-'+row);
  zone.append(b);
 }
 parent.append(zone);
}
const boardTips={
 gomoku:'点横竖线的交点落子，先连成五子就赢。',
 tictactoe:'在九宫格内落子，先连成横、竖或斜线就赢。',
 connect4:'点一列让棋子落下，先连成四子就赢。',
 reversi:'夹住对方棋子就能翻面；结束时棋子多的人赢。',
 memory:'每次翻两张。相同得一分并继续，翻错就盖回去换人。'
};
const boardActions={gomoku:'落子',tictactoe:'落子',connect4:'落子',reversi:'落子',memory:'翻牌'};
function boardSeat(st,seat,self){
 const local=seat===self,el=node('div');
 el.className='land-seat tabletop-seat';el.dataset.owner=String(seat);
 el.dataset.seat=local?'self':st.players===2?'top':seat===(self+1)%st.players?'left':'right';
 if(!local&&onlineSettled()&&rematch?.present?.[seat]===false){el.classList.add('land-seat-empty');el.setAttribute('aria-label','空位');return el;}
 const active=st.status==='playing'&&st.turn===seat;
 const ready=onlineSettled()&&rematch?.ready?.[seat]===true;
 el.classList.toggle('is-turn',active);
 const marks=st.game==='tictactoe'?['×','○']:['●','○','◆'];
 const marker=node('span',st.game==='memory'?'✦':marks[seat]);marker.className='tabletop-marker';marker.setAttribute('aria-hidden','true');
 const copy=node('div');copy.className='land-seat-copy';
 const label=node('strong',seatLabel(seat,self));label.className='land-name';copy.append(label);
 const side=st.game==='tictactoe'?['叉方','圈方'][seat]:['先手','次席','第三席'][seat];
 const count=Array.isArray(st.scores)?st.scores[seat]+(st.game==='memory'?' 对':' 枚'):side;
 const data=node('span',count);data.className='tabletop-seat-data';copy.append(data);
 el.append(marker,copy);
 const presence=presenceLabel(seat);
 if(active||ready||presence){
  const flag=node('span',presence|| (ready?'已准备':local?'轮到你':boardActions[st.game]+'中'));
  flag.className='land-seat-flag'+(ready?' is-ready':'');el.append(flag);
 }
 return el;
}
function boardOutcome(st,self){
 const forfeited=(room?.forfeits||[]).includes(self),tied=st.status==='draw'&&!forfeited,won=!forfeited&&!tied&&st.winner===self;
 const result=node('div');result.className='land-outcome tabletop-outcome';result.dataset.outcome=tied?'draw':won?'win':'loss';
 result.setAttribute('role','status');result.setAttribute('aria-atomic','true');
 const kicker=node('p','本局结算');kicker.className='land-outcome-kicker';
 const title=node('h3',tied?'平局':won?'你获胜':'你输了');title.className='land-outcome-title';
 const label=forfeited?'已判负 · 本局不能继续操作':tied?'本局未分胜负':won?'本局胜利':(rematch?.present?.[st.winner]===false?'对手':seatLabel(st.winner,self))+' 获胜';
 const detail=node('p',label);detail.className='land-outcome-detail';
 result.append(kicker,title,detail);
 const rank=room?.rank_result,points=node('p',mode==='npc'?'人机练习 · 不计段位':
  rank?.eligible&&Number.isFinite(rank.deltas?.[self])&&Number.isFinite(rank.ratings?.[self])?
    '段位 '+(rank.deltas[self]>=0?'+':'')+rank.deltas[self]+' · 当前 '+rank.ratings[self]+' 分':
    rank?.reason==='pair_limit'?'今日同对手计分局数已达上限':'本局不计段位');
 points.className='land-outcome-points';result.append(points);
 if(onlineSettled())renderRematchActions(result,self);
 else if(mode==='npc'){
  const actions=node('div');actions.className='land-rematch-actions';
  const again=button('再来一局',()=>{const players=st.players,id=st.game;epoch++;clearTimeout(npcTimer);clearTimeout(memoryTimer);open('npc');picked=id;game=newGame(id,players);draw();},'primary');
  actions.append(again,button('返回游戏菜单',leave));
  const wrap=node('div');wrap.className='land-rematch';wrap.append(actions);result.append(wrap);
 }
 return result;
}
function boardTable(st){
 const self=mode==='npc'?0:room.seat,table=node('div');table.className='land-room tabletop';table.dataset.boardGame=st.game;
 const meta=node('div');meta.className='tabletop-meta';
 const host=mode==='npc'?'人机练习 · 不计段位':(room.access==='public'?'公开匹配':'好友房')+' · '+(rematch?.present?.filter(Boolean).length??room.joined)+'/'+st.players+' 人';
 const tag=node('span',host);tag.className='land-tag';
 const moves=node('span',st.ply+' '+(st.game==='memory'?'次翻牌':'步'));moves.className='tabletop-moves';meta.append(tag,moves);table.append(meta);
 const opponents=node('div');opponents.className='land-opponents tabletop-opponents';opponents.dataset.count=String(st.players-1);
 for(let i=1;i<st.players;i++)opponents.append(boardSeat(st,(self+i)%st.players,self));
 const mount=node('div');mount.className='tabletop-mount';
 if(st.status!=='playing')mount.classList.add('has-outcome');
 board(st,mount);
 if(st.status!=='playing'){
  const center=node('div');center.className='tabletop-overlay';center.append(boardOutcome(st,self));mount.append(center);
 }
 const footer=node('div');footer.className='tabletop-footer';footer.append(boardSeat(st,self,self));
 const help=node('p',st.status==='playing'&&memoryPairPending(st)?'图案不同，马上盖回去…':boardTips[st.game]);help.className='table-tip';
 table.append(opponents,mount,footer,help);dom.arena.append(table);
}

function draw(){
 const isOnline=mode==='online',id=game?.game||room?.game||picked;
 const round=!!game;
 if(isOnline&&room?.status==='playing')guardNativeRoomHistory();else releaseNativeRoomHistory();
 document.documentElement.classList.toggle('land-active',round);
 $('land-rules').hidden=!round;
 if(round)$('land-rules').querySelector('p').textContent=id==='landlord'?'三人叫分，3 分直接拿地主。桌面显示当前要压的牌；两人都过牌后，上一手出牌者重新领出。':boardTips[id]||'';
 $('table-title').textContent=titles[id];$('room-info').textContent=isOnline?(room.access==='public'?'公开匹配':'好友房')+' · '+room.joined+'/'+room.seats+' 人':'人机练习 · 不计段位';
 $('invites').hidden=!isOnline||room.access!=='private'||room.status!=='lobby';
 if(isOnline&&room.code)$('invitation-code').textContent=room.code;
 $('table-tip').hidden=true;
 if(!game){dom.turn.textContent='等待其他玩家加入…';return;}
 const self=isOnline?room.seat:0,waiting=presentMemory(game);
 dom.turn.textContent=game.status==='playing'?
   waiting?'图案不同，马上盖回去…':(game.game==='landlord'&&game.phase==='bidding'?'叫地主 · ':'')+
   (game.turn===self?(game.game==='memory'?'轮到你 · '+(game.reveal?.length===1?'再翻一张':'翻第一张'):'轮到你'):'轮到 '+seatLabel(game.turn,self)):
   game.status==='draw'?'本局结束：平局':'本局结束';
 $('result').textContent='';
 dom.arena.replaceChildren();
 if(game.game==='landlord')landlord(game);else boardTable(game);
 if(onlineSettled())scheduleRematch();
 if(isOnline&&(room.forfeits||[]).includes(self)&&game.status==='playing')dom.turn.textContent='你已判负，本局的剩余回合由 AI 托管';
}
$('copy').onclick=async()=>{if(room?.code)try{await navigator.clipboard.writeText(inviteText(room.game,room.code));message('已复制邀请链接和邀请码。');}catch{message('复制失败，可以手动复制上面的邀请码。');}};
$('load-friends').onclick=async()=>{
 $('friend-picker').hidden=false;
 try{
  const r=await fetch('/api/direct-messages',{credentials:'same-origin',cache:'no-store',signal:AbortSignal.timeout(8000)});
  const d=await r.json();if(!r.ok)throw Error(d.error||'无法读取聊天好友。');
  const opts=d.items.filter(x=>x.can_send).map(x=>{const o=node('option',x.nickname||x.username);o.value=x.id;return o;});
  $('peer').replaceChildren(...opts);if(!opts.length)message('暂时没有可收邀请的会话。可复制邀请码，或发好友申请。');
 }catch(e){fail(e);}
};
$('send-friend').onclick=async()=>{
 const id=$('peer').value,r=room;if(!id||!r?.code)return;
 try{await api({action:'send',id,message:crypto.randomUUID(),body:inviteText(r.game,r.code)},'/api/direct-messages');message('邀请已发到好友聊天。');}
 catch(e){fail(e);}
};
$('request-friend').onclick=async()=>{
 const handle=$('friend-id').value.trim();if(!/^@?[a-z0-9_]{3,32}$/i.test(handle)){message('请填写对方的账号 ID。');return;}
 try{await api({action:'request',handle},'/api/direct-messages');message('申请已发送。对方通过后就能把邀请卡发给他。');}catch(e){fail(e);}
};

if(!validLinked)void resumeOnline();
document.addEventListener('visibilitychange',()=>{if(!document.hidden&&mode==='online')schedule();});
