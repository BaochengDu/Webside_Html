import {isChatId,isHandle,portrait} from '/chat-identity.js?v=2';

const $=id=>document.getElementById(id);
const make=(tag,text='',className='')=>{const node=document.createElement(tag);node.textContent=text;node.className=className;return node;};
const specs={
  help:{title:'AI 小助手',subtitle:'使用指南、功能入口和常见问题',image:'/image/brand/bowen-180.png?v=20261224-rounded',url:'/site-help.html?widget=1&page=%2Fchat.html'},
  avatar:{title:'Bowen 分身（AI）',subtitle:'和 Bowen 的 AI 分身聊聊',image:'/image/touxiang.png',url:'/ai-avatar.html?widget=1'},
  new:{title:'发起聊天',url:'/direct-messages.html?widget=1&picker=1'}
};
const name=row=>row.nickname?.trim()||row.username;
const subtitle=row=>{
 const text=typeof row.preview==='string'?row.preview:typeof row.last_message==='string'?row.last_message:'';
 if(text.startsWith('[[trip:'))return '[旅行行程]';
 if(text&&!text.startsWith('[['))return text;
 if(row.blocked_by_me)return '已屏蔽';
 if(row.status==='pending')return row.direction==='incoming'?'收到聊天请求':'等待对方同意';
 if(row.status==='declined')return '聊天请求未通过';
 return row.online?'在线':'@'+row.username;
};
let screen={tab:'chat'}, contactsLoaded=false;
let threads=[], friends=[], threadBusy=false, friendBusy=false, threadedPages=0, signedOut=false;
const frames=new Map();
function button(text,cls){const node=make('button',text,cls);node.type='button';return node;}
function rowButton({label,hint,handle,image,unread,onOpen,key}){
 const node=button('','tc-row');node.dataset.rowKey=key;
 const content=make('span');
 content.append(make('strong',label),make('small',hint));
 const count=Number(unread);
 const badge=Number.isSafeInteger(count)&&count>0?make('span',count>99?'99+':String(count),'tc-unread'):make('span','›','tc-chev');
 if(count>0)badge.setAttribute('aria-label',count+' 条未读');else badge.setAttribute('aria-hidden','true');
 node.append(portrait(label,handle,image),content,badge);
 node.addEventListener('click',onOpen);
 return node;
}
function replaceRows(target,rows){
 const active=document.activeElement?.dataset?.rowKey;
 target.replaceChildren(...rows);
 if(active)[...target.children].find(node=>node.dataset.rowKey===active)?.focus({preventScroll:true});
}
function openAI(kind){move({tab:'chat',kind,title:specs[kind].title});}
for(const kind of ['help','avatar']){
 const {title,subtitle:hint,image}=specs[kind];
 $('tc-ai').append(rowButton({label:title,hint,image,key:kind,onOpen:()=>openAI(kind)}));
}
function openDM(row){
 const id=row.thread_id||row.id;
 if(isChatId(id))move({tab:screen.tab,kind:'dm',id,title:name(row)});
}
function move(next,{replace=false}={}){
 history[replace?'replaceState':'pushState']({tongChat:next},'');
 paint(next);
}
function ensureFrame(key,url,title){
 if(!frames.has(key)){
  const frame=document.createElement('iframe');frame.title=title;
  frame.referrerPolicy='same-origin';frame.allow="microphone 'self'";
  frame.sandbox='allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox allow-downloads allow-modals';
  frame.src=url;frames.set(key,frame);$('tc-room').append(frame);
 }
 return frames.get(key);
}
function paint(next){
 const previous=screen;
 screen=next;
 const inRoom=Boolean(next.kind), inContacts=next.tab==='contacts';
 $('tc-title').textContent=inRoom?next.title:inContacts?'通讯录':'聊天';
 $('tc-discover').hidden=inRoom;
 $('tc-back').hidden=!inRoom;
 $('tc-new').hidden=inRoom;
 $('tc-placeholder').hidden=!inRoom;
 $('tc-inbox').hidden=inRoom||inContacts;
 $('tc-contacts').hidden=inRoom||!inContacts;
 $('tc-nav').hidden=inRoom;
 $('tc-room').hidden=!inRoom;
 for(const [id,active] of [['tc-tab-chat',!inContacts],['tc-tab-contacts',inContacts]]){
  if(active)$(id).setAttribute('aria-current','page');else $(id).removeAttribute('aria-current');
 }
 if(previous.kind){
  const oldFrame=frames.get(previous.kind);
  oldFrame?.contentWindow?.postMessage('bowen-voice-stop',location.origin);
  // Keep AI history/drafts and dispose only human views so loading starts on the right thread.
  if(['dm','new'].includes(previous.kind)&&previous!==next){oldFrame?.remove();frames.delete(previous.kind);}
 }
 for(const frame of frames.values())frame.hidden=true;
 if(inRoom){
  const url=next.kind==='dm'?'/direct-messages.html?widget=1&picker=1&thread='+encodeURIComponent(next.id):specs[next.kind].url;
  ensureFrame(next.kind,url,next.title).hidden=false;
  $('tc-back').focus({preventScroll:true});
 }else if(inContacts){
  if(!contactsLoaded)void getFriends();
 }else if(previous.kind){
  void getThreads();
 }
}
function changeTab(tab){
 if(screen.tab!==tab)move({tab},{replace:true});
}
$('tc-tab-chat').addEventListener('click',()=>changeTab('chat'));
$('tc-tab-contacts').addEventListener('click',()=>changeTab('contacts'));
$('tc-new').addEventListener('click',()=>move({tab:screen.tab,kind:'new',title:specs.new.title}));
$('tc-back').addEventListener('click',()=>history.back());
window.addEventListener('popstate',event=>paint(event.state?.tongChat||{tab:'chat'}));
window.addEventListener('message',event=>{
 if(event.origin!==location.origin||!['dm','new'].includes(screen.kind)||event.source!==frames.get(screen.kind)?.contentWindow)return;
 const data=event.data;
 if(data?.type==='bowen-dm-active'&&isChatId(data.id))screen.id=data.id;
 if(data?.type==='bowen-dm-peer'&&data.id===screen.id&&isHandle(data.username)){
  screen.title=(typeof data.nickname==='string'&&data.nickname.trim())||data.username;
  $('tc-title').textContent=screen.title;
 }
 if(data?.type==='bowen-dm-menu')history.back();
 if(data?.type==='bowen-dm-logout')logout();
});

function showNote(target,message,retry,login=false){
 const note=$(target);
 note.replaceChildren(document.createTextNode(message));
 if(login){
  const link=make('a','去登录');link.href='/account.html?return=chat';note.append(' ',link);
 }else if(retry){
  const again=button('重试');again.addEventListener('click',retry);note.append(again);
 }
}
function logout(){
 signedOut=true;threads=[];friends=[];threadedPages=0;contactsLoaded=false;
 $('tc-threads').replaceChildren();$('tc-friends').replaceChildren();
 $('tc-more-threads').hidden=$('tc-more-friends').hidden=true;
 showNote('tc-thread-note','登录后可查看真人私信。',null,true);
 showNote('tc-friend-note','登录后可查看通讯录。',null,true);
}
async function request(url){
 const controller=new AbortController();
 const deadline=setTimeout(()=>controller.abort(),10000);
 try{
  const response=await fetch(url,{cache:'no-store',credentials:'same-origin',signal:controller.signal});
  if(response.status===401){logout();return null;}
  if(!response.ok)throw Error();
  const data=await response.json();if(!Array.isArray(data?.items))throw Error();signedOut=false;
  return data;
 }finally{clearTimeout(deadline);}
}
const merge=(first,second,field)=>[...new Map([...first,...second].map(row=>[row[field],row])).values()];
async function getThreads(more=false,quiet=false){
 if(threadBusy||(quiet&&(threadedPages>1||signedOut)))return;
 threadBusy=true;$('tc-more-threads').disabled=true;
 try{
  const last=more&&threads.at(-1),q=last?'?'+new URLSearchParams({before:last.updated_at,prior:last.id}):'';
  const data=await request('/api/direct-messages'+q);if(!data)return;
  const next=merge(more?threads:[],data.items.filter(item=>isChatId(item?.id)&&isHandle(item.username)),'id');
  const same=JSON.stringify(next)===JSON.stringify(threads);
  threads=next;threadedPages=more?threadedPages+1:1;
  if(!same)replaceRows($('tc-threads'),threads.map(row=>rowButton({label:name(row),hint:subtitle(row),handle:row.username,unread:row.unread,key:row.id,onOpen:()=>openDM(row)})));
  showNote('tc-thread-note',threads.length?'':'还没有真人会话。');
  $('tc-more-threads').hidden=data.has_more!==true;
 }catch{if(!quiet)showNote('tc-thread-note','暂时无法加载会话。',()=>getThreads(more));}
 finally{threadBusy=false;$('tc-more-threads').disabled=false;}
}
async function getFriends(more=false){
 if(friendBusy)return;
 friendBusy=true;$('tc-more-friends').disabled=true;
 try{
  const last=more&&friends.at(-1);
  const data=await request('/api/social-profile?network=1&view=friends'+(last?'&after='+encodeURIComponent(last.username):''));if(!data)return;
  friends=merge(more?friends:[],data.items.filter(item=>isHandle(item?.username)&&isChatId(item.thread_id)),'username');contactsLoaded=true;
  replaceRows($('tc-friends'),friends.map(row=>rowButton({label:name(row),hint:'@'+row.username,handle:row.username,key:row.username,onOpen:()=>openDM(row)})));
  showNote('tc-friend-note',friends.length?'':'还没有互关好友。互相关注后，对方会出现在这里。');
  $('tc-more-friends').hidden=data.has_more!==true;
 }catch{showNote('tc-friend-note','暂时无法加载通讯录。',()=>getFriends(more));}
 finally{friendBusy=false;$('tc-more-friends').disabled=false;}
}
$('tc-more-threads').addEventListener('click',()=>getThreads(true));
$('tc-more-friends').addEventListener('click',()=>getFriends(true));
window.addEventListener('pageshow',event=>{
 if(event.persisted){void getThreads();if(screen.tab==='contacts')void getFriends();}
});
document.addEventListener('visibilitychange',()=>{
 if(!document.hidden&&!screen.kind){void getThreads(false,true);if(screen.tab==='contacts')void getFriends();}
});
window.setInterval(()=>{if(!document.hidden&&!screen.kind&&screen.tab==='chat')void getThreads(false,true);},9000);
history.replaceState({tongChat:{tab:'chat'}},'');
void getThreads();
