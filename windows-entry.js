const ua=navigator.userAgent||'',hints=navigator.userAgentData;
const onWindows=(/^windows$/i.test(hints?.platform||'')||/\bWindows NT\b/i.test(ua))&&!hints?.mobile&&!/Windows Phone/i.test(ua);
const dialog=document.querySelector('#windows-client-options');
const entries=[...document.querySelectorAll('a[href="function.html"],a[href="/function.html"]')].filter(link=>!link.closest('dialog'));
const download=document.querySelector('#windows-client-download'),web=document.querySelector('#windows-client-web');
const description=document.querySelector('#windows-client-description');

function safeRelease(data){
 if(typeof data?.version!=='string'||!/^\d{1,4}\.\d{1,4}\.\d{1,4}$/.test(data.version)||!(/^[\da-f]{64}$/i.test(data?.sha256||'')))return null;
 const rev=data.installerRevision;
 if(rev!==undefined&&(!Number.isInteger(rev)||rev<2||rev>99))return null;
 const file='TongChat-Setup-x64-'+data.version+(rev===undefined?'':'-r'+rev)+'.exe';
 try{
  const u=new URL(data.url,location.origin);
  if(u.protocol!=='https:'||u.username||u.password||u.search||u.hash)return null;
  if((u.origin===location.origin&&u.pathname==='/windows-release/'+file)||
      (u.origin==='https://github.com'&&u.pathname==='/BaochengDu/Webside_Html/releases/download/tongchat-windows-v'+data.version+'/'+file))return u.href;
 }catch{}
 return null;
}
const HIDE_FOR=3*24*60*60*1000;
const HIDE_KEY='tongchat.windows-prompt.hide-until.v1';
const snooze=document.querySelector('#windows-client-web-snooze');
function modified(ev){return ev.button!==0||ev.ctrlKey||ev.metaKey||ev.shiftKey||ev.altKey;}
function suppressed(){
 try{
  const until=Number(localStorage.getItem(HIDE_KEY)),now=Date.now();
  return Number.isSafeInteger(until)&&until>now&&until<=now+HIDE_FOR;
 }catch{return false;}
}
if(onWindows&&typeof dialog?.showModal==='function'&&download&&web&&snooze){
 for(const link of entries)link.setAttribute('aria-haspopup','dialog');
 let started=false;
 const basic='原生客户端支持聊天、AI 分身和工具箱。也可以不安装，直接继续用网页版。';
 const unavailable=()=>{if(description)description.textContent='安装程序暂不可用，你仍可以直接继续用网页版。';};
 function checkInstaller(){
  if(started)return;
  started=true;
  if(description)description.textContent='正在检查 Windows 安装程序。也可以直接继续用网页版。';
  fetch('/windows-release/installer.json',{cache:'no-cache',credentials:'same-origin',redirect:'error',
   signal:typeof AbortSignal.timeout==='function'?AbortSignal.timeout(5500):undefined})
  .then(r=>r.ok?r.json():null).then(data=>{
   const url=safeRelease(data);
   if(!url){unavailable();return;}
   if(description)description.textContent=basic;
   download.href=url;download.hidden=false;download.textContent='下载 Windows x64 安装程序 · '+data.version+(data.installerRevision?'（新版安装器）':'');
  }).catch(unavailable);
 }
 for(const link of entries)link.addEventListener('click',event=>{
  if(event.defaultPrevented||modified(event)||suppressed())return;
  web.href=link.href;snooze.href=link.href;
  if(!dialog.open)dialog.showModal();
  event.preventDefault();checkInstaller();
 });
 web.addEventListener('click',event=>{if(!event.defaultPrevented&&!modified(event))dialog.close();});
 snooze.addEventListener('click',event=>{
  if(event.defaultPrevented||modified(event))return;
  try{localStorage.setItem(HIDE_KEY,String(Date.now()+HIDE_FOR));}catch{}
  dialog.close();
 });
}
