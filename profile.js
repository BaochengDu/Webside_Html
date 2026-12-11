import {clearProfileAvatar,showProfileAvatar} from './profile-avatar.js?v=2';
const $=id=>document.getElementById(id);
const query=new URLSearchParams(location.search);
const user=query.get('user');
$('profile-signin').querySelector('a').href='/account.html?return=profile'+(/^[a-z0-9_]{3,32}$/i.test(user||'')?'&peer='+encodeURIComponent(user):'');
const url='/api/social-profile'+(user!==null?'?user='+encodeURIComponent(user):'');
const networkUrl='/api/social-profile?network=1';
const num=new Intl.NumberFormat('zh-CN');
const validId=id=>typeof id==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(id);
const validCount=n=>Number.isSafeInteger(n)&&n>=0;
let profile=null,network=null,busy=false,networkBusy=false,revision=0;
const status=$('profile-status'),like=$('profile-like'),follow=$('profile-follow'),content=$('profile-content');
const netStatus=$('profile-network-status'),retry=$('profile-network-retry'),message=$('profile-message');

function displayNetwork(data){
 network=data;
 $('profile-following-count').textContent=data?num.format(data.following_count):'—';
 $('profile-follower-count').textContent=data?num.format(data.follower_count):'—';
 follow.hidden=!profile||profile.self||!data||data.blocked;
 follow.textContent=data?.following?'已关注 · 取消':'关注';
 follow.setAttribute('aria-pressed',String(data?.following===true));
 if(profile){
  message.hidden=profile.self||data?.blocked===true;
  message.href=data?.friend&&validId(data.thread_id)
   ?'/direct-messages.html?thread='+encodeURIComponent(data.thread_id)
   :'/direct-messages.html?peer='+encodeURIComponent(profile.username);
 }
}
function clear(){
 profile=null;
 displayNetwork(null);
 netStatus.textContent='';retry.hidden=true;
 clearProfileAvatar();
 content.hidden=true;
 $('profile-title').textContent='用户主页';
 $('profile-site-owner').hidden=true;
 $('profile-signin').hidden=true;
 $('profile-search-section').hidden=true;
}
function display(data){
 profile=data;
 showProfileAvatar(data);
 $('profile-title').textContent=data.nickname;
 $('profile-site-owner').hidden=!(data.is_site_owner===true&&data.username==='bowen');
 $('profile-handle').textContent='@'+data.username;
 $('profile-member').hidden=!data.is_member;
 $('profile-posts').textContent=num.format(data.posts);
 $('profile-likes').textContent=num.format(data.likes);
 like.hidden=data.self;
 like.textContent=data.liked?'♥ 已点赞，点一下取消':'♡ 点赞主页';
 like.setAttribute('aria-pressed',String(data.liked));
 $('own-profile').hidden=!data.self;
 displayNetwork(network);
 $('profile-signin').hidden=true;
 $('profile-search-section').hidden=false;
 content.hidden=false;
 status.textContent='';
}
async function call(endpoint,write){
 const res=await fetch(endpoint,{cache:'no-store',signal:AbortSignal.timeout(12000),...(write?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(write)}:{})});
 const data=await res.json().catch(()=>null);
 if(!res.ok||!data){const error=new Error(data?.error||'暂时无法连接主页，请稍后重试。');error.code=res.status;throw error;}
 return data;
}
async function loadNetwork(write=null){
 if(!profile||networkBusy)return;
 const id=revision,username=profile.username,prior=network;
 networkBusy=true;follow.disabled=true;retry.hidden=true;
 netStatus.textContent=write?'正在更新关注…':'正在读取关注信息…';
 try{
  const data=await call(write?networkUrl:networkUrl+'&user='+encodeURIComponent(username),write);
  if(id!==revision)return;
  if(data.username!==username||!validCount(data.following_count)||!validCount(data.follower_count)||
    ['following','follows_you','friend','blocked','self'].some(key=>typeof data[key]!=='boolean'))throw Error();
  displayNetwork(data);
  netStatus.textContent=data.friend?'已互相关注，可以直接发消息。'
   :data.follows_you&&!data.self?'对方已关注你。'
   :write&&!data.following?'已取消关注。':'';
 }catch(error){
  if(id!==revision)return;
  if(error.code===401){clear();$('profile-signin').hidden=false;status.textContent=error.message;return;}
  displayNetwork(prior);
  retry.hidden=false;
  netStatus.textContent=error.message||'暂时无法获取关注信息。';
 }finally{
  if(id===revision){networkBusy=false;follow.disabled=false;}
 }
}
async function load(){
 const id=++revision;
 clear();networkBusy=false;follow.disabled=false;status.textContent='正在加载…';
 try{
  const data=await call(url);
  if(id!==revision)return;
  display(data);void loadNetwork();
 }catch(error){
  if(id!==revision)return;
  status.textContent=error.message;
  $('profile-signin').hidden=error.code!==401;
  $('profile-search-section').hidden=error.code!==404&&error.code!==400;
 }
}
like.onclick=async()=>{
 if(!profile||profile.self||busy)return;
 const id=revision;
 busy=true;like.disabled=true;
 try{
  const data=await call(url,{user:profile.username,like:!profile.liked});
  if(id===revision&&profile)display(data);
 }catch(error){
  if(id!==revision)return;
  if(error.code===401){revision++;clear();$('profile-signin').hidden=false;}
  status.textContent=error.message;
 }finally{busy=false;like.disabled=false;}
};
follow.onclick=()=>{
 if(!profile||profile.self||!network||network.blocked)return;
 void loadNetwork({user:profile.username,follow:!network.following});
};
retry.onclick=()=>void loadNetwork();
window.addEventListener('pageshow',event=>{if(event.persisted)void load();});
void load();
