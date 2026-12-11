const ua=navigator.userAgent||'',hints=navigator.userAgentData;
const onWindows=(/^windows$/i.test(hints?.platform||'')||/\bWindows NT\b/i.test(ua))&&!hints?.mobile&&!/Windows Phone/i.test(ua);
const dialog=document.querySelector('#windows-client-options');
const entries=['#avatar-chat-entry','#home-tools-entry'].map(id=>document.querySelector(id)).filter(Boolean);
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
if(onWindows&&typeof dialog?.showModal==='function'&&download&&web){
 for(const link of entries)link.setAttribute('aria-haspopup','dialog');
 let checked=false;
 const basic='原生客户端支持聊天、AI 分身和工具箱。也可以不安装，直接继续用网页版。';
 const unavailable=()=>{if(description)description.textContent='安装程序暂不可用，你仍可以直接继续用网页版。';};
 fetch('/windows-release/installer.json',{cache:'no-cache',credentials:'same-origin',redirect:'error',
  signal:typeof AbortSignal.timeout==='function'?AbortSignal.timeout(5500):undefined})
 .then(r=>r.ok?r.json():null).then(data=>{
  const url=safeRelease(data); checked=true;
  if(!url){unavailable();return;}
  if(description)description.textContent=basic;
  download.href=url;download.hidden=false;download.textContent='下载 Windows x64 安装程序 · '+data.version+(data.installerRevision?'（新版安装器）':'');
 }).catch(()=>{checked=true;unavailable();});
 for(const link of entries)link.addEventListener('click',event=>{
  if(event.defaultPrevented||event.button!==0||event.ctrlKey||event.metaKey||event.shiftKey||event.altKey)return;
  web.href=link.href;web.textContent=link.id==='avatar-chat-entry'?'网页在线聊天':'继续用网页版';
  if(!checked&&description)description.textContent='正在检查 Windows 安装程序。也可以直接继续用网页版。';
  event.preventDefault();if(!dialog.open)dialog.showModal();
 });
 web.addEventListener('click',()=>dialog.close());
}

