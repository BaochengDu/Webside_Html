const $=id=>document.getElementById(id);
const choose=$('profile-avatar-choose'),file=$('profile-avatar-file'),form=$('profile-avatar-form'),message=$('profile-avatar-status');
const photo=$('profile-avatar-picture'),placeholder=$('profile-avatar-placeholder');
let profile=null, revision=0, uploading=false, renderId=0, selection=0, crop=null, dialog=null;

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
 revision++;renderId++;discardCrop();
 profile=null;photo.hidden=true;photo.removeAttribute('src');
 placeholder.hidden=false;placeholder.textContent='✦';form.hidden=true;
 file.value='';message.textContent='';
}
export function showProfileAvatar(next){
 if(!photo)return;
 const previously=profile?.username;
 profile=next;
 if(previously!==next.username||!next.self){revision++;discardCrop();file.value='';message.textContent='';}
 form.hidden=!next.self;
 placeholder.textContent=Array.from(next.nickname.trim())[0]||'✦';
 if(previously!==next.username)renderImage();
}

const EDGE=384;
const clamp=(n,lo,hi)=>Math.min(hi,Math.max(lo,n));
let drag=null;
function discardCrop(){
 selection++;
 drag=null;
 crop?.image.close();
 crop=null;
 if(dialog?.open)dialog.close();
}
function draw(){
 if(!crop)return;
 const canvas=$('avatar-crop-canvas'),ctx=canvas.getContext('2d',{alpha:false});
 if(!ctx)throw Error('这个浏览器无法处理图片。');
 const {image,zoom}=crop,edge=Math.min(image.width,image.height)/zoom;
 crop.x=clamp(crop.x,edge/2,image.width-edge/2);
 crop.y=clamp(crop.y,edge/2,image.height-edge/2);
 ctx.fillStyle='#fff';ctx.fillRect(0,0,EDGE,EDGE);
 ctx.drawImage(image,crop.x-edge/2,crop.y-edge/2,edge,edge,0,0,EDGE,EDGE);
}
function shift(dx,dy){
 if(!crop)return;
 const canvas=$('avatar-crop-canvas');
 const width=canvas.getBoundingClientRect().width;
 if(!width)return;
 const k=Math.min(crop.image.width,crop.image.height)/(crop.zoom*width);
 crop.x-=dx*k;crop.y-=dy*k;
 draw();
}
function makeDialog(){
 if(dialog)return dialog;
 dialog=document.createElement('dialog');
 dialog.className='avatar-crop-dialog';
 dialog.setAttribute('aria-labelledby','avatar-crop-title');
 dialog.setAttribute('aria-describedby','avatar-crop-hint');
 dialog.innerHTML=`
 <h2 id="avatar-crop-title">裁剪头像</h2>
 <p id="avatar-crop-hint">拖动照片调整位置，也可以用方向键移动。拖动滑杆放大照片。</p>
 <div class="avatar-crop-stage" data-shape="circle">
  <canvas id="avatar-crop-canvas" width="384" height="384" tabindex="0" aria-label="头像预览，可用方向键移动照片"></canvas>
 </div>
 <div class="avatar-crop-settings">
  <label for="avatar-crop-zoom">缩放</label>
  <input type="range" id="avatar-crop-zoom" min="1" max="4" step=".01" value="1" autofocus>
  <div class="avatar-crop-shapes" role="group" aria-label="预览形状">
   <button type="button" data-crop-shape="circle" aria-pressed="true">圆形预览</button>
   <button type="button" data-crop-shape="square" aria-pressed="false">方形预览</button>
  </div>
 </div>
 <div class="avatar-crop-actions">
  <button type="button" data-crop-cancel>取消</button>
  <button type="button" class="avatar-crop-confirm">确定更换</button>
 </div>`;
 document.body.append(dialog);
 const canvas=$('avatar-crop-canvas');
 const zoom=$('avatar-crop-zoom');
 zoom.addEventListener('input',()=>{if(crop){crop.zoom=Number(zoom.value);draw();}});
 for(const button of dialog.querySelectorAll('[data-crop-shape]')){
  button.addEventListener('click',()=>{
   dialog.querySelector('.avatar-crop-stage').dataset.shape=button.dataset.cropShape;
   for(const shape of dialog.querySelectorAll('[data-crop-shape]'))shape.setAttribute('aria-pressed',String(shape===button));
  });
 }
 canvas.addEventListener('pointerdown',e=>{
  if(!crop||drag||!e.isPrimary||e.button!==0)return;
  drag={id:e.pointerId,x:e.clientX,y:e.clientY};
  canvas.setPointerCapture(e.pointerId);
 });
 canvas.addEventListener('pointermove',e=>{
  if(!drag||drag.id!==e.pointerId)return;
  shift(e.clientX-drag.x,e.clientY-drag.y);
  drag.x=e.clientX;drag.y=e.clientY;
 });
 for(const type of ['pointerup','pointercancel','lostpointercapture'])canvas.addEventListener(type,e=>{if(drag?.id===e.pointerId)drag=null;});
 canvas.addEventListener('keydown',e=>{
  const delta={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[e.key];
  if(!delta)return;
  e.preventDefault();
  const step=e.shiftKey?20:5;
  shift(delta[0]*step,delta[1]*step);
 });
 dialog.addEventListener('cancel',event=>{event.preventDefault();discardCrop();});
 dialog.querySelector('[data-crop-cancel]').onclick=()=>discardCrop();
 dialog.querySelector('.avatar-crop-confirm').onclick=()=>void confirmCrop();
 return dialog;
}
async function beginCrop(blob){
 if(!profile?.self||uploading)return;
 discardCrop();
 const epoch=selection,current=revision;
 message.textContent='';
 if(!blob||!['image/png','image/jpeg','image/webp'].includes(blob.type)||blob.size>15000000){
  message.textContent='请选择不超过 15 MB 的 JPG、PNG 或 WebP 图片。';return;
 }
 let image;
 try{image=await createImageBitmap(blob);}catch{
  if(epoch===selection&&current===revision)message.textContent='图片无法读取，请换一张。';
  return;
 }
 if(epoch!==selection||current!==revision||!profile?.self){image.close();return;}
 crop={image,x:image.width/2,y:image.height/2,zoom:1};
 try{
  const editor=makeDialog();
  $('avatar-crop-zoom').value='1';
  editor.querySelector('[data-crop-shape="circle"]').click();
  draw();
  editor.showModal();
 }catch(error){discardCrop();message.textContent=error.message||'暂时无法裁剪这张照片。';}
}
async function confirmCrop(){
 if(!crop||!profile?.self||uploading)return;
 let image;
 try{image=$('avatar-crop-canvas').toDataURL('image/jpeg',.87).split(',')[1];}
 catch{message.textContent='头像无法保存，请换一张照片。';discardCrop();return;}
 if(!image){message.textContent='头像无法保存，请换一张照片。';discardCrop();return;}
 const start=revision;
 discardCrop();
 uploading=true;choose.disabled=true;message.textContent='正在上传头像…';
 try{
  const r=await fetch('/api/user-avatar',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({image}),cache:'no-store',signal:AbortSignal.timeout(15000)});
  const result=await r.json().catch(()=>null);
  if(!r.ok||!result?.ok)throw Error(result?.error||'上传失败，请稍后重试。');
  if(start!==revision)return;
  message.textContent='头像已更新。';renderImage(true);
 }catch(error){if(start===revision)message.textContent=error.message||'上传失败，请稍后重试。';}
 finally{uploading=false;choose.disabled=false;}
}
if(form&&choose){
 form.onsubmit=event=>event.preventDefault();
 choose.addEventListener('click',()=>{if(profile?.self&&!uploading)file.click();});
 file.addEventListener('change',()=>{const blob=file.files?.[0];file.value='';if(blob)void beginCrop(blob);});
 window.addEventListener('pagehide',discardCrop);
}
