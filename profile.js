import {clearProfileAvatar,showProfileAvatar} from './profile-avatar.js?v=1';
const $=id=>document.getElementById(id);
const query=new URLSearchParams(location.search);
const user=query.get('user');
$('profile-signin').querySelector('a').href='/account.html?return=profile'+(/^[a-z0-9_]{3,32}$/i.test(user||'')?'&peer='+encodeURIComponent(user):'');
const url='/api/social-profile'+(user!==null?'?user='+encodeURIComponent(user):'');
const num=new Intl.NumberFormat('zh-CN');
let profile=null,busy=false,revision=0;
const status=$('profile-status'),like=$('profile-like'),content=$('profile-content');
function clear(){
 profile=null;
 clearProfileAvatar();
 content.hidden=true;
 $('profile-title').textContent='用户主页';
 $('profile-signin').hidden=true;
 $('profile-search-section').hidden=true;
}
function display(data){
 profile=data;
 showProfileAvatar(data);
 $('profile-title').textContent=data.nickname;
 $('profile-handle').textContent='@'+data.username;
 $('profile-member').hidden=!data.is_member;
 $('profile-posts').textContent=num.format(data.posts);
 $('profile-likes').textContent=num.format(data.likes);
 like.hidden=data.self;
 like.textContent=data.liked?'♥ 已点赞，点一下取消':'♡ 点赞主页';
 like.setAttribute('aria-pressed',String(data.liked));
 $('own-profile').hidden=!data.self;
 const message=$('profile-message');message.hidden=data.self;message.href='/direct-messages.html?peer='+encodeURIComponent(data.username);
 $('profile-signin').hidden=true;
 $('profile-search-section').hidden=false;
 content.hidden=false;
 status.textContent='';
}
async function call(write){
 const res=await fetch(url,{cache:'no-store',signal:AbortSignal.timeout(12000),...(write?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(write)}:{})});
 const data=await res.json().catch(()=>null);
 if(!res.ok||!data){const error=new Error(data?.error||'暂时无法连接主页，请稍后重试。');error.code=res.status;throw error;}
 return data;
}
async function load(){
 const id=++revision;
 clear();status.textContent='正在加载…';
 try{const data=await call();if(id===revision)display(data);}
 catch(error){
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
  const data=await call({user:profile.username,like:!profile.liked});
  if(id===revision)display(data);
 }catch(error){
  if(id!==revision)return;
  if(error.code===401){clear();$('profile-signin').hidden=false;}
  status.textContent=error.message;
 }finally{busy=false;like.disabled=false;}
};
window.addEventListener('pageshow',event=>{if(event.persisted)void load();});
void load();
