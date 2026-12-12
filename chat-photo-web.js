import {freshPreviewStamp,sweepChatThumbs} from './web-preview-cache.mjs?v=1';
import {MAX_IMAGE,safeId,openPhoto} from './chat-photo-wire.js?v=1';

const DB='tongchat-web-photos-v1', ENDPOINT='/api/direct-messages?photo_relay=1';
const ACCOUNT_ENDPOINT='/api/direct-messages?photo_relay=2',ACCOUNT_FORMAT='account-private-jpeg-v2';
const dKey=owner=>'device:'+owner, pKey=owner=>'pending-v2:'+owner;
const iKey=(owner,thread,id)=>'image:'+owner+':'+thread+':'+id;
const tKey=(owner,thread,id)=>'thumb:'+owner+':'+thread+':'+id;
const node=(tag,text='')=>{const n=document.createElement(tag);n.textContent=text;return n;};
function button(text){const b=node('button',text);b.type='button';return b;}
const validRow=row=>safeId(row?.id)&&row.body==='[照片]'&&typeof row.mine==='boolean';

async function rpc(action,args,signal,endpoint=ENDPOINT){
 let res;
 try{
  res=await fetch(endpoint,{method:'POST',cache:'no-store',credentials:'same-origin',redirect:'error',
   headers:{'Content-Type':'application/json'},body:JSON.stringify({action,args}),
   signal:typeof AbortSignal.any==='function'?AbortSignal.any([signal,AbortSignal.timeout(22000)]):signal});
 }catch(e){if(signal?.aborted)throw e;throw new Error('网络暂不可用，请稍后再试。');}
 const data=await res.json().catch(()=>null);
 if(!res.ok||data?.status!=='ok'){
  const err=new Error(({login:'登录已失效，请重新登录。',limited:'操作太频繁，请稍后再试。',
   capacity:'临时中转空间已满，请稍后再试。',denied:'这段会话目前不能发图。',
   disabled:'聊天照片暂未开放。'})[data?.code]||'照片请求暂时无法完成。');
  err.status=res.status;err.code=data?.code;throw err;
 }
 return data;
}

let database;
function db(){
 if(!database)database=new Promise((resolve,reject)=>{
  const r=indexedDB.open(DB,1);
  r.onupgradeneeded=()=>r.result.createObjectStore('records');
  r.onerror=()=>reject(r.error);
  r.onblocked=()=>reject(new Error('本机照片储存暂不可用。'));
  r.onsuccess=()=>{const opened=r.result;opened.onversionchange=()=>{opened.close();database=null;};resolve(opened);};
 }).catch(err=>{database=null;throw err;});
 return database;
}
async function transaction(mode,action){
 const opened=await db();
 return new Promise((resolve,reject)=>{
  const tx=opened.transaction('records',mode);
  let value,failed=false;
  tx.oncomplete=()=>{if(!failed)resolve(value);};
  tx.onabort=()=>reject(tx.error||new Error('本机照片储存失败。'));
  tx.onerror=()=>reject(tx.error||new Error('本机照片储存失败。'));
  try{action(tx.objectStore('records'),v=>{value=v;});}
  catch(err){failed=true;tx.abort();reject(err);}
 });
}
const get=key=>transaction('readonly',(store,done)=>{const r=store.get(key);r.onsuccess=()=>done(r.result);});
const put=(key,value)=>transaction('readwrite',store=>{store.put(value,key);});
function imageAndPending(owner,id,photo,pending){
 // A second tab cannot overwrite a pending upload; its image write is rolled back with the same transaction.
 return transaction('readwrite',store=>{store.add(pending,pKey(owner));store.put(photo,id);});
}
function clearPending(owner,id){
 return transaction('readwrite',store=>{
  const r=store.get(pKey(owner));r.onsuccess=()=>{if(r.result?.packet?.attachment===id)store.delete(pKey(owner));};
 });
}
const forgetProof=(key,photo)=>put(key,{...photo,proof:null});
const validThumb=(r,now=Date.now())=>freshPreviewStamp(r?.updatedAt,now);
const nowThumb=(mine,blob)=>({mine,blob,updatedAt:Date.now()});
function readVisible(owner,thread,rows){
 return transaction('readonly',(s,done)=>{
  const map=new Map();
  for(const [id,mine] of rows){
   const r=s.get(tKey(owner,thread,id));r.onsuccess=()=>{const row=r.result;if(row?.mine===mine&&validThumb(row)&&row.blob instanceof Blob&&row.blob.size<10000)map.set(id,row);};
  }
  done(map);
 });
}
function bitmapFrom(url){
 return new Promise((resolve,reject)=>{
  const image=new Image();
  image.onload=()=>resolve(image);image.onerror=()=>reject(new Error('无法打开这张照片。'));image.src=url;
 });
}
async function boundedJpeg(file){
 if(!file||file.size<12||file.size>15*1024*1024)throw new Error('请选择 15 MB 以内的照片。');
 const head=new Uint8Array(await file.slice(0,12).arrayBuffer());
 const mime=head[0]===255&&head[1]===216?'image/jpeg':
  head[0]===137&&String.fromCharCode(...head.subarray(1,4))==='PNG'?'image/png':
  String.fromCharCode(...head.subarray(0,4))==='RIFF'&&String.fromCharCode(...head.subarray(8,12))==='WEBP'?'image/webp':null;
 if(!mime)throw new Error('请选择 JPG、PNG 或 WebP 照片。');
 const url=URL.createObjectURL(file.slice(0,file.size,mime));
 let image,canvas;
 try{
  image=await bitmapFrom(url);
  const w=image.naturalWidth,h=image.naturalHeight;
  if(!w||!h||w*h>45000000)throw new Error('照片尺寸过大，请缩小后再试。');
  canvas=node('canvas');const ctx=canvas.getContext('2d',{alpha:false});
  if(!ctx)throw new Error('当前浏览器无法转换照片。');
  for(const [side,quality] of [[1600,.82],[1280,.74],[960,.66],[720,.60]]){
   const scale=Math.min(1,side/Math.max(w,h));
   canvas.width=Math.max(1,Math.round(w*scale));canvas.height=Math.max(1,Math.round(h*scale));
   ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);
   ctx.drawImage(image,0,0,canvas.width,canvas.height);
   const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',quality));
   if(blob?.type==='image/jpeg'&&blob.size>0&&blob.size<=MAX_IMAGE)return blob;
  }
  throw new Error('照片压缩后仍太大，请换一张。');
 }finally{if(canvas){canvas.width=1;canvas.height=1;}URL.revokeObjectURL(url);}
}

async function localThumbnail(blob){
 const url=URL.createObjectURL(blob),canvas=node('canvas');
 try{
  const im=await bitmapFrom(url),ctx=canvas.getContext('2d',{alpha:false});
  if(!ctx||!im.naturalWidth||!im.naturalHeight||im.naturalWidth*im.naturalHeight>12000000)return null;
  for(const [side,quality] of [[224,.67],[160,.50],[100,.42],[64,.36]]){
   const scale=Math.min(1,side/Math.max(im.naturalWidth,im.naturalHeight));
   canvas.width=Math.max(1,Math.round(im.naturalWidth*scale));canvas.height=Math.max(1,Math.round(im.naturalHeight*scale));
   ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);
   ctx.drawImage(im,0,0,canvas.width,canvas.height);
   const result=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',quality));
   if(result?.type==='image/jpeg'&&result.size<10000)return result;
  }
  return null;
 }finally{canvas.width=1;canvas.height=1;URL.revokeObjectURL(url);}
}
function imageData(d,thread,attachment,thumbnail){
 const limit=thumbnail?9999:1048576;
 if(d.protocol!==ACCOUNT_FORMAT||d.thread!==thread||d.attachment!==attachment||d.mime!=='image/jpeg'||
    (thumbnail&&d.variant!=='thumb')||typeof d.data!=='string'||d.data.length>Math.ceil(limit*4/3)||
    !/^[A-Za-z0-9_-]+$/.test(d.data)||d.data.length%4===1||
    !Number.isFinite(Date.parse(d.expires_at))||Date.parse(d.expires_at)<=Date.now())throw Error('照片数据不正确或已过期。');
 const bytes=Uint8Array.from(atob(d.data.replace(/-/g,'+').replace(/_/g,'/')),x=>x.charCodeAt(0));
 if(bytes.length<64||bytes.length>limit||bytes[0]!==255||bytes[1]!==216||bytes.at(-2)!==255||bytes.at(-1)!==217)
  throw Error('照片数据不正确。');
 return new Blob([bytes],{type:'image/jpeg'});
}
export function installPhotoChat({form,available,onChange,onSent,visible}){
 const noop={sync(){},reset(){},bubble(){return null;}};
 if(!form||!available||!globalThis.isSecureContext||!globalThis.indexedDB||!crypto.subtle||typeof crypto.randomUUID!=='function')return noop;

 const plus=button('＋');plus.className='dm-photo-plus';plus.hidden=true;
 plus.setAttribute('aria-label','聊天照片');plus.setAttribute('aria-expanded','false');plus.setAttribute('aria-controls','dm-photo-tools');
 const input=node('input');input.type='file';input.accept='image/jpeg,image/png,image/webp';input.hidden=true;
 const menu=node('div');menu.id='dm-photo-tools';menu.className='dm-photo-tools';menu.hidden=true;
 const send=button('相册'),retry=button('重试上张照片'),discard=button('放弃重试');
 const status=node('small');status.className='chat-voice-status dm-photo-status';status.setAttribute('role','status');
 menu.append(send,retry,discard);
 form.querySelector('.chat-voice-actions').append(plus,input);form.append(menu,status);

 const dialog=node('dialog');dialog.className='dm-photo-dialog';dialog.setAttribute('aria-label','聊天照片预览');
 const tools=node('div');tools.className='dm-photo-toolbar';
 const zoom=button('放大'),save=button('保存原图'),close=button('关闭');
 const image=node('img');image.alt='聊天照片';image.draggable=false;
 const frame=node('div');frame.className='dm-photo-preview';frame.append(image);
 const stage=node('div');stage.className='dm-photo-stage';stage.append(frame);
 const progress=node('span','正在加载原图…');progress.className='dm-photo-loading';progress.setAttribute('role','status');progress.hidden=true;
 stage.append(progress);
 const message=node('small');message.className='dm-photo-preview-status';message.setAttribute('role','status');
 tools.append(save,zoom,close);dialog.append(tools,stage,message);document.body.append(dialog);
 let viewerEpoch=0,originalUrl=null,originalName='';
 close.onclick=()=>dialog.close();
 zoom.onclick=()=>{const expanded=dialog.dataset.zoom!=='true';dialog.dataset.zoom=String(expanded);zoom.textContent=expanded?'缩小':'放大';};
 save.onclick=()=>{
  if(!originalUrl)return;
  const a=node('a');a.href=originalUrl;a.download=originalName;document.body.append(a);a.click();a.remove();
 };
 function clearViewer(){
  viewerEpoch++;save.disabled=true;zoom.disabled=true;progress.hidden=true;message.textContent='';
  image.removeAttribute('src');image.hidden=true;
  if(originalUrl){URL.revokeObjectURL(originalUrl);originalUrl=null;}
 }
 async function openOriginal(c,row){
  if(!current(c))return;
  const thumbnail=cache.get(row.id);
  clearViewer();const selectedView=viewerEpoch,thread=c.thread,attachment=row.id;
  dialog.dataset.zoom='false';zoom.textContent='放大';
  if(thumbnail&&validThumb(thumbnail)){image.src=thumbnail.url;image.hidden=false;}progress.hidden=false;
  if(!dialog.open)dialog.showModal();
  try{
   if(!c.owner)await caps(c,true);
   requireCurrent(c);if(!c.owner)throw Error('请先登录。');
   const blob=await loadOriginal(c,row.mine,attachment);
   if(!current(c)||!dialog.open||viewerEpoch!==selectedView)return;
   const url=URL.createObjectURL(blob);
   try{await bitmapFrom(url);}catch(e){URL.revokeObjectURL(url);throw e;}
   if(!current(c)||!dialog.open||viewerEpoch!==selectedView){URL.revokeObjectURL(url);return;}
   originalUrl=url;originalName='潼Chat-照片-'+attachment.slice(0,8)+'.jpg';
   image.src=url;image.hidden=false;save.disabled=false;zoom.disabled=false;
  }catch(err){
   if(current(c)&&dialog.open&&viewerEpoch===selectedView){
    message.textContent=err.status===404?'原图已过期或不存在。':'暂时无法读取原图，请重试。';
   }
  }finally{if(viewerEpoch===selectedView)progress.hidden=true;}
 }
 dialog.addEventListener('close',()=>{if(!dialog.open)clearViewer();});
 dialog.addEventListener('click',e=>{if(e.target===dialog)dialog.close();});

 const sendDialog=node('dialog');sendDialog.className='dm-photo-dialog dm-photo-confirm';
 sendDialog.setAttribute('aria-label','发送前预览照片');
 const heading=node('h2','发送照片'), previewFrame=node('div'), preview=node('img');
 previewFrame.className='dm-photo-preview';preview.alt='待发送的照片';preview.draggable=false;
 previewFrame.append(preview);
 const chooseTools=node('div');chooseTools.className='dm-photo-toolbar';
 const cancelPhoto=button('取消'),chooseAgain=button('重选照片'),confirmPhoto=button('确认发送');
 chooseTools.append(cancelPhoto,chooseAgain,confirmPhoto);
 sendDialog.append(heading,previewFrame,node('p','确认后对方可在多台设备接收，服务器最多暂存 24 小时。'),chooseTools);
 document.body.append(sendDialog);
 let selected=null;
 function clearPreview(){
  const prior=selected;selected=null;preview.removeAttribute('src');
  if(prior)URL.revokeObjectURL(prior.url);
 }
 function closePreview(){clearPreview();if(sendDialog.open)sendDialog.close();}
 cancelPhoto.onclick=closePreview;
 sendDialog.addEventListener('cancel',closePreview);
 sendDialog.addEventListener('close',()=>{if(!sendDialog.open)clearPreview();});


 let ctx=null,flight=false,picking=null;
 const cache=new Map();
 const current=c=>ctx===c&&!c.controller.signal.aborted;
 const requireCurrent=c=>{if(!current(c))throw new Error('会话已切换。');};
 const request=(c,op,args)=>{
  requireCurrent(c);return rpc(op,args,c.controller.signal);
 };
 const account=(c,op,args)=>{requireCurrent(c);return rpc(op,args,c.controller.signal,ACCOUNT_ENDPOINT);};
 function say(c,value){if(current(c))status.textContent=value;}
 function update(){
  plus.hidden=!ctx?.cap?.enabled||!ctx?.allowed;
  if(plus.hidden)setMenu(false);
  send.disabled=!ctx?.cap?.enabled||!ctx.allowed||flight||Boolean(ctx.pending);
  const here=ctx?.pending?.packet?.thread===ctx?.thread&&Boolean(ctx?.pending);
  retry.hidden=discard.hidden=!here;
  retry.disabled=discard.disabled=!here||flight;
 }
 function setMenu(open){menu.hidden=!open;plus.setAttribute('aria-expanded',String(open));}
 plus.onclick=()=>setMenu(menu.hidden);
 function clearCache(){if(dialog.open)dialog.close();for(const row of cache.values())URL.revokeObjectURL(row.url);cache.clear();}
 function reset(){
  ctx?.controller.abort();ctx=null;picking=null;flight=false;input.value='';status.textContent='';
  clearCache();closePreview();setMenu(false);update();
 }
 async function caps(c,force=false){
  if(!force&&Date.now()-c.checked<(c.cap?.enabled?12000:25000))return c.cap;
  c.checked=Date.now();
  let d;
  try{d=await account(c,'capabilities',{});}catch(err){
   if(err.status===401&&current(c)){reset();onChange();}throw err;
  }
  requireCurrent(c);
  const valid=d.version===2&&d.protocol===ACCOUNT_FORMAT&&safeId(d.owner_id)&&typeof d.enabled==='boolean';
  if(!valid){c.cap={enabled:false};update();return c.cap;}
  if(c.owner&&c.owner!==d.owner_id){reset();onChange();throw new Error('登录账号已切换。');}
  c.cap=d;c.owner=d.owner_id;update();return d;
 }
 async function own(c){const cap=await caps(c,true);if(!cap.enabled)throw new Error('聊天照片暂未开放。');return cap.owner_id;}
 function encoding(bytes){
  let str='';
  for(let off=0;off<bytes.length;off+=16384)str+=String.fromCharCode(...bytes.subarray(off,off+16384));
  return btoa(str).replaceAll('+','-').replaceAll('/','_').replace(/=+$/,'');
 }
 function scopeAction(work,errText=''){
  if(!ctx||!ctx.allowed||flight||!visible())return;
  const c=ctx;flight=true;update();
  void work(c).catch(err=>say(c,errText&&(!err.status||err.status>=500)?errText:err.message)).finally(()=>{
   if(current(c)){flight=false;update();}
  });
 }
 function choosePhoto(){
  if(ctx?.allowed&&ctx.cap?.enabled&&!ctx.pending&&!flight&&visible()){
   picking=ctx;input.value='';input.click();
  }
 }
 send.onclick=choosePhoto;
 chooseAgain.onclick=()=>{closePreview();choosePhoto();};
 input.addEventListener('change',()=>{
  const c=picking,file=input.files?.[0];picking=null;input.value='';
  if(!file||!c||!current(c))return;
  scopeAction(async active=>{
   if(active!==c)return;
   say(c,'正在准备预览…');
   const blob=await boundedJpeg(file);requireCurrent(c);
   if(!c.allowed||!visible())return;
   closePreview();
   const url=URL.createObjectURL(blob);
   selected={c,blob,url};preview.src=url;setMenu(false);say(c,'');
   sendDialog.showModal();
  });
 });
 confirmPhoto.onclick=()=>{
  const pick=selected;
  if(!pick||!current(pick.c)||!pick.c.allowed||!visible()||flight)return;
  closePreview();
  scopeAction(async c=>{
   if(c!==pick.c)return;
   const owner=await own(c);
   c.pending=await get(pKey(owner));requireCurrent(c);update();
   if(c.pending)throw new Error('有一张未确认的照片，请先处理它。');
   if(!c.allowed||!visible())throw new Error('请保持当前聊天可见后再发送。');
   say(c,'正在发送照片…');
   const bytes=new Uint8Array(await pick.blob.arrayBuffer());
   let data;
   try{data=encoding(bytes);}finally{bytes.fill(0);}
   requireCurrent(c);
   const packet={thread:c.thread,attachment:crypto.randomUUID(),data};
   await imageAndPending(owner,iKey(owner,c.thread,packet.attachment),{mine:true,blob:pick.blob},{packet});
   requireCurrent(c);c.pending={packet};update();
   if(!c.allowed||!visible())throw new Error('尚未发送，可回到本会话点重试。');
   await sendPending(c,owner);
  });
 };
 async function sendPending(c,owner){
  const pending=await get(pKey(owner));requireCurrent(c);
  if(!pending||pending.packet.thread!==c.thread)throw new Error('本会话没有可重试的照片。');
  let result;
  try{result=await account(c,'send',pending.packet);}
  catch(err){
   if(!err.status||err.status>=500)throw new Error('还没确认是否发送成功，请用“重试上张照片”。');
   throw err;
  }
  const id=pending.packet.attachment;
  if(result.attachment!==id||!['stored','already_anchored'].includes(result.relay_status))throw new Error('还没确认是否发送成功，请用“重试上张照片”。');
  await clearPending(owner,id);
  if(current(c)){c.pending=null;setMenu(false);say(c,'照片已发送。');onSent();}
 }
 retry.onclick=()=>scopeAction(async c=>{const owner=await own(c);await sendPending(c,owner);});
 discard.onclick=()=>scopeAction(async c=>{
  if(!confirm('确定放弃重试？若上一请求已成功，对方仍可能收到照片。'))return;
  const owner=await own(c),pending=await get(pKey(owner));requireCurrent(c);
  if(pending?.packet.thread===c.thread)await clearPending(owner,pending.packet.attachment);
  if(current(c)){c.pending=null;say(c,'已放弃本次重试。');}
 });
 async function visiblePhotos(c){
  const found=await readVisible(c.owner,c.thread,c.rows);requireCurrent(c);
  let changed=false;
  for(const [id,entry] of [...cache]){
   if(!c.rows.has(id)||c.rows.get(id)!==entry.mine||!validThumb(entry)){URL.revokeObjectURL(entry.url);cache.delete(id);changed=true;}
  }
  for(const [id,row] of found){
   if(!cache.has(id)){cache.set(id,{mine:row.mine,url:URL.createObjectURL(row.blob),updatedAt:row.updatedAt});changed=true;}
  }
  if(changed)onChange();
 }
 async function legacyOriginal(c,attachment){
  if(!c.device)return null;
  const key_id=c.device.id,thread=c.thread;
  const args={thread,attachment,key_id},key=iKey(c.owner,thread,attachment);
  const envelope=await request(c,'get',args);requireCurrent(c);
  const clear=await openPhoto(envelope,{thread,attachment,owner:c.owner,device:c.device});requireCurrent(c);
  const stored={mine:false,blob:clear.image,proof:clear.proof};
  await put(key,stored);
  requireCurrent(c);
  try{
   const r=await request(c,'ack',{...args,ack_token:stored.proof});
   if(r.attachment!==attachment)throw badReceipt();
  }catch(err){if(err.status!==404)return stored.blob;}
  await forgetProof(key,stored);
  return stored.blob;
 }
 async function loadOriginal(c,mine,attachment){
  const thread=c.thread,key=iKey(c.owner,thread,attachment);
  const cached=await get(key).catch(()=>null);requireCurrent(c);
  if(cached?.mine===mine&&cached.blob instanceof Blob)return cached.blob;
  let blob;
  try{
   const d=await account(c,'get',{thread,attachment});requireCurrent(c);
   blob=imageData(d,thread,attachment,false);
  }catch(err){
   if(err.status!==404||mine)throw err;
   blob=await legacyOriginal(c,attachment);
   if(!blob)throw err;
  }
  requireCurrent(c);
  await put(key,{mine,blob,proof:null}).catch(()=>{});
  if(current(c)&&!cache.has(attachment)){
   void localThumbnail(blob).then(async preview=>{
    if(!preview||!current(c))return;
    const thumbnail=nowThumb(mine,preview);
    await put(tKey(c.owner,thread,attachment),thumbnail).catch(()=>{});
    if(current(c)&&c.rows.get(attachment)===mine&&!cache.has(attachment)){
     cache.set(attachment,{mine,url:URL.createObjectURL(preview),updatedAt:thumbnail.updatedAt});onChange();
    }
   }).catch(()=>{});
  }
  return blob;
 }
 async function receiveThumbs(c){
  const now=Date.now();
  if(!visible()||!c.owner||now<c.nextAccountReceive)return;
  c.nextAccountReceive=now+2800;
  const work=[...c.rows].reverse().filter(([id])=>!cache.has(id)&&(c.accountAttempted.get(id)||0)<=now).slice(0,6);
  await Promise.allSettled(work.map(async ([attachment,mine])=>{
   const thread=c.thread;
   c.accountAttempted.set(attachment,now+25000);
   const local=await get(iKey(c.owner,thread,attachment)).catch(()=>null);requireCurrent(c);
   let blob;
   if(local?.mine===mine&&local.blob instanceof Blob)blob=await localThumbnail(local.blob);
   else if(c.cap?.enabled){
    try{
     const d=await account(c,'thumb',{thread,attachment});requireCurrent(c);
     blob=imageData(d,thread,attachment,true);
    }catch(err){
     if(err.status===404||err.status===403)c.accountAttempted.set(attachment,Infinity);
     throw err;
    }
   }
   if(!blob)return;
   requireCurrent(c);
   const thumbnail=nowThumb(mine,blob);
   await put(tKey(c.owner,thread,attachment),thumbnail).catch(()=>{});
   requireCurrent(c);
   if(c.rows.get(attachment)===mine&&!cache.has(attachment)){
    cache.set(attachment,{mine,url:URL.createObjectURL(blob),updatedAt:thumbnail.updatedAt});
   }
  }));
  requireCurrent(c);if(work.length)onChange();
 }
 const badReceipt=()=>new Error('收图确认格式不正确。');
 function sync(t,rows){
  if(!safeId(t?.id)||!visible())return;
  void sweepChatThumbs({known:!!database});
  if(ctx?.thread!==t.id){reset();ctx={thread:t.id,controller:new AbortController(),rows:new Map(),allowed:false,cap:null,owner:null,device:null,pending:null,checked:0,nextAccountReceive:0,accountAttempted:new Map(),busy:false};}
  const c=ctx;c.allowed=t.can_send===true;if(!c.allowed&&selected?.c===c)closePreview();
  c.rows=new Map(rows.filter(validRow).map(m=>[m.id,m.mine]));
  for(const id of c.accountAttempted.keys())if(!c.rows.has(id))c.accountAttempted.delete(id);update();
  if(c.busy)return;
  c.busy=true;
  void (async()=>{
   try{
    const d=await caps(c);if(!safeId(d?.owner_id))return;
    c.device=await get(dKey(c.owner));requireCurrent(c);
    c.pending=await get(pKey(c.owner));requireCurrent(c);
    update();await visiblePhotos(c);
    if(!flight)await receiveThumbs(c);
   }catch(err){if(current(c)&&err.status===401){reset();onChange();}}
   finally{c.busy=false;}
  })();
 }
 function bubble(row){
  if(!ctx||!validRow(row)||ctx.rows.get(row.id)!==row.mine)return null;
  const photo=cache.get(row.id);
  const b=button('');b.className='dm-chat-photo';b.setAttribute('aria-label','查看聊天照片');
  if(photo?.mine===row.mine&&validThumb(photo)){
   const thumbnail=node('img');thumbnail.src=photo.url;thumbnail.alt='聊天照片缩略图';thumbnail.loading='lazy';thumbnail.draggable=false;
   b.append(thumbnail);
  }else{b.textContent='[照片] 查看';b.classList.add('dm-photo-empty');}
  b.onclick=()=>{const c=ctx;if(c&&c.rows.get(row.id)===row.mine)void openOriginal(c,row);};
  return b;
 }
 const prune=()=>{
  void sweepChatThumbs({known:!!database});
  let changed=false;
  for(const [id,entry] of cache)if(!validThumb(entry)){URL.revokeObjectURL(entry.url);cache.delete(id);changed=true;}
  if(changed)onChange();
 };
 prune();window.addEventListener('pageshow',prune);window.addEventListener('focus',prune);
 window.setInterval(prune,60_000);
 return {sync,reset,bubble};
}

