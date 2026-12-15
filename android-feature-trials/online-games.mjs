import {games,newGame,playMove,playerView,npcMove,legalMoves} from './online-board.mjs';
import {inviteText} from './game-invite.mjs';
const $=id=>document.getElementById(id),dom={games:$('games'),notice:$('notice'),arena:$('arena'),seats:$('seats'),turn:$('turn'),table:$('table'),lounge:$('lounge')};
const all={...games,landlord:{title:'斗地主',players:[3]}},titles={gomoku:'五子棋',tictactoe:'井字棋',connect4:'四子棋',reversi:'黑白棋',memory:'记忆翻牌',landlord:'斗地主'};
const style=new URLSearchParams(location.search).get('theme');if(new URLSearchParams(location.search).get('app')==='1') $('login-help').textContent='真人对局需要登录。在潼Chat 内登录后，再返回棋室。';document.documentElement.dataset.theme=style==='dark'?'dark':'light';
let picked='gomoku', mode=null,game=null,room=null,loop=null,busy=false,epoch=0,npcTimer=null,selected=new Set();
const message=(copy='')=>{dom.notice.textContent=copy;dom.notice.hidden=!copy;};
function node(tag,txt){
 const n=document.createElement(tag);if(txt!==undefined)n.textContent=txt;return n;
}
function button(txt,fn,cls){const b=node('button',txt);b.type='button';if(cls)b.className=cls;b.onclick=fn;return b;}
const choice=()=>Number(dom.seats.value);
function choose(id){
 picked=id;dom.games.querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.game===id)));
 dom.seats.replaceChildren(...all[id].players.map(n=>{const o=node('option',n+' 人');o.value=n;return o;}));
 $('npc').hidden=id==='landlord';$('game-note').textContent=id==='landlord'?'斗地主只支持三位真人联网，不支持人机。':'游客可玩人机；好友房和公开匹配需要登录。';
 $('rank').textContent='';
}
for(const id of Object.keys(all)){const b=button(titles[id],()=>choose(id));b.dataset.game=id;dom.games.append(b);}choose('gomoku');
async function api(payload,path='/api/online-games'){
 const r=await fetch(path,{method:'POST',headers:{'Content-Type':'application/json'},credentials:'same-origin',cache:'no-store',body:JSON.stringify(payload),signal:AbortSignal.timeout(10000)});
 let d;try{d=await r.json();}catch{throw Error('联机服务还没开放，或暂时连不上。人机练习仍可使用。');}
 if(!r.ok){const e=Error(d.error||'暂时无法连接。');e.status=r.status;e.code=d.code;throw e;}return d;
}
function fail(e){if(e.status===401)$('login-help').hidden=false;message(e.message);}
function open(modeName){
 mode=modeName;selected.clear();dom.lounge.hidden=true;dom.table.hidden=false;$('friend-picker').hidden=true;
 $('result').textContent='';message();dom.arena.replaceChildren();
}
function leave(){
 epoch++;clearTimeout(loop);clearTimeout(npcTimer);loop=null;busy=false;
 const old=room;mode=null;room=null;game=null;selected.clear();dom.table.hidden=true;dom.lounge.hidden=false;message();
 if(old?.status==='lobby')void api({action:'cancel',room:old.id}).catch(()=>{});
}
$('back').onclick=leave;
$('npc').onclick=()=>{if(picked==='landlord')return;open('npc');game=newGame(picked,choice());draw();};
async function enter(action,code){
 if(busy)return;busy=true;message();const now=++epoch;
 try{
   const r=await api(action==='join'?{action,code}:{action,game:picked,seats:choice()});if(now!==epoch)return;
   open('online');room=r;game=r.state;draw();schedule();
 }catch(e){if(now===epoch)fail(e);}
 finally{if(now===epoch)busy=false;}
}
$('friends').onclick=()=>enter('create');$('match').onclick=()=>enter('match');
$('join').onclick=()=>{const code=$('code').value.trim().toUpperCase();if(!/^[A-Z0-9]{12}$/.test(code)){message('请填写 12 位邀请码。');return;}enter('join',code);};
$('rank-button').onclick=async()=>{
 try{const r=await api({action:'rank',game:picked});$('rank').textContent=titles[picked]+' · '+r.rating+' 分 · 第 '+r.position+' 名 · '+r.played+' 局计分';}
 catch(e){fail(e);}
};
const linked=new URLSearchParams(location.search).get('join');
if(linked&&/^[A-Z0-9]{12}$/.test(linked)){$('code').value=linked;message('已带入邀请码。登录后点「加入」。');}
function schedule(){
 clearTimeout(loop);if(!room||!['lobby','playing'].includes(room.status)||mode!=='online')return;
 const token=epoch,id=room.id;
 loop=setTimeout(async()=>{
  try{
   if(document.hidden||busy){schedule();return;}
   const update=await api({action:'get',room:id});if(token!==epoch||room?.id!==id)return;
   if(update.revision!==room.revision){room=update;game=update.state;draw();}
  }catch(e){if(token!==epoch)return;if([401,404].includes(e.status)){message(e.message);return;}message('连接暂不稳定，正在重试…');}
  if(token===epoch)schedule();
 },room.status==='lobby'?2200:1800);
}
function onlineTurn(){return game?.status==='playing'&&game.turn===room?.seat;}
async function move(value){
 if(!game||game.status!=='playing'||busy)return;
 if(mode==='npc'){
   if(game.turn!==0)return;
   try{game=playMove(game,0,value);draw();npc();}catch(e){message('这个位置现在不能下。');}
   return;
 }
 if(!onlineTurn())return;
 busy=true;const token=epoch;
 try{
  const r=await api({action:'move',room:room.id,revision:room.revision,move:value});
  if(token!==epoch)return;room=r;game=r.state;selected.clear();draw();message();
 }catch(e){if(token===epoch)message(e.message);}
 finally{if(token===epoch){busy=false;schedule();}}
}
function npc(){
 clearTimeout(npcTimer);if(mode!=='npc'||game?.status!=='playing'||game.turn===0)return;
 const token=epoch;npcTimer=setTimeout(()=>{
  if(token!==epoch||mode!=='npc'||game.turn===0||game.status!=='playing')return;
  const seat=game.turn,m=npcMove(game,seat);
  if(m!==null){game=playMove(game,seat,m);draw();npc();}
 },game.game==='memory'?600:300);
}
const cardFace=c=>c>=52?(c===52?'小王':'大王'):[3,4,5,6,7,8,9,10,'J','Q','K','A','2'][Math.floor(c/4)]+['♠','♥','♣','♦'][c%4];
function landlord(st){
 const mine=onlineTurn();
 const caption=st.handCounts.map((n,i)=>'玩家 '+(i+1)+'：'+n+' 张'+(i===st.landlord?'（地主）':'')).join('　');
 dom.arena.append(node('p',caption));if(st.bottom?.length)dom.arena.append(node('p','底牌：'+st.bottom.map(cardFace).join(' ')));
 if(st.lastPlay)dom.arena.append(node('p','上手：玩家 '+(st.lastPlay.seat+1)+' · '+st.lastPlay.cards.map(cardFace).join(' ')));
 if(st.phase==='bidding'){
  dom.arena.append(node('p','当前叫分：'+st.highestBid+' 分'));
  const row=node('div');row.className='actions';for(const v of [0,1,2,3]){const b=button(v?v+' 分':'不叫',()=>move({type:'bid',value:v}));b.disabled=!mine||(v!==0&&v<=st.highestBid);row.append(b);}dom.arena.append(row);
 }
 const hand=node('div');hand.className='hand';
 for(const c of st.hand||[]){
   const b=button(cardFace(c),()=>{if(selected.has(c))selected.delete(c);else selected.add(c);b.setAttribute('aria-pressed',String(selected.has(c)));});
   if(c===53||c<52&&[1,3].includes(c%4))b.classList.add('red');b.setAttribute('aria-pressed',String(selected.has(c)));b.disabled=!mine||st.phase!=='playing';hand.append(b);
 }
 dom.arena.append(hand);
 if(st.phase==='playing'){
  const buttons=node('div');buttons.className='actions';const p=button('出牌',()=>move({type:'play',cards:[...selected]}),'primary');
  const pass=button('过牌',()=>move({type:'pass'}));p.disabled=!mine;pass.disabled=!mine||!st.lastPlay||st.lastPlay.seat===room.seat;buttons.append(p,pass);dom.arena.append(buttons);
 }
}
function board(st){
 const local=mode==='npc',seat=local?0:room.seat,can=st.status==='playing'&&st.turn===seat;
 const view=local?playerView(st,0):st,zone=node('div');zone.className='board w'+st.width;
 const moves=can?new Set(legalMoves(st)):null;
 const labels=st.game==='tictactoe'?['×','○']:['●','○','◆'];
 if(st.game==='reversi'||st.game==='memory')dom.arena.append(node('p',st.scores?.map((x,i)=>'玩家 '+(i+1)+'：'+x).join('　')||''));
 for(let i=0;i<st.board.length;i++){
  const col=i%st.width,owner=st.board[i],v=st.game==='memory'?view.faces?.[i]:null;
  const label=st.game==='memory'?(v===null||v===undefined?'？':['🍋','🍎','🌙','🌻','🎈','⭐','🍀','🍒'][v]||String(v)):(owner<0?'':labels[owner]);
  const target=st.game==='connect4'?col:i;
  const b=button(label,()=>move(target));b.setAttribute('aria-label',st.game==='connect4'?'第 '+(col+1)+' 列':'第 '+(Math.floor(i/st.width)+1)+' 行第 '+(col+1)+' 列 '+label);
  b.disabled=!can||(moves?!moves.has(target):(st.game==='connect4'?st.board[col]!==-1:st.game!=='reversi'&&owner!==-1));
  if(owner>=0)b.classList.add('p'+owner);
  if(st.lastMove===i)b.classList.add('last');zone.append(b);
 }
 dom.arena.append(zone);
}
function draw(){
 const isOnline=mode==='online',id=game?.game||room?.game||picked;
 $('table-title').textContent=titles[id];$('room-info').textContent=isOnline?(room.access==='public'?'公开匹配':'好友房')+' · '+room.joined+'/'+room.seats+' 人':'人机练习 · 不计 Rank';
 $('invites').hidden=!isOnline||room.access!=='private'||room.status!=='lobby';
 if(isOnline&&room.code)$('invitation-code').textContent=room.code;
 if(!game){dom.turn.textContent='等待其他玩家加入…';return;}
 const view=mode==='npc'?playerView(game,0):game;
 dom.turn.textContent=game.status==='playing'?(game.game==='landlord'&&game.phase==='bidding'?'叫地主 · ':'')+(game.turn===(isOnline?room.seat:0)?'轮到你':'轮到玩家 '+(game.turn+1)):game.status==='draw'?'本局结束：平局':'本局结束';
 const self=isOnline?room.seat:0;const winnerText=game.game==='landlord'?(game.winningSide==='farmers'?'农民胜':'地主胜'):game.winner===self?'你赢了':'玩家 '+(game.winner+1)+' 获胜';
 const rank=room?.rank_result;
 $('result').textContent=game.status==='playing'?'':(game.status==='won'?winnerText:game.game==='landlord'?'所有人不叫，本局不计分。':'平局')+
    (rank?.eligible?' · Rank '+(rank.deltas[self]>=0?'+':'')+rank.deltas[self]+'，当前 '+rank.ratings[self]+' 分':rank?.reason==='pair_limit'?' · 今日同对手计分局数已达上限。':'');
 dom.arena.replaceChildren();if(view.game==='landlord')landlord(view);else board(view);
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
