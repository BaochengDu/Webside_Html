const $=id=>document.getElementById(id);
const file=$('profile-avatar-file'),form=$('profile-avatar-form'),message=$('profile-avatar-status');
const photo=$('profile-avatar-picture'),placeholder=$('profile-avatar-placeholder');
let profile=null, revision=0, uploading=false, renderId=0;

function avatarURL(name,refresh=false){
 const path='/api/user-avatar?user='+encodeURIComponent(name);
 return refresh?path+'&v='+Date.now():path;
}
function renderImage(refresh=false){
 if(!profile||!photo)return;
 const n=++renderId;
 photo.hidden=true;placeholder.hidden=false;
 const url=avatarURL(profile.username,refresh);
 photo.onload=()=>{
  if(n!==renderId)return;
  photo.hidden=false;placeholder.hidden=true;
 };
 photo.onerror=()=>{
  if(n!==renderId)return;
  photo.removeAttribute('src');photo.hidden=true;placeholder.hidden=false;
 };
 photo.src=url;
}
export function clearProfileAvatar(){
 if(!photo)return;
 revision++;renderId++;
 profile=null;photo.hidden=true;photo.removeAttribute('src');
 placeholder.hidden=false;placeholder.textContent='✦';form.hidden=true;
 file.value='';message.textContent='';
}
export function showProfileAvatar(next){
 if(!photo)return;
 const previously=profile?.username;
 profile=next;
 if(previously!==next.username){revision++;file.value='';message.textContent='';}
 form.hidden=!next.self;
 placeholder.textContent=Array.from(next.nickname.trim())[0]||'✦';
 if(previously!==next.username)renderImage();
}

async function payload(blob){
 if(!blob||!['image/png','image/jpeg','image/webp'].includes(blob.type)||blob.size>15000000)
  throw Error('请选择不超过 15 MB 的 JPG、PNG 或 WebP 图片。');
 const image=await createImageBitmap(blob).catch(()=>{throw Error('图片无法读取，请换一张。');});
 try{
  const canvas=document.createElement('canvas');canvas.width=canvas.height=384;
  const ctx=canvas.getContext('2d',{alpha:false});
  if(!ctx)throw Error('这个浏览器无法处理图片。');
  const edge=Math.min(image.width,image.height);
  ctx.fillStyle='#fff';ctx.fillRect(0,0,384,384);
  ctx.drawImage(image,(image.width-edge)/2,(image.height-edge)/2,edge,edge,0,0,384,384);
  return canvas.toDataURL('image/jpeg',.87).split(',')[1];
 }finally{image.close();}
}
if(form)form.onsubmit=async event=>{
 event.preventDefault();
 if(!profile?.self||uploading)return;
 const start=revision,button=form.querySelector('button[type=submit]');
 uploading=true;button.disabled=true;message.textContent='正在上传头像…';
 try{
  const image=await payload(file.files?.[0]);
  if(start!==revision)return;
  const r=await fetch('/api/user-avatar',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({image}),cache:'no-store',signal:AbortSignal.timeout(15000)});
  const result=await r.json().catch(()=>null);
  if(!r.ok||!result?.ok)throw Error(result?.error||'上传失败，请稍后重试。');
  if(start!==revision)return;
  file.value='';message.textContent='头像已更新。';renderImage(true);
 }catch(error){if(start===revision)message.textContent=error.message||'上传失败，请稍后重试。';}
 finally{uploading=false;button.disabled=false;}
};
