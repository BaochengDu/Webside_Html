import {gameInvite,inviteCard} from '/android-feature-trials/game-invite.mjs';
import {tripMarker,travelCard} from '/travel-card.js?v=1';
import {drawMessageMeta,markRecalled,findMessage,installMessageActions,isRecalled} from '/chat-message-actions.js?v=1';
import {createTransferReader,drawTransferCard,mergeChatTimeline,compareChatRows} from '/web-transfer-cards.js?v=1';
import {enterSubmits,submitForm} from '/form-enter.js?v=1';
import {isChatId as uuid, isHandle, portrait, profileName} from '/chat-identity.js?v=1';
import {installPhotoChat} from '/chat-photo-web.js?v=5';
import {installLocalChatVoice} from '/chat-local-voice.js?v=4';
const $=id=>document.getElementById(id);
const make=(tag,text='')=>{const el=document.createElement(tag);el.textContent=text;return el;};
const query=new URLSearchParams(location.search);
const embedded=query.get('widget')==='1'&&window.parent!==window;
const managed=embedded&&query.get('picker')==='1';
if(managed)document.documentElement.dataset.managed='true';
function notify(message){if(managed)window.parent.postMessage(message,location.origin);}
const startId=query.get('thread'),startHandle=query.get('peer');
const native=query.get('app')==='1'&&/Android|Bowen/i.test(navigator.userAgent);
if(native){
 document.documentElement.dataset.nativeChat='true';
 if(uuid(startId))document.documentElement.dataset.nativePeer='true';
}
const loginLink=document.querySelector('#dm-login a');
loginLink.href='/account.html?return=direct-messages'+(uuid(startId)?'&thread='+encodeURIComponent(startId):isHandle(startHandle)?'&peer='+encodeURIComponent(startHandle):'')+(native?'&app=1':'');
let startPending=true;
document.documentElement.dataset.widget=String(embedded);
const endpoint='/api/direct-messages';
const workspace=$('dm-workspace'),conversation=$('dm-conversation'),scroller=$('dm-scroll'),status=$('dm-status');
const list=$('dm-threads'),messages=$('dm-messages'),older=$('dm-older'),send=$('dm-send'),body=$('dm-body');
const buttons=$('dm-thread-controls'),format=new Intl.DateTimeFormat('zh-CN',{dateStyle:'short',timeStyle:'short'});
let threads=[],thread=null,loaded=[],seen=new Set(),scoped=0,inboxMore=false,running=false,viewer=null;
let sendRetry=null, olderMore=false,inboxSerial=0,readBusy=false;
const transferCards=createTransferReader();let historyEpoch=null;
let lastPresence=0,renderedInbox='',renderedThread='',opening=false,liveSerial=0;
const recalledBodies=new Map(),mutating=new Set();
const note=m=>{status.textContent=m;};
const voice=installLocalChatVoice({button:$('dm-voice'),input:body,status:$('dm-voice-status'),
  canRecord:()=>!workspace.hidden&&!conversation.hidden&&!send.hidden&&thread?.can_send===true,
  target:()=>thread?.id||null});
const findRow=id=>loaded.find(row=>row.id===id);
const dmAuthor=row=>row.mine?'你':thread?.nickname||thread?.username||'对方';
const msgActions=installMessageActions({root:messages,input:body,composer:send,lookup:findRow,author:dmAuthor,
 canCompose:()=>!running&&thread?.can_send===true,
 canMutate:row=>row.mine===true&&!row.pending&&row.body!=='[照片]'&&!tripMarker(row.body)&&!gameInvite(row.body)&&!mutating.has(row.id),
 change:mutateMessage,note:m=>{$('dm-thread-status').textContent=m;}});
function auth(authenticated,pending=false){
  $('dm-login').hidden=authenticated||pending;workspace.hidden=!authenticated;
  if(!authenticated){
    if(!pending)notify({type:'bowen-dm-logout'});
    voice.cancel();msgActions.reset();recalledBodies.clear();
    inboxSerial++;scoped++;transferCards.clear();photos?.reset();threads=[];loaded=[];thread=null;seen=new Set();sendRetry=null;
    list.replaceChildren();messages.replaceChildren();conversation.hidden=true;renderedInbox='';renderedThread='';lastPresence=0;
    workspace.dataset.open='false';send.hidden=true;body.value='';
    viewer?.disconnect();note('');
  }
}
async function request(query={},payload){
  const url=endpoint+(Object.keys(query).length?'?'+new URLSearchParams(query):'');
  const res=await fetch(url,{cache:'no-store',credentials:'same-origin',...(payload?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)}:{})});
  if(res.status===401){auth(false);throw new Error('请重新登录后再试。');}
  const data=await res.json().catch(()=>null);
  if(!res.ok||!data)throw new Error(typeof data?.error==='string'?data.error:'暂时无法连接私信，请稍后再试。');
  return data;
}
function label(t){
  if(t.blocked_by_me)return '已屏蔽';
  if(t.status==='pending')return t.direction==='incoming'?'收到聊天请求':'等待对方同意';
  if(t.status==='declined')return '请求未通过';
  if(t.can_send!==true)return '当前无法发送';
  return t.online===true?'在线':'可以聊天';
}
function time(value){
  const when=new Date(value);return value&&Number.isFinite(when.getTime())?format.format(when):'';
}
function joined(first,second){
  const seen=new Set();
  return [...first,...second].filter(r=>uuid(r.id)&&!seen.has(r.id)&&seen.add(r.id));
}
function showInbox(){
  const state=JSON.stringify([threads,thread?.id,inboxMore]);
  if(renderedInbox===state)return;renderedInbox=state;
  const focused=document.activeElement?.dataset?.threadId;
  const rows=threads.map(row=>{
    const li=make('li'),btn=make('button');btn.type='button';btn.className='dm-thread';btn.dataset.threadId=row.id;
    if(thread?.id===row.id)btn.setAttribute('aria-current','true');
    const name=make('strong');
    name.append(portrait(row.nickname||row.username,row.username),make('span',row.nickname||row.username));
    const unread=make('span',Number(row.unread)>0?String(row.unread):'');unread.className='dm-unread';unread.hidden=Number(row.unread)<=0;
    if(!unread.hidden)unread.setAttribute('aria-label',row.unread+' 条未读');
    btn.append(name,unread,make('small','@'+row.username+' · '+label(row)));li.append(btn);
    btn.addEventListener('click',()=>void openThread(row.id));return li;
  });
  $('dm-empty').hidden=rows.length>0;list.replaceChildren(...rows);$('dm-more-threads').hidden=!inboxMore;
  if(focused&&uuid(focused))list.querySelector('[data-thread-id="'+focused+'"]')?.focus({preventScroll:true});
}
async function inbox(more=false,quiet=false){
  const serial=++inboxSerial,last=more?threads.at(-1):null;
  try{
    const data=await request(last?{before:last.updated_at,prior:last.id}:{});
    if(serial!==inboxSerial)return false;
    auth(true);inboxMore=data.has_more===true;
    threads=joined(more?threads:[],Array.isArray(data.items)?data.items:[]);
    showInbox();if(!quiet)note('');void presence();
    if(startPending){startPending=false;if(uuid(startId)&&!thread)void openThread(startId);
      else if(isHandle(startHandle)){const match=threads.find(t=>t.username?.toLowerCase()===startHandle.toLowerCase());if(match)void openThread(match.id);else $('dm-handle').value='@'+startHandle;}}
    return true;
  }catch(e){if(serial===inboxSerial&&!quiet)note(e.message);return false;}
}
function action(text,kind,area=buttons){
  const b=make('button',text);b.type='button';b.addEventListener('click',()=>void act(kind,b));area.append(b);
}
function showThread(){
  const t=thread;
  $('dm-peer').replaceChildren(profileName(t.username,t.nickname||t.username,{avatar:true,newTab:embedded}));
  $('dm-thread-status').textContent=label(t);
  const state=JSON.stringify([t.id,t.status,t.direction,t.blocked_by_me,t.can_send]);
  if(renderedThread!==state){
    renderedThread=state;buttons.replaceChildren();
    if(t.blocked_by_me)action('取消屏蔽','unblock');
  else{
    if(t.status==='pending'&&t.direction==='incoming'){action('同意','accept');action('拒绝','decline');}
      if(t.status!=='pending'||t.direction!=='incoming'){
        const more=make('details');more.className='dm-chat-options';
        more.append(make('summary','聊天设置'));buttons.append(more);
        action('屏蔽','block',more);
      }else action('屏蔽','block');
    }
  }
  send.hidden=t.can_send!==true;voice.update();
}
function paneVisible(){
  if(document.hidden||workspace.hidden)return false;
  if(!embedded)return true;
  const outside=window.frameElement;
  return outside!==null&&outside.getClientRects().length>0;
}
const presented=()=>paneVisible()&&!conversation.hidden;
const photos=installPhotoChat({form:send,available:!native,visible:presented,onChange:()=>{if(presented())showMessages();},onSent:()=>{void reloadThread({forceBottom:true});void inbox(false,true);}});
async function presence(){
  if(!paneVisible()||!document.hasFocus()||Date.now()-lastPresence<30000)return;
  lastPresence=Date.now();
  try{await request({},{action:'presence'});}catch{}
}
async function markSeen(id,message){
  const key=id+':'+(message||'request');
  if(readBusy||!presented()||seen.has(key)||thread?.id!==id)return;
  readBusy=true;const epoch=scoped;
  try{
    await request({},{action:'read',id,...(message?{message}:{})});
    if(epoch!==scoped)return;
    seen.add(key);
    void inbox(false,true);
  }catch{}finally{readBusy=false;}
}
function observeRead(){
  viewer?.disconnect();viewer=null;
  if(!presented()||!thread||!Number(thread.unread))return;
  const latest=loaded[0];
  if(!latest){if(thread.status==='pending'&&thread.direction==='incoming')void markSeen(thread.id);return;}
  const node=Array.from(messages.children).find(el=>el.dataset.messageId===latest.id),id=thread.id;
  if(!node)return;
  if(typeof IntersectionObserver!=='function'){
    if(scroller.scrollHeight-scroller.scrollTop-scroller.clientHeight<15)void markSeen(id,latest.id);
    return;
  }
  viewer=new IntersectionObserver(entries=>{if(entries.some(e=>e.isIntersecting))void markSeen(id,latest.id);},{root:scroller,threshold:.25});
  viewer.observe(node);
}
function showMessages(isOlder=false,newThread=false,forceBottom=false){
  const height=scroller.scrollHeight,wasAtBottom=height-scroller.scrollTop-scroller.clientHeight<36,top=scroller.scrollTop;
  const nodes=mergeChatTimeline(loaded,transferCards.rows,olderMore,transferCards.more).map(m=>{
    if(m.kind==='credit-transfer')return drawTransferCard(m,time(m.created_at),make);
    const li=make('li');li.className='dm-message';li.dataset.messageId=m.id;li.dataset.mine=String(m.mine===true);
    if(isRecalled(m)){markRecalled(li,m,{author:dmAuthor,original:recalledBodies.get(m.id),onRecover:msgActions.recover});return li;}
    const photo=photos?.bubble(m),trip=tripMarker(m.body),game=gameInvite(m.body);
    if(trip)m.actionText='[旅行行程]';
    li.append(photo||(trip?travelCard(trip):game?inviteCard(game,make):make('p',m.body)),make('small',(m.mine?'我 · ':'')+time(m.created_at)));
    drawMessageMeta(li,m,{lookup:findRow,author:dmAuthor,onFind:id=>{if(!findMessage(messages,id))$('dm-thread-status').textContent='原消息未加载，可先查看更早的记录。';}});return li;
  });
  messages.replaceChildren(...nodes);older.hidden=!(olderMore||transferCards.more);
  if(isOlder)scroller.scrollTop=top+scroller.scrollHeight-height;
  else if(newThread||forceBottom||wasAtBottom)scroller.scrollTop=scroller.scrollHeight;
  observeRead();
}
async function reloadThread({previous=false,fresh=false,forceBottom=false,quiet=false}={}){
  if(!thread||(previous&&historyEpoch===scoped))return;
  const id=thread.id,epoch=scoped,last=previous?loaded.at(-1):null,serial=previous?null:++liveSerial;
  if(previous)historyEpoch=epoch;
  try{
    if(previous){
      const cards=transferCards.refresh(id,{previous:true});
      if(!olderMore){await cards;if(epoch===scoped){showMessages(true);photos?.sync(thread,loaded);}return;}
      const data=await request({thread:id,...(last?{before:last.created_at,prior:last.id}:{})});
      await cards;
      if(epoch!==scoped||data.thread?.id!==id)return;
      loaded=joined(loaded,Array.isArray(data.messages)?data.messages:[]).sort((a,b)=>compareChatRows(b,a));olderMore=data.has_more===true;
      showMessages(true);photos?.sync(thread,loaded);return;
    }
    const data=await request({thread:id});
    if(epoch!==scoped||serial!==liveSerial||data.thread?.id!==id)return;
    const updates=Array.isArray(data.messages)?data.messages:[],previousId=loaded[0]?.id;
    const prior=JSON.stringify(loaded.map(x=>[x.id,x.body,x.reply_to_id,x.reply_preview,x.edited_at,x.recalled_at]));
    const amendments=Array.isArray(data.changes)?data.changes.filter(x=>findRow(x.id)).map(x=>({...findRow(x.id),...x})):[];
    thread=data.thread;showThread();if(fresh)notify({type:'bowen-dm-peer',id,username:thread.username,nickname:thread.nickname});
    if(fresh){loaded=joined([],updates);olderMore=data.has_more===true;}
    else{loaded=joined([...amendments,...updates],loaded).sort((a,b)=>compareChatRows(b,a));if(updates.length&&!previousId)olderMore=data.has_more===true;}
    const newTail=loaded[0]?.id!==previousId;
    const changed=prior!==JSON.stringify(loaded.map(x=>[x.id,x.body,x.reply_to_id,x.reply_preview,x.edited_at,x.recalled_at]));
    if(fresh||forceBottom||changed)showMessages(false,fresh,forceBottom||newTail);else observeRead();
    photos?.sync(thread,loaded);
    void transferCards.refresh(id,{force:fresh}).then(changed=>{if(changed&&epoch===scoped)showMessages();});
  }catch(e){if(epoch===scoped&&!quiet)$('dm-thread-status').textContent=e.message;}
  finally{if(previous&&historyEpoch===epoch)historyEpoch=null;}
}
async function openThread(id){
  if(thread?.id!==id){voice.cancel();$('dm-voice-status').textContent='';}
  if(!uuid(id)||thread?.id===id)return;
  notify({type:'bowen-dm-active',id});
  msgActions.reset();recalledBodies.clear();scoped++;transferCards.clear(id);photos?.reset();thread={id};renderedThread='';loaded=[];olderMore=false;sendRetry=null;body.value='';viewer?.disconnect();
  conversation.hidden=false;workspace.dataset.open='true';buttons.replaceChildren();messages.replaceChildren();
  $('dm-peer').textContent='';$('dm-thread-status').textContent='正在读取…';send.hidden=true;older.hidden=true;showInbox();
  const epoch=scoped;opening=true;
  try{await reloadThread({fresh:true});}finally{if(epoch===scoped)opening=false;}
}
async function mutateMessage(action,row,value){
  if(!thread||thread.can_send!==true||!row?.mine||isRecalled(row)||row.pending||row.body==='[照片]'||mutating.has(row.id))throw new Error('只能修改自己发出的消息。');
  const id=thread.id,epoch=scoped;
  let result;mutating.add(row.id);
  try{result=await request({},{id,action,message_id:row.id,...(action==='edit'?{body:value}:{})});}finally{mutating.delete(row.id);}
  if(epoch!==scoped)return;
  if(action==='recall'){recalledBodies.set(row.id,row.body);if(recalledBodies.size>20)recalledBodies.delete(recalledBodies.keys().next().value);}
  liveSerial++;
  const evidence=result.message??{...row,...(action==='edit'?{body:value,edited_at:new Date().toISOString()}:{body:'消息已撤回',recalled_at:new Date().toISOString()})};
  loaded=loaded.map(x=>x.id===row.id?{...x,...evidence}:x);
  if(msgActions.draft?.id===row.id&&action==='recall')msgActions.clear();
  showMessages();void reloadThread({quiet:true});
}
async function act(kind,button){
  if(running||!thread)return;
  const id=thread.id,epoch=scoped;
  if(kind==='block'&&!window.confirm('屏蔽这个账号？屏蔽后将不能互发私信。'))return;
  running=true;button.disabled=true;
  try{
    await request({},{action:kind,id});
    if(epoch===scoped)await reloadThread();
    void inbox(false,true);
  }catch(e){if(epoch===scoped)$('dm-thread-status').textContent=e.message;}
  finally{running=false;button.disabled=false;}
}
$('dm-request').addEventListener('submit',async e=>{
  e.preventDefault();
  const input=$('dm-handle'),handle=input.value.trim().replace(/^@/,'').toLowerCase();
  if(running||!/^[a-z0-9_]{3,32}$/.test(handle))return;
  running=true;const button=e.currentTarget.querySelector('button');button.disabled=true;note('正在发起请求…');
  try{const data=await request({},{action:'request',handle});input.value='';await inbox();if(uuid(data.id))await openThread(data.id);note('聊天请求已处理。');}
  catch(err){note(err.message);}
  finally{running=false;button.disabled=false;}
});
enterSubmits(body,()=>{if(!running&&!send.hidden)submitForm(send);});
send.addEventListener('submit',async e=>{
  e.preventDefault();
  const value=body.value.trim();
  if(running||thread?.can_send!==true||!value||Array.from(value).length>1000)return;
  voice.cancel();const id=thread.id,epoch=scoped,draft=msgActions.draft;
  const replyId=draft?.kind==='reply'?draft.id:null;
  if(!sendRetry||id!==sendRetry.id||value!==sendRetry.body||replyId!==(sendRetry.reply_to_id??null))
    sendRetry={action:'send',id,body:value,message:crypto.randomUUID(),...(replyId?{reply_to_id:replyId}:{})};
  running=true;const button=send.querySelector('button[type=submit]');button.disabled=true;
  try{
    if(draft?.kind==='edit')await mutateMessage('edit',findRow(draft.id),value);
    else{
      const ack=await request({},sendRetry);
      if(epoch===scoped){
        liveSerial++;
        const row=ack.message??{id:sendRetry.message,body:value,mine:true,created_at:new Date().toISOString(),reply_to_id:replyId};
        if(uuid(row.id)&&typeof row.body==='string')loaded=joined([row],loaded).sort((a,b)=>compareChatRows(b,a));
        showMessages(false,false,true);void reloadThread({forceBottom:true});
      }
    }
    if(epoch===scoped){sendRetry=null;if(body.value.trim()===value)body.value='';if(msgActions.draft===draft)msgActions.clear();}
    void inbox(false,true);
  }catch(err){if(epoch===scoped)$('dm-thread-status').textContent=err.message;}
  finally{running=false;button.disabled=false;}
});
$('dm-back').addEventListener('click',()=>{
  if(managed){notify({type:'bowen-dm-menu'});return;}
  voice.cancel();msgActions.reset();recalledBodies.clear();scoped++;transferCards.clear();photos?.reset();thread=null;conversation.hidden=true;workspace.dataset.open='false';loaded=[];sendRetry=null;body.value='';viewer?.disconnect();showInbox();
});
older.addEventListener('click',()=>void reloadThread({previous:true}));
$('dm-more-threads').addEventListener('click',()=>void inbox(true));
$('dm-reload').addEventListener('click',()=>void inbox());
$('dm-check-login').addEventListener('click',()=>void inbox());
window.addEventListener('pageshow',e=>{
 if(e.persisted){auth(false,true);note('正在恢复会话…');startPending=true;opening=false;void inbox();}
});
document.addEventListener('visibilitychange',()=>{if(!document.hidden){void inbox(false,true);if(!opening)void reloadThread({quiet:true});}});
window.addEventListener('focus',()=>{void presence();void inbox(false,true);if(!opening)void reloadThread({quiet:true});});
let pulseBusy=false,lastInbox=0,online=true;
async function pulse(){
  if(pulseBusy||!paneVisible()||!online)return;
  pulseBusy=true;
  try{
    if(thread&&!running&&!opening&&presented())await reloadThread({quiet:true});
    if(Date.now()-lastInbox>9000){lastInbox=Date.now();await inbox(false,true);}
  }finally{pulseBusy=false;}
}
window.addEventListener('offline',()=>{online=false;});
window.addEventListener('online',()=>{online=true;void pulse();});
window.addEventListener('message',e=>{
  if(!managed||e.origin!==location.origin||e.source!==window.parent)return;
  if(e.data?.type==='bowen-dm-select'&&uuid(e.data.id)){
    startPending=false;void openThread(e.data.id);
  }else if(e.data?.type==='bowen-dm-inbox'){
    voice.cancel();msgActions.reset();recalledBodies.clear();scoped++;transferCards.clear();photos?.reset();thread=null;conversation.hidden=true;workspace.dataset.open='false';loaded=[];sendRetry=null;body.value='';viewer?.disconnect();showInbox();requestAnimationFrame(()=>{void inbox(false,true);});
  }else if(e.data==='bowen-dm-wake'){
    requestAnimationFrame(()=>{lastInbox=0;void pulse();});
  }
});
window.setInterval(()=>void pulse(),1450);
void inbox();
