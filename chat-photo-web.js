import {FORMAT,MAX_IMAGE,safeId,makePhotoDevice,sealPhoto,openPhoto} from './chat-photo-wire.js?v=1';

const DB='tongchat-web-photos-v1', ENDPOINT='/api/direct-messages?photo_relay=1';
const ACCOUNT_ENDPOINT='/api/direct-messages?photo_relay=2',ACCOUNT_FORMAT='account-private-jpeg-v2';
const dKey=owner=>'device:'+owner, pKey=owner=>'pending:'+owner;
const iKey=(owner,thread,id)=>'image:'+owner+':'+thread+':'+id;
const node=(tag,text='')=>{const n=document.createElement(tag);n.textContent=text;return n;};
function button(text){const b=node('button',text);b.type='button';return b;}
const validRow=row=>safeId(row?.id)&&row.body==='[照片]'&&typeof row.mine==='boolean';

async function rpc(action,args,signal,endpoint=ENDPOINT){
 let res;
 try{
  res=await fetch(endpoint,{method:'POST',cache:'no-store',credentials:'same-origin',redirect:'error',
   headers:{'Content-Type':'application/json'},body:JSON.stringify({action,args}),signal});
 }catch(e){if(signal?.aborted)throw e;throw new Error('网络暂不可用，请稍后再试。');}
 const data=await res.json().catch(()=>null);
 if(!res.ok||data?.status!=='ok'){
  const err=new Error(({login:'登录已失效，请重新登录。',key_missing:'对方还没设置收图设备。',
   key_changed:'对方换了收图设备。请放弃这次重试，再选照片。',limited:'操作太频繁，请稍后再试。',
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
function useDevice(owner,fresh){
 return transaction('readwrite',(store,done)=>{
  const r=store.get(dKey(owner));
  r.onsuccess=()=>{if(r.result){done(r.result);return;}store.add(fresh,dKey(owner));done(fresh);};
 });
}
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
function readVisible(owner,thread,rows){
 return transaction('readonly',(s,done)=>{
  const map=new Map();
  for(const [id,mine] of rows){
   const r=s.get(iKey(owner,thread,id));r.onsuccess=()=>{const row=r.result;if(row?.mine===mine&&row.blob instanceof Blob)map.set(id,row);};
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

export function installPhotoChat({form,available,onChange,onSent,visible}){
 const noop={sync(){},reset(){},bubble(){return null;}};
 if(!form||!available||!globalThis.isSecureContext||!globalThis.indexedDB||!crypto.subtle||typeof crypto.randomUUID!=='function')return noop;

 const plus=button('＋');plus.className='dm-photo-plus';plus.hidden=true;
 plus.setAttribute('aria-label','聊天照片');plus.setAttribute('aria-expanded','false');plus.setAttribute('aria-controls','dm-photo-tools');
 const input=node('input');input.type='file';input.accept='image/jpeg,image/png,image/webp';input.hidden=true;
 const menu=node('div');menu.id='dm-photo-tools';menu.className='dm-photo-tools';menu.hidden=true;
 const send=button('相册发图'),enable=button('设为收图设备'),retry=button('重试上张照片'),discard=button('放弃重试');
 const status=node('small');status.className='chat-voice-status dm-photo-status';status.setAttribute('role','status');
 menu.append(send,enable,retry,discard);
 form.querySelector('.chat-voice-actions').append(plus,input);form.append(menu,status);

 const dialog=node('dialog');dialog.className='dm-photo-dialog';dialog.setAttribute('aria-label','聊天照片预览');
 const tools=node('div');tools.className='dm-photo-toolbar';
 const zoom=button('放大'),close=button('关闭');
 const image=node('img');image.alt='聊天照片';image.draggable=false;
 const frame=node('div');frame.className='dm-photo-preview';frame.append(image);
 tools.append(zoom,close);dialog.append(tools,frame);document.body.append(dialog);
 close.onclick=()=>dialog.close();
 zoom.onclick=()=>{const expanded=dialog.dataset.zoom!=='true';dialog.dataset.zoom=String(expanded);zoom.textContent=expanded?'缩小':'放大';};
 function open(url){
  dialog.dataset.zoom='false';zoom.textContent='放大';image.src=url;
  if(!dialog.open)dialog.showModal();
 }
 dialog.addEventListener('close',()=>{image.removeAttribute('src');});
 dialog.addEventListener('click',e=>{if(e.target===dialog)dialog.close();});

 let ctx=null,flight=false,picking=null;
 const cache=new Map();
 const current=c=>ctx===c&&!c.controller.signal.aborted;
 const requireCurrent=c=>{if(!current(c))throw new Error('会话已切换。');};
 const request=(c,op,args)=>{
  requireCurrent(c);return rpc(op,args,c.controller.signal);
 };
 function say(c,value){if(current(c))status.textContent=value;}
 function update(){
  plus.hidden=!ctx?.cap?.enabled||!ctx?.allowed;
  if(plus.hidden)setMenu(false);
  send.disabled=!ctx?.cap?.enabled||!ctx.allowed||flight||Boolean(ctx.pending);
  enable.disabled=!ctx?.cap?.enabled||!ctx.allowed||flight||Boolean(ctx.device&&ctx.cap.active_key_id===ctx.device.id);
  enable.textContent=ctx?.device&&ctx.cap?.active_key_id===ctx.device.id?'本浏览器接收新照片':'设为收图设备';
  const here=ctx?.pending?.packet?.thread===ctx?.thread&&Boolean(ctx?.pending);
  retry.hidden=discard.hidden=!here;
  retry.disabled=discard.disabled=!here||flight;
 }
 function setMenu(open){menu.hidden=!open;plus.setAttribute('aria-expanded',String(open));}
 plus.onclick=()=>setMenu(menu.hidden);
 function clearCache(){if(dialog.open)dialog.close();for(const row of cache.values())URL.revokeObjectURL(row.url);cache.clear();}
 function reset(){
  ctx?.controller.abort();ctx=null;picking=null;flight=false;input.value='';status.textContent='';
  clearCache();setMenu(false);update();
 }
 async function caps(c,force=false){
  if(!force&&Date.now()-c.checked<(c.cap?.enabled?12000:25000))return c.cap;
  c.checked=Date.now();
  let d;
  try{d=await request(c,'capabilities',{});}catch(err){
   if(err.status===401&&current(c)){reset();onChange();}throw err;
  }
  requireCurrent(c);
  const valid=d.enabled===true&&d.version===1&&d.protocol===FORMAT&&safeId(d.owner_id)&&
    (d.active_key_id===null||safeId(d.active_key_id));
  if(!valid){
   c.cap={enabled:false};update();return c.cap;
  }
  if(c.owner&&c.owner!==d.owner_id){reset();onChange();throw new Error('登录账号已切换。');}
  c.cap=d;c.owner=d.owner_id;update();return d;
 }
 async function own(c){const cap=await caps(c,true);if(!cap.enabled)throw new Error('聊天照片暂未开放。');return cap.owner_id;}
 function scopeAction(work,errText=''){
  if(!ctx||!ctx.allowed||flight||!visible())return;
  const c=ctx;flight=true;update();
  void work(c).catch(err=>say(c,errText&&(!err.status||err.status>=500)?errText:err.message)).finally(()=>{
   if(current(c)){flight=false;update();}
  });
 }
 send.onclick=()=>{
  if(ctx?.allowed&&!flight&&visible()){
   picking=ctx;input.value='';input.click();
  }
 };
 input.addEventListener('change',()=>{
  const c=picking,file=input.files?.[0];picking=null;input.value='';
  if(!file||!c||!current(c))return;
  scopeAction(async active=>{
   if(active!==c)return;
   const owner=await own(c);
   c.pending=await get(pKey(owner));requireCurrent(c);update();
   if(c.pending)throw new Error('有一张未确认的照片，请先处理它。');
   say(c,'正在压缩并加密照片…');
   const photo=await boundedJpeg(file);requireCurrent(c);
   if(!visible())throw new Error('请保持当前聊天可见后再发送。');
   const keys=await request(c,'key_lookup',{thread:c.thread});requireCurrent(c);
   if(keys.sender_id!==owner)throw new Error('登录账号已切换。');
   const id=crypto.randomUUID(), clear=new Uint8Array(await photo.arrayBuffer());
   let packet;
   try{packet=await sealPhoto({thread:c.thread,attachment:id,sender:owner,recipient:keys.recipient_id,id:keys.recipient_key_id,spki:keys.recipient_spki},clear);}
   finally{clear.fill(0);}
   requireCurrent(c);
   await imageAndPending(owner,iKey(owner,c.thread,id),{mine:true,blob:photo},{packet});
   requireCurrent(c);c.pending={packet};update();
   if(!visible())throw new Error('尚未发送，可回到本会话点重试。');
   await sendPending(c,owner);
  });
 });
 async function sendPending(c,owner){
  const pending=await get(pKey(owner));requireCurrent(c);
  if(!pending||pending.packet.thread!==c.thread)throw new Error('本会话没有可重试的照片。');
  let result;
  try{result=await request(c,'send',pending.packet);}
  catch(err){
   if(!err.status||err.status>=500)throw new Error('还没确认是否发送成功，请用“重试上张照片”。');
   throw err;
  }
  const id=pending.packet.attachment;
  if(result.attachment!==id||!['queued','already_anchored'].includes(result.relay_status))throw new Error('还没确认是否发送成功，请用“重试上张照片”。');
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
 enable.onclick=()=>scopeAction(async c=>{
  const owner=await own(c);
  if(!confirm('把本浏览器设为接收新照片的设备？如果之前用 App 或其他浏览器收图，之后的新照片会改到这里接收。之前的照片不会搬过来。'))return;
  const old=await get(dKey(owner));requireCurrent(c);
  const device=old||await useDevice(owner,await makePhotoDevice());requireCurrent(c);
  const r=await request(c,'key_register',{owner_id:owner,key_id:device.id,spki:device.spki});
  if(r.owner_id!==owner||r.key_id!==device.id)throw new Error('没能确认接收设备。');
  requireCurrent(c);c.device=device;c.cap.active_key_id=device.id;c.nextReceive=0;
  say(c,'本浏览器现在接收新照片。');update();
 });
 async function visiblePhotos(c){
  const found=await readVisible(c.owner,c.thread,c.rows);requireCurrent(c);
  let changed=false;
  for(const [id,entry] of [...cache]){
   const row=found.get(id);
   if(!row||row.mine!==entry.mine){URL.revokeObjectURL(entry.url);cache.delete(id);changed=true;}
  }
  for(const [id,row] of found){
   if(!cache.has(id)){cache.set(id,{mine:row.mine,url:URL.createObjectURL(row.blob)});changed=true;}
  }
  if(changed)onChange();
 }
 async function receive(c){
  if(!c.device||Date.now()<c.nextReceive||!c.allowed||!visible())return;
  c.nextReceive=Date.now()+5500;
  const key_id=c.device.id,thread=c.thread;
  const queue=await request(c,'list',{thread,key_id});requireCurrent(c);
  if(!Array.isArray(queue.items)||queue.items.length>8)return;
  const row=queue.items.find(item=>safeId(item?.attachment)&&(c.snooze.get(item.attachment)||0)<=Date.now());
  if(!row)return;
  const attachment=row.attachment,args={thread,attachment,key_id}, key=iKey(c.owner,thread,attachment);
  try{
   let stored=await get(key);requireCurrent(c);
   if(stored?.mine!==false||!(stored.blob instanceof Blob)){
    const envelope=await request(c,'get',args);requireCurrent(c);
    const clear=await openPhoto(envelope,{thread,attachment,owner:c.owner,device:c.device});requireCurrent(c);
    stored={mine:false,blob:clear.image,proof:clear.proof};
    await put(key,stored); // ACK is strictly after successful IDB transaction completion.
   }
   requireCurrent(c);
   if(stored.proof){
    try{
     const r=await request(c,'ack',{...args,ack_token:stored.proof});
     if(r.attachment!==attachment)throw badReceipt();
    }catch(err){if(err.status!==404)throw err;}
    await forgetProof(key,stored);
   }
  }catch(err){if(current(c))c.snooze.set(attachment,Date.now()+25000);}
 }
 async function receiveFromAccount(c){
  const now=Date.now();
  if(!c.allowed||!visible()||now<c.nextAccountReceive)return;
  c.nextAccountReceive=now+5500;
  const accountRpc=(action,args)=>rpc(action,args,c.controller.signal,ACCOUNT_ENDPOINT);
  if(now>=c.accountCapUntil){
   c.accountCapUntil=now+25000;
   try{
    const d=await accountRpc('capabilities',{});
    requireCurrent(c);
    c.accountRelay=d.enabled===true&&d.version===2&&d.protocol===ACCOUNT_FORMAT;
   }catch(err){if(err.status===401)throw err;c.accountRelay=false;}
  }
  if(!c.accountRelay)return;
  const next=[...c.rows].find(([id])=>!cache.has(id)&&(c.accountAttempted.get(id)||0)<=now);
  if(!next)return;
  const [attachment,mine]=next,thread=c.thread;
  c.accountAttempted.set(attachment,now+35000);
  try{
   const d=await accountRpc('get',{thread,attachment});requireCurrent(c);
   if(d.protocol!==ACCOUNT_FORMAT||d.thread!==thread||d.attachment!==attachment||d.mime!=='image/jpeg'||
      typeof d.data!=='string'||d.data.length>1398102||!/^[A-Za-z0-9_-]+$/.test(d.data)||d.data.length%4===1||
      !Number.isFinite(Date.parse(d.expires_at))||Date.parse(d.expires_at)<=Date.now())return;
   const bytes=Uint8Array.from(atob(d.data.replace(/-/g,'+').replace(/_/g,'/')),x=>x.charCodeAt(0));
   if(bytes.length<4||bytes.length>1048576||bytes[0]!==255||bytes[1]!==216||bytes.at(-2)!==255||bytes.at(-1)!==217)return;
   requireCurrent(c);
   await put(iKey(c.owner,thread,attachment),{mine,blob:new Blob([bytes],{type:'image/jpeg'}),proof:null});
  }catch(err){
   if(err.status===401)throw err;
   if(err.status===404||err.status===403)c.accountAttempted.set(attachment,Infinity);
  }
 }
 const badReceipt=()=>new Error('收图确认格式不正确。');
 function sync(t,rows){
  if(!safeId(t?.id)||!visible())return;
  if(ctx?.thread!==t.id){reset();ctx={thread:t.id,controller:new AbortController(),rows:new Map(),allowed:false,cap:null,owner:null,device:null,pending:null,snooze:new Map(),checked:0,nextReceive:0,nextAccountReceive:0,accountCapUntil:0,accountRelay:false,accountAttempted:new Map(),busy:false};}
  const c=ctx;c.allowed=t.can_send===true;
  c.rows=new Map(rows.filter(validRow).map(m=>[m.id,m.mine]));
  for(const id of c.accountAttempted.keys())if(!c.rows.has(id))c.accountAttempted.delete(id);update();
  if(c.busy)return;
  c.busy=true;
  void (async()=>{
   try{
    const d=await caps(c);if(!d?.enabled)return;
    c.device=await get(dKey(c.owner));requireCurrent(c);
    c.pending=await get(pKey(c.owner));requireCurrent(c);
    update();await visiblePhotos(c);
    if(!flight){await receive(c);requireCurrent(c);await receiveFromAccount(c);requireCurrent(c);await visiblePhotos(c);}
   }catch(err){if(current(c)&&err.status===401){reset();onChange();}}
   finally{c.busy=false;}
  })();
 }
 function bubble(row){
  if(!ctx||!validRow(row)||ctx.rows.get(row.id)!==row.mine)return null;
  const photo=cache.get(row.id);if(!photo||photo.mine!==row.mine)return null;
  const b=button('');b.className='dm-chat-photo';b.setAttribute('aria-label','放大查看聊天照片');
  const thumbnail=node('img');thumbnail.src=photo.url;thumbnail.alt='聊天照片';thumbnail.loading='lazy';thumbnail.draggable=false;
  b.append(thumbnail);b.onclick=()=>open(photo.url);return b;
 }
 return {sync,reset,bubble};
}

