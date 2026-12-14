import {uuid,icon} from '/travel-card.js?v=1';
const $=id=>document.getElementById(id);
const content=$('content'),status=$('status'),dialog=$('dialog'),form=$('form'),body=$('dialog-body'),actions=$('dialog-actions'),error=$('error');
const prefix='bowen:travel:v1:',TTL=48*60*60*1000;
const roles={owner:'创建者',editor:'可编辑',viewer:'仅查看'};
const flags={missing:'找不到这个行程，或你没有查看权限。',denied:'你没有权限执行此操作。',invalid:'请检查输入的内容。',conflict:'这项安排已由其他人修改，请刷新后重试。',limited:'已超出操作限制，请稍后再试。',login:'请先登录潼Chat。'};
const dateRx=/^\d{4}-\d{2}-\d{2}$/;
const handleRx=/^[a-z0-9_]{3,32}$/;
let actor=null,model=null,live=false,activeDay='',epoch=0,accountEpoch=0,dialogEpoch=0,submitAction=null,menu=null,timer;
const el=(tag,txt='',cls='')=>{const n=document.createElement(tag);n.textContent=txt;if(cls)n.className=cls;return n;};
const holder=(cls,...nodes)=>{const n=el('div','',cls);n.append(...nodes);return n;};
function button(label,fn,cls='',symbol){
 const n=el('button','','btn '+cls);n.type='button';if(symbol)n.append(icon(symbol));n.append(label);
 if(fn)n.addEventListener('click',fn);return n;
}
function field(label,...nodes){const n=el('label',label,'field');n.append(...nodes);return n;}
function input(type,value='',max){const i=el('input');i.type=type;i.value=value;if(max)i.maxLength=max;return i;}
function select(rows,value,size=1){const s=el('select');for(const [key,text] of rows){const o=el('option',text);o.value=key;s.append(o);}s.value=value;if(size>1)s.size=size;return s;}
function tripId(){const x=new URLSearchParams(location.search).get('trip');return uuid(x)?x.toLowerCase():null;}
const shareToken=()=>/^#share=([A-Za-z0-9_-]{32})$/.exec(location.hash)?.[1]??null;
const publicView=()=>location.hash.startsWith('#share=');
function navigate(id,{assistEdit=false}={}){
 const query=new URLSearchParams();
 if(id)query.set('trip',id);
 if(assistEdit)query.set('assist','edit');
 history.pushState(null,'','/travel.html'+(query.size?'?'+query:''));
 activeDay='';void refresh({checkAccount:assistEdit});
}
function validSummary(x){return x&&uuid(x.id)&&typeof x.title==='string'&&dateRx.test(x.start)&&dateRx.test(x.end)&&Object.hasOwn(roles,x.role);}
function validResult(key,data){return key==='list'?Array.isArray(data?.items)&&data.items.every(validSummary):validSummary(data)&&data.id===key&&Array.isArray(data.events);}
function readCached(key){
 if(!actor)return null;
 try{
  const k=prefix+actor+':'+key, row=JSON.parse(localStorage.getItem(k));
  if(!row||!(row.until>Date.now())||row.until>Date.now()+TTL||!validResult(key,row.data)){if(row)localStorage.removeItem(k);return null;}
  return row.data;
 }catch{return null;}
}
function drop(key){if(actor)try{localStorage.removeItem(prefix+actor+':'+key);}catch{}}
function purge(){
 let next=Infinity;
 try{
  for(const k of Object.keys(localStorage)){
   if(!k.startsWith(prefix))continue;
   try{const row=JSON.parse(localStorage.getItem(k));
    if(!row||!Number.isFinite(row.until)||row.until<=Date.now())localStorage.removeItem(k);
    else next=Math.min(next,row.until);
   }catch{localStorage.removeItem(k);}
  }
 }catch{}
 clearTimeout(timer);
 if(Number.isFinite(next))timer=setTimeout(()=>{purge();if(!live&&model&&!readCached(tripId()??'list')){model=null;draw();say('本机缓存已过期，请联网后重试。');}},Math.max(next-Date.now()+5,20));
}
function remember(key,data){
 if(!actor)return;
 try{localStorage.setItem(prefix+actor+':'+key,JSON.stringify({until:Date.now()+TTL,data}));}catch{}
 purge();
}
function reconcile(list){
 const allowed=new Set(list.items.map(row=>row.id));
 try{for(const key of Object.keys(localStorage)){
   if(!key.startsWith(prefix+actor+':'))continue;
   const id=key.slice((prefix+actor+':').length);
   if(uuid(id)&&!allowed.has(id))drop(id);
 }}catch{}
}
function say(text){status.textContent=text;}
class RequestError extends Error{constructor(code,message){super(message??({quota:'此链接的保存名额已满。',sharer_insufficient:'分享者的潼币不足，未保存，也未扣费。',reward_capacity:'本次奖励暂时无法入账，未保存、未扣费，请稍后重试。'}[code])??flags[code]??'暂时无法连接，请稍后再试。');this.code=code;}}
async function json(path,parameters){
 const response=await fetch(path,{credentials:'same-origin',cache:'no-store',signal:AbortSignal.timeout(12000),...(parameters?{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify(parameters)}:{})});
 if(response.status===401)throw new RequestError('login');
 if(response.status===403)throw new RequestError('denied');
 if(response.status===404)throw new RequestError('missing');
 if(!response.ok)throw new RequestError('network');
 return response.json();
}
async function operation(op,p={}){
 const data=await json('/api/cloud-session',{action:'travel',args:{op,p}});
 if(data?.status!=='ok')throw new RequestError(data?.status??'network');
 return data;
}

const uploadLimit=20*1024*1024,imageLimit=400*1024;
let disposePhotoEditor=()=>{},photoViews=[];
function releasePhotoViews(){for(const dispose of photoViews)dispose();photoViews=[];}
function photoRequest(trip,event){
 if(!uuid(trip.id)||!uuid(event?.id)||!uuid(event?.photo_id))return null;
 const fields={event:event.id,photo_id:event.photo_id};
 if(publicView()){
  const token=shareToken();
  return token&&trip.publicKey===token?{action:'travel_photo_public',args:{token,...fields}}:null;
 }
 return {action:'travel_photo',args:{id:trip.id,...fields}};
}
function lazyPhoto(trip,event,alt,{timeline=true}={}){
 const request=photoRequest(trip,event);if(!request)return null;
 const node=holder('lazy-photo');
 const state=el('p','图片加载中…','photo-hint');node.append(state);
 let ev,src='',disposed=false;
 function dispose(){disposed=true;ev?.disconnect();if(src){URL.revokeObjectURL(src);src='';}}
 if(timeline)photoViews.push(dispose);
 const fail=()=>{if(disposed)return;state.textContent='图片暂时无法加载。';node.replaceChildren(state);};
 async function load(){
  try{
   const value=await json('/api/cloud-session',request);
   if(disposed||!node.isConnected)return;
   const b64=value?.image_b64;
   if(value?.status!=='ok'||value.mime!=='image/jpeg'||typeof b64!=='string'||b64.length>1500000||!b64.length||!/^[A-Za-z0-9+/]+={0,2}$/.test(b64))throw Error();
   const bytes=Uint8Array.from(atob(b64),c=>c.charCodeAt(0));
   src=URL.createObjectURL(new Blob([bytes],{type:'image/jpeg'}));
   node.replaceChildren(travelImage(src,alt,fail));
  }catch{fail();}
 }
 if(typeof IntersectionObserver==='function'){
  ev=new IntersectionObserver(entries=>{if(entries.some(item=>item.isIntersecting)){ev.disconnect();void load();}},{rootMargin:'140px'});
  ev.observe(node);
 }else{queueMicrotask(()=>{if(!disposed&&node.isConnected)void load();});}
 node.disposePhoto=dispose;
 return node;
}
function travelImage(src,alt,onError){
 const output=el('img','','travel-photo');
 output.alt=alt;output.decoding='async';output.loading='lazy';output.referrerPolicy='no-referrer';
 output.addEventListener('error',onError??(()=>output.remove()),{once:true});output.src=src;
 return output;
}
async function makePhoto(file){
 if(!/^image\/(?:jpeg|png|webp|heic|heif)$/.test(file.type)&&!/\.(?:jpe?g|png|webp|heic|heif)$/i.test(file.name))throw Error('请选择 JPG、PNG、WebP 或手机照片。');
 if(file.size>uploadLimit)throw Error('请选择 20 MB 以内的图片。');
 let bmp;
 try{bmp=await createImageBitmap(file);}catch{throw Error('这张图片无法读取，请换一张，或先转成 JPG。');}
 try{
  const canvas=document.createElement('canvas');
  for(const limit of [1200,1000,800,600]){
   const scale=Math.min(1,limit/Math.max(bmp.width,bmp.height));
   canvas.width=Math.max(1,Math.round(bmp.width*scale));canvas.height=Math.max(1,Math.round(bmp.height*scale));
   const ctx=canvas.getContext('2d',{alpha:false});
   if(!ctx)throw Error('这个浏览器暂时无法处理图片。');
   ctx.fillStyle='#ffffff';ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bmp,0,0,canvas.width,canvas.height);
   const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',.82));
   if(blob?.size<=imageLimit)return blob;
  }
  throw Error('图片压缩后仍然过大，请换一张。');
 }finally{bmp.close();}
}
function encodedPhoto(blob){
 return new Promise((resolve,reject)=>{
  const reader=new FileReader();reader.onload=()=>resolve(String(reader.result).split(',',2)[1]);reader.onerror=()=>reject(Error('图片读取失败，请重试。'));reader.readAsDataURL(blob);
 });
}
function photoEditor(trip,event){
 const file=el('input');file.type='file';file.accept='image/jpeg,image/png,image/webp,image/heic,image/heif,.heic,.heif';
 const preview=holder('photo-preview'),hint=el('p','图片会随行程分享，请勿添加隐私照片。','photo-hint');
 const feedback=el('p','','photo-feedback');feedback.setAttribute('role','status');
 const original=photoRequest(trip,event);
 let originalNode;
 let selected,removed=false,previewSource='',busy=false,closed=false,revision=0;
 const area=holder('photo-field',field('图片（可选）',file),hint,preview,feedback);
 const remove=button('移除图片',()=>{
  revision++;busy=false;selected=undefined;removed=true;file.value='';feedback.textContent='';draw();
 },'danger');
 function draw(){
  if(previewSource)URL.revokeObjectURL(previewSource);previewSource='';
  originalNode?.disposePhoto();originalNode=null;
  let image=null;
  if(selected){previewSource=URL.createObjectURL(selected);image=travelImage(previewSource,'安排图片预览',()=>{if(!closed)feedback.textContent='预览暂时不可用。';});}
  else if(!removed&&original){originalNode=lazyPhoto(trip,event,'原有安排图片',{timeline:false});image=originalNode;}
  preview.replaceChildren();
  if(image)preview.append(image,holder('actions',remove));
  preview.hidden=!image;
 }
 file.addEventListener('change',async()=>{
  const first=file.files?.[0];if(!first)return;
  const ticket=++revision;busy=true;feedback.textContent='正在处理图片…';
  try{
   const blob=await makePhoto(first);
   if(ticket!==revision||closed)return;
   selected=blob;removed=false;feedback.textContent='';draw();
  }catch(ex){if(ticket===revision&&!closed)feedback.textContent=ex.message||'无法读取这张图片。';}
  finally{if(ticket===revision&&!closed){busy=false;file.value='';}}
 });
 draw();
 return {area,async change(){
  if(busy)throw Error('图片仍在处理，请稍候再保存。');
  if(selected)return {mode:'upload',data:await encodedPhoto(selected)};
  return removed&&original?{mode:'remove'}:null;
 },dispose(){closed=true;revision++;originalNode?.disposePhoto();if(previewSource)URL.revokeObjectURL(previewSource);}};
}

function blocked(){
 accountEpoch++;epoch++;actor=null;model=null;live=false;dialog.close();closeMenu();draw();say('');
 const id=tripId();$('login-link').href='/account.html?return=travel'+(id?'&trip='+id:'');$('login').hidden=false;
}
let accountLoading=null;
async function identify(){
 const serial=accountEpoch;
 accountLoading??=json('/api/cloud-session',{action:'travel_identity',args:{}}).finally(()=>{accountLoading=null;});
 const response=await accountLoading;
 if(accountEpoch!==serial)return false;
 if(!uuid(response?.id))throw new RequestError('network');
 if(actor&&actor!==response.id){model=null;live=false;dialog.close();closeMenu();draw();}
 actor=response.id;
 return true;
}
async function refresh({preserve=false,checkAccount=false}={}){
 if(publicView())return publicRefresh();
 const serial=++epoch,id=tripId(),key=id??'list';
 closeMenu();$('login').hidden=true;
 if(!preserve){model=null;live=false;draw();}
 say('正在加载行程…');purge();
 try{
  if((!actor||checkAccount)&&!await identify())return;
  if(serial!==epoch)return;
  const cached=readCached(key);
  if(cached&&!preserve){model=cached;draw();say('正在刷新 · 当前显示本机缓存');}
  const data=await operation(id?'get':'list',id?{id}:{});
  if(serial!==epoch)return;
  if(!validResult(key,data))throw new RequestError('network');
  if(!id)reconcile(data);
  remember(key,data);model=data;live=true;draw();say('');
  openAssistantEdit();
 }catch(ex){
  if(serial!==epoch)return;
  if(ex.code==='login'){drop(key);blocked();return;}
  if(ex.code==='missing'||ex.code==='denied'){drop(key);if(id)drop('list');model=null;live=false;draw();}
  if(!model&&id&&(ex.code==='missing'||ex.code==='denied')){
   try{
    const offer=await operation('preview_friend',{id});
    if(serial!==epoch)return;
    if(offer.id===id&&typeof offer.title==='string'){
     content.replaceChildren(hero(offer.title,range(offer.start,offer.end)+' · 好友分享',
      button('保存到我的旅行',()=>saveFriend(offer),'primary'),button('返回我的旅行',()=>navigate(null))));
     say('此行程尚未保存。');return;
    }
   }catch{if(serial!==epoch)return;}
  }
  if(!model){
   content.replaceChildren(holder('panel',el('p',ex.message||flags.missing),holder('actions',button('重试',()=>void refresh({checkAccount:true})),...(id?[button('返回我的旅行',()=>navigate(null))]:[]))));
   say('');
  }else{live=false;draw();say('暂未同步 · 当前显示本机缓存');}
 }
}
function hero(title,caption,...buttons){
 const h=holder('hero',holder('',el('div','潼Chat · 旅行行程','eyebrow'),el('h1',title),el('p',caption)));
 if(buttons.length)h.append(holder('actions',...buttons));return h;
}
const range=(a,b)=>a===b?a:a+' 至 '+b;
function draw(){
 if(!model||!(tripId()||publicView()))releasePhotoViews();
 if(!model){content.replaceChildren();return;}
 if(tripId()||publicView()){drawTrip();return;}
 const add=button('新建行程',createTrip,'primary','plus'),join=button('输入邀请码',joinTrip,'','code');
 add.disabled=join.disabled=!live;
 const generate=button('一键生成行程',openAIGenerator);generate.disabled=!live;
 const header=hero('和好友一起出发','把每天的安排、地点和备注放到一条时间线上。',join,generate,add);
 const list=holder('trips');
 for(const trip of model.items){
  const view=button('查看行程 ›',()=>navigate(trip.id),'primary');
  const controls=holder('actions',view);
  const card=el('article','','trip-card');card.append(holder('',el('h3',trip.title),el('p',range(trip.start,trip.end)+' · '+roles[trip.role])),controls);
  if(live&&trip.role==='owner'){
   controls.prepend(button('分享',()=>shareTrip(trip),'','share'));
   const more=button('⋯',()=>openMenu(trip,more),'icon');
   more.setAttribute('aria-label','行程操作：'+trip.title);more.setAttribute('aria-haspopup','true');controls.append(more);
   card.addEventListener('contextmenu',e=>{e.preventDefault();openMenu(trip,more,e.clientX,e.clientY);});
   let clock,ox,oy;
   const cancel=()=>clearTimeout(clock);
   card.addEventListener('pointerdown',e=>{
    if(e.pointerType!=='touch'||e.target.closest('button,a'))return;
    ox=e.clientX;oy=e.clientY;clock=setTimeout(()=>openMenu(trip,more,ox,oy),500);
   });
   card.addEventListener('pointermove',e=>{if(Math.hypot(e.clientX-ox,e.clientY-oy)>10)cancel();});
   for(const event of ['pointerup','pointercancel','pointerleave'])card.addEventListener(event,cancel);
  }
  list.append(card);
 }
 if(!list.childElementCount)list.append(holder('panel',el('strong','还没有行程'),el('p','新建一个行程，或输入好友的邀请码。')));
 content.replaceChildren(header,holder('bar',el('h2','我的旅行')),list);
}
function localDate(){const d=new Date();return [d.getFullYear(),pad(d.getMonth()+1),pad(d.getDate())].join('-');}
function days(trip){
 const a=Date.parse(trip.start),b=Date.parse(trip.end),all=[];
 for(let n=a;Number.isFinite(n)&&n<=b&&all.length<90;n+=86400000)all.push(new Date(n).toISOString().slice(0,10));return all;
}
const pad=n=>String(n).padStart(2,'0');
const labelDate=day=>Number(day.slice(5,7))+'月'+Number(day.slice(8,10))+'日';
function mapProvider(text){
 if(typeof text!=='string'||text.length>2048||!/^https:\/\//i.test(text)||/[\s\\]/u.test(text))return null;
 const host=/^https:\/\/([^/]+)(?:\/.*)?$/iu.exec(text)?.[1]?.toLowerCase();
 if(!host)return null;
 try{
  const url=new URL(text),name=host===url.hostname&&!url.username&&!url.password&&!url.port?(
   /(^|\.)(amap|gaode)\.com$/.test(host)?'高德地图':
   /(^|\.)(maps?\.baidu\.com|lbsyun\.baidu\.com)$/.test(host)?'百度地图':
   /(^|\.)map(api)?\.qq\.com$/.test(host)?'腾讯地图':
   /(^|\.)maps\.apple\.com$/.test(host)?'Apple 地图':
   /(^|\.)(maps\.app\.goo\.gl|maps\.google\.com)$/.test(host)||
   /^(www\.)?google\.com$/.test(host)&&/^\/maps(\/|$)/.test(url.pathname)?'Google 地图':null):null;
  return name?{name,href:url.href}:null;
 }catch{return null;}
}
function mapCard(link){
 const a=el('a','','map');a.href=link.href;a.target='_blank';a.rel='noopener noreferrer';a.append(icon('pin'),'打开'+link.name+' ↗');return a;
}
function drawTrip(){
 releasePhotoViews();
 const trip=model,publicMode=publicView(),editable=!publicMode&&live&&(trip.role==='owner'||trip.role==='editor'),all=days(trip);
 if(!publicMode&&live&&actor)reconcileTripAlarms(trip);
 if(!all.includes(activeDay))activeDay=all[0];
 const top=hero(trip.title,range(trip.start,trip.end)+' · '+(publicMode?'分享链接 · 仅浏览':roles[trip.role]),
  ...(publicMode?[button('保存到我的旅行',savePublic,'primary','plus')]:[button('返回我的旅行',()=>navigate(null))]),
  ...(!publicMode&&live&&trip.role==='owner'?[button('分享',()=>shareTrip(trip),'','share')]:[]),
  ...(editable?[button('添加安排',()=>editEvent(trip),'primary','plus')]:[]));
 const tabs=holder('day-tabs');tabs.setAttribute('aria-label','按天查看');
 for(const [i,day] of all.entries()){
  const b=button('第'+(i+1)+'天 · '+labelDate(day),()=>{activeDay=day;drawTrip();const current=content.querySelector('[aria-pressed=true]');current?.focus({preventScroll:true});current?.scrollIntoView({block:'nearest',inline:'nearest'});});b.setAttribute('aria-pressed',String(day===activeDay));tabs.append(b);
 }
 const list=el('ol','','timeline');
 const events=trip.events.filter(e=>e?.day===activeDay&&uuid(e.id)&&typeof e.at==='string'&&typeof e.place==='string').sort((a,b)=>a.at.localeCompare(b.at));
 for(const event of events){
  const row=el('li','','event'),at=el('time',event.at);at.dateTime=event.at;
  const node=el('div','','node');node.setAttribute('aria-hidden','true');
  const text=holder('event-body',el('h3',event.place));
  if(event.note)text.append(el('p',event.note));
  const image=lazyPhoto(trip,event,'「'+event.place+'」的安排图片');if(image)text.append(image);
  const link=mapProvider(event.map);if(link)text.append(mapCard(link));
  const choices=holder('actions');
  if(!publicMode&&live&&actor){
   const on=Object.hasOwn(alarmRows(),event.id);
   if(on||alarmTime(event)>Date.now()){
    const alarm=button(on?'取消提醒':'到点提醒',()=>toggleAlarm(trip,event,alarm));
    alarm.title='仅提醒自己；网页要保持开启并联网。';
    alarm.setAttribute('aria-pressed',String(on));choices.append(alarm);
   }
  }
  if(editable)choices.append(button('编辑安排',()=>editEvent(trip,event)),button('删除安排',()=>removeEvent(trip,event),'danger'));
  if(choices.childElementCount)text.append(choices);
  row.append(at,node,text);list.append(row);
 }
 content.replaceChildren(top,tabs,list.childElementCount?list:holder('panel',el('p','这一天还没有安排。')));
}
function closeMenu(){menu?.remove();menu=null;}
function openMenu(trip,more,x,y){
 closeMenu();
 if(!live||trip.role!=='owner')return;
 menu=holder('menu',button('删除行程',()=>{closeMenu();removeTrip(trip);},'danger'));document.body.append(menu);
 const m=menu.getBoundingClientRect(),b=more.getBoundingClientRect();
 menu.style.left=Math.max(4,Math.min(x??b.right-m.width,innerWidth-m.width-4))+'px';
 menu.style.top=Math.max(4,Math.min(y??b.bottom+6,innerHeight-m.height-4))+'px';
 menu.firstElementChild.focus({preventScroll:true});
}
document.addEventListener('pointerdown',e=>{if(menu&&!menu.contains(e.target)&&!e.target.closest('[aria-haspopup=true]'))closeMenu();});
document.addEventListener('keydown',e=>{if(e.key==='Escape')closeMenu();});
window.addEventListener('resize',closeMenu);
window.addEventListener('scroll',closeMenu,{passive:true});
function modal(title,fields,submitLabel,fn,{danger=false}={}){
 dialogEpoch++;disposePhotoEditor();disposePhotoEditor=()=>{};
 $('dialog-title').textContent=title;body.replaceChildren(...fields);actions.replaceChildren();error.textContent='';
 submitAction=fn??null;
 actions.append(button(fn?'取消':'关闭',()=>dialog.close()));
 if(fn){const submit=button(submitLabel,null,danger?'danger':'primary');submit.type='submit';actions.append(submit);}
 if(!dialog.open)dialog.showModal();
}
dialog.querySelector('.close').onclick=()=>dialog.close();
dialog.addEventListener('close',()=>{if(!dialog.open){dialogEpoch++;disposePhotoEditor();disposePhotoEditor=()=>{};submitAction=null;error.textContent='';}});
form.addEventListener('submit',async e=>{
 e.preventDefault();if(!submitAction)return;
 const serial=dialogEpoch,task=submitAction,trigger=actions.querySelector('[type=submit]');
 submitAction=null;trigger.disabled=true;error.textContent='';
 try{await task();}
 catch(ex){
  if(ex.code==='login'){blocked();return;}
  if(serial===dialogEpoch&&dialog.open){error.textContent=ex.message||'操作失败，请重试。';submitAction=task;trigger.disabled=false;}
  if(ex.code==='conflict')void refresh({preserve:true});
 }
});
function valid(condition,message){if(!condition)throw Error(message);}
function createTrip(draft){
 const title=input('text',draft?.title||'',60),a=input('date',draft?.start||localDate()),b=input('date',draft?.end||localDate());
 title.required=a.required=b.required=true;title.placeholder='例如：深圳周末两日游';b.min=a.value;
 a.onchange=()=>{b.min=a.value;if(b.value<a.value)b.value=a.value;};
 modal('新建旅行行程',[field('行程名称',title),field('开始日期',a),field('结束日期',b)],'创建行程',async()=>{
  valid(title.value.trim()&&a.value&&b.value&&Date.parse(b.value)-Date.parse(a.value)<90*86400000,'请输入行程名称，日期范围最多 90 天。');
  const result=await operation('create',{title:title.value.trim(),start:a.value,end:b.value});
  if(!uuid(result.id))throw new RequestError('network');dialog.close();drop('list');navigate(result.id);
 });
}
const aiMapOptions=[['','不添加地图链接'],['amap','高德地图'],['baidu','百度地图'],['tencent','腾讯地图'],['apple','Apple 地图']];
const aiGenerationErrors={
 disabled:'一键生成行程暂未开放。',login:'请先登录后再试。',invalid:'行程信息不完整，请检查后再试。',
 expired:'价格已失效，请重新查看。',insufficient:'潼币余额不足，没有扣费。',
 pending:'上次请求仍在处理。请稍后核对本次结果，不用重新下单。',limited:'请求太频繁，请稍后再试。',
 failed:'这次没有生成成功，没有扣费。',conflict:'暂时无法继续，请重新核对价格。'
};
let pendingAI=null;
const pendingAIKey=owner=>'bowen:travel:pending-generation:v1:'+owner;
function readPendingAI(owner){
 if(!owner)return null;
 try{
  const p=JSON.parse(sessionStorage.getItem(pendingAIKey(owner))||'null');
  if(p&&uuid(p.job)&&typeof p.quote?.token==='string'&&p.quote.token.length<=6000
   &&Number.isInteger(p.quote.price_cents)&&p.quote.price_cents%10===0&&p.quote.price_cents>=10&&p.quote.price_cents<=130
   &&Date.now()>=p.savedAt&&Date.now()-p.savedAt<24*3600000)return {...p,owner,started:true};
  sessionStorage.removeItem(pendingAIKey(owner));
 }catch{}
 return null;
}
function clearPendingAI(owner){
 pendingAI=null;
 try{sessionStorage.removeItem(pendingAIKey(owner));}catch{}
}
async function planCall(action,args,{long=false}={}){
 let response;
 try{
  response=await fetch('/api/cloud-session',{method:'PUT',credentials:'same-origin',cache:'no-store',
   signal:AbortSignal.timeout(long?55000:10000),headers:{'Content-Type':'application/json'},
   body:JSON.stringify({action,args})});
 }catch{throw Error(long?'暂未核对到生成结果。请重试本次请求，避免重新支付。':'暂时无法取得价格，请重试。');}
 if(response.status===401)throw new RequestError('login');
 let data;
 try{data=await response.json();}catch{throw Error('暂时无法核对结果，请重试。');}
 if(['quoted','generated'].includes(data?.status)&&response.ok)return data;
 const known=Object.hasOwn(aiGenerationErrors,data?.status)?data.status:'unknown';
 throw new RequestError(known,aiGenerationErrors[known]||'暂时无法核对结果，请用当前操作重试。');
}
const aiDay=s=>typeof s==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(s)&&Number.isFinite(Date.parse(s))&&new Date(s+'T12:00:00Z').toISOString().slice(0,10)===s;
const aiTime=s=>typeof s==='string'&&/^([01]\d|2[0-3]):[0-5]\d$/.test(s);
const alarmKey=id=>'bowen:travel:personal-alarms:v1:'+id;
const alarmGrace=15*60*1000;
function alarmTime(row){
 if(!aiDay(row?.day)||!aiTime(row?.at))return NaN;
 const d=new Date(row.day+'T'+row.at+':00');
 if(!Number.isFinite(+d)||d.getHours()!==+row.at.slice(0,2)||d.getMinutes()!==+row.at.slice(-2))return NaN;
 return +d;
}
function alarmRows(id=actor){
 try{
  const stored=JSON.parse(localStorage.getItem(alarmKey(id))||'{}');
  const lines=Object.entries(stored).slice(0,100);
  return Object.fromEntries(lines.filter(([key,r])=>uuid(key)&&uuid(r?.trip)&&alarmTime(r)>=Date.now()-alarmGrace));
 }catch{return {};}
}
function alarmSave(id,rows){localStorage.setItem(alarmKey(id),JSON.stringify(rows));}
function reconcileTripAlarms(trip,id=actor){
 if(!id||!Array.isArray(trip.events))return;
 const data=alarmRows(id);let dirty=false;
 for(const [key,r] of Object.entries(data)){
  if(r.trip!==trip.id)continue;
  const updated=trip.events.find(e=>e?.id===key);
  if(!(alarmTime(updated)>=Date.now()-alarmGrace)){delete data[key];dirty=true;}
  else if(updated.day!==r.day||updated.at!==r.at){data[key]={...r,day:updated.day,at:updated.at};dirty=true;}
 }
 if(dirty)try{alarmSave(id,data);}catch{}
}
async function toggleAlarm(trip,event,control){
 if(!actor||!live||publicView())return;
 const id=actor,data=alarmRows(id);
 const active=Object.hasOwn(data,event.id);
 if(active)delete data[event.id];
 else{
  if(!(alarmTime(event)>Date.now())){say('这项安排已到时间，不能新增提醒。');return;}
  if(Object.keys(data).length>=100){say('最多可设 100 条提醒，请先取消不用的提醒。');return;}
  data[event.id]={trip:trip.id,day:event.day,at:event.at};
 }
 try{alarmSave(id,data);}catch{say('浏览器无法保存本机提醒。');return;}
 control.textContent=active?'到点提醒':'取消提醒';
 control.setAttribute('aria-pressed',String(!active));
 say(active?'已取消提醒。':'已开启本机提醒。请保持此旅行行程网页开启并联网。');
 if(!active&&typeof Notification!=='undefined'&&Notification.permission==='default'){
  try{await Notification.requestPermission();}catch{}
 }
}
let alarmBusy=false,alarmRetry=0;
async function checkAlarms(){
 if(alarmBusy||alarmRetry>Date.now()||!actor||publicView())return;
 const id=actor,now=Date.now();
 const entry=Object.entries(alarmRows(id)).filter(([,r])=>alarmTime(r)<=now).sort((a,b)=>alarmTime(a[1])-alarmTime(b[1]))[0];
 if(!entry)return;
 alarmBusy=true;
 const [event,r]=entry;
 const verify=async()=>{
  const before=alarmRows(id)[event];
  if(actor!==id||!before||before.day!==r.day||before.at!==r.at)return;
  let trip;
  try{trip=await operation('get',{id:r.trip});}
  catch(ex){
   if(actor!==id)return;
   if(['missing','denied'].includes(ex.code)){
    const gone=alarmRows(id);delete gone[event];alarmSave(id,gone);
   }else alarmRetry=Date.now()+45000;
   return;
  }
  const current=alarmRows(id)[event];
  if(actor!==id||publicView()||!current||current.day!==r.day||current.at!==r.at||trip?.id!==r.trip||!Array.isArray(trip.events))return;
  reconcileTripAlarms(trip,id);
  const row=trip.events.find(e=>e?.id===event);const t=alarmTime(row),fired=Date.now();
  if(!(t<=fired&&t>=fired-alarmGrace))return;
  const data=alarmRows(id);if(!Object.hasOwn(data,event))return;
  delete data[event];alarmSave(id,data);
  say('行程提醒：'+String(row.place??'').slice(0,55)+' · '+row.at);
  if(typeof Notification!=='undefined'&&Notification.permission==='granted'){
   try{new Notification('潼Chat · 行程提醒',{body:'有一项行程时间到了，打开网页查看。',tag:'tongchat-travel-'+event});}catch{}
  }
  if(tripId()===trip.id&&model?.id===trip.id)drawTrip();
 };
 try{
  if(navigator.locks)await navigator.locks.request(alarmKey(id),{ifAvailable:true},lock=>lock?verify():undefined);
  else await verify();
 }catch{alarmRetry=Date.now()+45000;}
 finally{alarmBusy=false;}
}
const AIMapHosts=new Set(['ditu.amap.com','map.baidu.com','apis.map.qq.com','maps.apple.com']);
function aiMap(url){
 try{const x=new URL(url);return x.protocol==='https:'&&!x.username&&!x.password&&!x.port&&AIMapHosts.has(x.hostname)&&url.length<=2048?x.href:'';}
 catch{return '';}
}
function aiCheckDraft(draft){
 return draft&&typeof draft.title==='string'&&draft.title.trim().length>0&&draft.title.length<=60&&aiDay(draft.start)&&aiDay(draft.end)
   &&draft.start<=draft.end&&Array.isArray(draft.events)&&draft.events.length>=1&&draft.events.length<=56
   &&draft.events.every(e=>e&&aiDay(e.day)&&e.day>=draft.start&&e.day<=draft.end&&aiTime(e.at)&&typeof e.place==='string'
     &&e.place.trim().length>0&&e.place.length<=100&&typeof e.note==='string'&&e.note.length<=500&&typeof e.map==='string');
}
function openAIGenerator(){
 const pending=pendingAI?.owner===actor?pendingAI:readPendingAI(actor);
 if(pending){pendingAI=pending;confirmAI(pending);return;}
 const destinations=input('text','',180),start=input('date',localDate()),end=input('date',localDate());
 const extras=el('textarea'), map=el('select');
 destinations.placeholder='例如：深圳、香港'; destinations.required=start.required=end.required=true;
 extras.maxLength=300;extras.placeholder='例如：一定要去南头古城；每天只安排两三站，留出午休时间';
 for(const [value,label] of aiMapOptions){const opt=el('option',label);opt.value=value;map.append(opt);}
 // Reuse the account-scoped preference when a value has already been chosen.
 try{const pref=localStorage.getItem('bowen:travel:map-preference:v1:'+actor);if(aiMapOptions.some(x=>x[0]===pref))map.value=pref;}catch{}
 end.min=start.value;
 start.onchange=()=>{end.min=start.value;if(end.value<start.value)end.value=start.value;};
 modal('一键生成行程',[
   el('p','先看最终价格，确认后生成可编辑草稿。请勿输入证件号或私人联系方式。','draft-copy'),
   field('目的地（最多 4 个）',destinations),holder('draft-dates',field('出发日期',start),field('结束日期',end)),
   field('特殊说明（可选）',extras),field('默认地图',map)
 ],'查看价格',async()=>{
   const owner=actor,serial=dialogEpoch;
   const places=destinations.value.split(/[、，,；;\n]/).map(t=>t.trim()).filter(Boolean);
   valid(places.length>=1&&places.length<=4&&places.every(x=>[...x].length<=32)&&new Set(places).size===places.length,'请输入 1 至 4 个不同的目的地，每个最多 32 个字。');
   valid(aiDay(start.value)&&aiDay(end.value)&&end.value>=start.value&&Date.parse(end.value)-Date.parse(start.value)<14*86400000,'请选择 1 至 14 天。');
   const q=await planCall('travel_generate_quote',{destinations:places,start:start.value,end:end.value,preferences:extras.value.trim(),map_provider:map.value});
   if(serial!==dialogEpoch||owner!==actor||!dialog.open)return;
   valid(q.status==='quoted'&&typeof q.token==='string'&&q.token.length<=6000&&Number.isInteger(q.price_cents)&&q.price_cents>=10&&q.price_cents<=130&&q.price_cents%10===0,'无法核对最终价格，请重试。');
   confirmAI({owner,quote:q});
 });
}
function confirmAI(state){
 const q=state.quote;
 modal('确认生成行程',[
   el('p','最终价格：'+(q.price_cents/100).toFixed(1)+' 潼币','draft-price'),
   el('p','成功生成后才扣费。你可以先核对并编辑草稿，再决定是否保存。','draft-copy')
 ],state.started?'核对生成结果':'确认并生成',async()=>{
   if(state.owner!==actor)throw new RequestError('login');
   const serial=dialogEpoch;
   state.job||=crypto.randomUUID();
   state.savedAt||=Date.now();
   try{
    sessionStorage.setItem(pendingAIKey(state.owner),JSON.stringify({job:state.job,savedAt:state.savedAt,quote:{token:q.token,price_cents:q.price_cents}}));
   }catch{throw Error('浏览器无法保留本次生成凭据，未发起扣费。');}
   pendingAI=state;
   state.started=true;
   const submit=actions.querySelector('[type=submit]');
   if(submit)submit.textContent='核对生成结果';
   try{
    const data=await planCall('travel_generate',{token:q.token,confirm:true},{long:true});
    valid(data.status==='generated'&&data.price_cents===q.price_cents&&aiCheckDraft(data.draft),'暂时无法展示这次草稿，请重试本次请求。');
    state.result=data.draft;
    if(serial!==dialogEpoch||state.owner!==actor||!dialog.open)return;
    editAIDraft(state);
   }catch(ex){
    if(['failed','expired','insufficient','invalid'].includes(ex.code))clearPendingAI(state.owner);
    throw ex;
   }
 });
 if(state.result)editAIDraft(state);
}
function editAIDraft(state){
 const draft=state.result,title=input('text',draft.title,60),editors=[];
 const list=holder('draft-events');
 for(const item of draft.events){
  const day=input('date',item.day),at=input('time',item.at),place=input('text',item.place,100),note=input('text',item.note,500);
  day.min=draft.start;day.max=draft.end;
  const enabled=el('input');enabled.type='checkbox';enabled.checked=true;
  const keep=el('label','','draft-keep');keep.append(enabled,el('span','保留此项'));
  const caption=el('div','','draft-event');caption.append(holder('draft-dates',field('日期',day),field('时间',at)),
   field('地点',place),field('备注',note),keep);
  const href=aiMap(item.map);
  if(href){const a=el('a','在地图搜索 ↗','map');a.href=href;a.target='_blank';a.rel='noopener noreferrer';caption.append(a);}
  list.append(caption);
  editors.push(()=>enabled.checked?{day:day.value,at:at.value,place:place.value.trim(),note:note.value.trim(),
   map:place.value.trim()===item.place?href:''}:null);
 }
 modal('核对行程草稿',[
   el('p','地点和时间是建议，开放时间、交通与费用请自行核对。地图链接是搜索，不代表已核实。','draft-copy'),
   field('行程名称',title),list
 ],'保存到我的旅行',async()=>{
   if(state.owner!==actor)throw new RequestError('login');
   const events=editors.map(f=>f()).filter(Boolean);
   valid(title.value.trim()&&events.length&&events.every(e=>e.place&&aiTime(e.at)&&aiDay(e.day)&&e.day>=draft.start&&e.day<=draft.end),'请填写行程名称，并保留至少一项完整安排。');
   const saved=await operation('save_draft',{job:state.job,title:title.value.trim(),start:draft.start,end:draft.end,events});
   valid(uuid(saved.id),'暂时无法核对保存结果，请重试。');
   clearPendingAI(state.owner);
   dialog.close();drop('list');navigate(saved.id);
 });
}
function joinTrip(){
 const code=input('text','',6);code.inputMode='numeric';code.pattern='[0-9]{6}';code.required=true;code.placeholder='六位邀请码';
 modal('输入邀请码',[field('好友发来的六位邀请码',code),el('p','输入邀请码不会自动保存。点击确认才会把行程加入「我的旅行」。')],'确认保存',async()=>{
  let result;
  try{result=await operation('join',{code:code.value.trim()});}catch(e){if(e.code==='missing')throw Error('邀请码无效或已过期，请让好友重新生成。');throw e;}
  if(!uuid(result.id))throw new RequestError('network');dialog.close();drop('list');navigate(result.id);
  if(result.newcomer_reward===true)successReward();
 });
}
const mayEdit=trip=>trip.role==='owner'||trip.role==='editor';
function openAssistantEdit(){
 const q=new URLSearchParams(location.search);
 if(!live||publicView()||dialog.open||q.get('assist')!=='edit')return;
 const clean=new URL(location.href);
 clean.searchParams.delete('assist');history.replaceState(history.state,'',clean);
 const id=tripId();
 if(!id){
  const trips=model.items.filter(mayEdit);
  if(!trips.length){
   modal('没有可编辑的旅行行程',[el('p','只能编辑自己创建的行程，或好友已授权你编辑的行程。')]);return;
  }
  const choice=select([['','请选择一个行程'],...trips.map(t=>[t.id,t.title+' · '+range(t.start,t.end)])],'');
  choice.required=true;choice.id='assist-trip';
  modal('选择要编辑的行程',[el('p','以下是你的可编辑行程。选择后不会修改数据。'),field('旅行行程',choice)],'选择安排',()=>{
   valid(trips.some(t=>t.id===choice.value),'请选择可编辑的行程。');
   dialog.close();navigate(choice.value,{assistEdit:true});
  });
  return;
 }
 const trip=model;
 if(!mayEdit(trip)){
  modal('这个行程仅可查看',[el('p','你没有编辑权限。请联系行程创建者。')]);return;
 }
 const items=trip.events.filter(e=>e&&uuid(e.id)&&dateRx.test(e.day)&&/^([01]\d|2[0-3]):[0-5]\d$/.test(e.at)&&typeof e.place==='string'&&Number.isSafeInteger(e.rev)&&e.rev>=0)
  .sort((a,b)=>a.day.localeCompare(b.day)||a.at.localeCompare(b.at)||a.place.localeCompare(b.place));
 if(!items.length){
  modal('没有可编辑的安排',[el('p','「'+trip.title+'」还没有可以编辑的安排。')]);return;
 }
 const choice=select([['','请选择一项安排'],...items.map(e=>[e.id,e.day+' '+e.at+' · '+e.place])],'');
 choice.required=true;choice.id='assist-event';
 const preview=el('p','选好后可预览原安排。');preview.setAttribute('aria-live','polite');
 choice.onchange=()=>{
  const event=items.find(e=>e.id===choice.value);
  preview.textContent=event?[event.day+' '+event.at+' · '+event.place,event.note].filter(Boolean).join(' / '):'选好后可预览原安排。';
 };
 modal('选择要编辑的安排',[el('p','行程：'+trip.title),field('已有安排',choice),preview],'打开编辑',()=>{
  const event=items.find(e=>e.id===choice.value);
  valid(event&&live&&model===trip&&mayEdit(trip),'行程已更新或权限已变化，请刷新后再试。');
  activeDay=event.day;drawTrip();editEvent(trip,event,{assistant:true});
 });
}
function wheel(max,value,label){
 const s=select(Array.from({length:max},(_,i)=>[pad(i),pad(i)]),value,3);
 s.setAttribute('aria-label',label);
 s.addEventListener('wheel',e=>{if(!e.deltaY)return;e.preventDefault();const step=e.deltaY>0?1:-1;
  s.selectedIndex=(s.selectedIndex+step+max)%max;s.options[s.selectedIndex]?.scrollIntoView({block:'nearest'});
 },{passive:false});
 return s;
}
function editEvent(trip,event,{assistant=false}={}){
 const daysList=days(trip).map(day=>[day,day]);
 const date=select(daysList,event?.day??activeDay),place=input('text',event?.place??'',100),link=input('url',event?.map??'',2048),note=el('textarea');
 const hour=wheel(24,event?.at?.slice(0,2)??'09','小时'),minute=wheel(60,event?.at?.slice(3,5)??'30','分钟');
 note.maxLength=500;note.value=event?.note??'';note.rows=3;note.placeholder='例如：从哪个入口集合';place.required=true;
 link.placeholder='粘贴地图分享链接（HTTPS）';
 const time=holder('field',el('span','时间'),holder('wheel',hour,el('span','：'),minute));time.classList.add('field');
 const photo=photoEditor(trip,event);
 modal(event?'编辑安排':'添加安排',[...(assistant?[el('p','正在编辑「'+trip.title+'」中的安排。请核对修改，只在点击「保存安排」后同步。')]:[]),field('日期',date),time,field('目的地名称',place),field('地图分享链接（选填）',link),field('备注（选填）',note),photo.area],'保存安排',async()=>{
  const map=link.value.trim();
  valid(place.value.trim(),'请填写目的地名称。');
  valid(!map||mapProvider(map),'请粘贴高德、百度、腾讯、Apple 或 Google 地图的 HTTPS 分享链接。');
  const change=await photo.change();
  await operation('save',{id:trip.id,day:date.value,at:hour.value+':'+minute.value,place:place.value.trim(),map,note:note.value.trim(),...(event?{event:event.id,rev:event.rev}:{}),...(change?.mode==='upload'?{image_b64:change.data}:change?.mode==='remove'?{remove_image:true}:{})});
  activeDay=date.value;dialog.close();drop(trip.id);await refresh({preserve:true});
 });
 disposePhotoEditor=photo.dispose;
 requestAnimationFrame(()=>{for(const s of [hour,minute])if(s.selectedIndex>0)s.scrollTop=Math.max(0,(s.selectedIndex-1)*(s.options[0]?.offsetHeight||24));});
}
function removeEvent(trip,event){
 modal('删除安排',[el('p','确定删除「'+event.place+'」这项安排？')],'删除安排',async()=>{
  await operation('delete',{id:trip.id,event:event.id,rev:event.rev});dialog.close();drop(trip.id);await refresh({preserve:true});
 },{danger:true});
}
function removeTrip(trip){
 modal('删除行程',[el('p','确定删除「'+trip.title+'」？所有安排、邀请码和好友访问权限都会一并移除，且无法撤销。')],'删除行程',async()=>{
  try{await operation('remove_trip',{id:trip.id});}
  catch(e){if(e.code==='missing'){drop(trip.id);drop('list');dialog.close();await refresh();say('行程已不存在，或你没有删除权限。');return;}throw e;}
  drop(trip.id);drop('list');dialog.close();await refresh();say('行程已删除。');
 },{danger:true});
}
async function peers(){
 const seen=new Set(),rows=[];let last=null;
 for(let i=0;i<10;i++){
  const data=await json('/api/direct-messages'+(last?'?'+new URLSearchParams({before:last.updated_at,prior:last.id}):''));
  if(!Array.isArray(data.items))throw new RequestError('network');
  for(const row of data.items)if(uuid(row.id)&&!seen.has(row.id)&&row.status==='accepted'&&row.can_send&&handleRx.test(row.username)){
   seen.add(row.id);rows.push(row);
  }
  last=data.items.at(-1);if(!data.has_more||!last?.updated_at||!uuid(last.id))break;
 }
 return rows;
}
function successReward(){
 let reward=document.getElementById('travel-reward-receipt');
 if(!reward){reward=el('p','','tips');reward.id='travel-reward-receipt';reward.setAttribute('role','status');status.after(reward);}
 reward.textContent='新人奖励到账：+5 潼币，可在钱包查看。';
 setTimeout(()=>reward.remove(),10000);
}
const shareBilling='只有别人首次保存后才会向分享者扣 0.2 潼币；会员免费。打开或预览不会扣费。';
function saveFriend(offer){
 modal('保存到我的旅行',[el('p','保存「'+offer.title+'」？')],'确认保存',async()=>{
  const result=await operation('save_friend',{id:offer.id});
  if(result.id!==offer.id)throw new RequestError('network');
  dialog.close();drop('list');await refresh({checkAccount:true});
 });
}
function shareTrip(trip){
 const preview=holder('share-card',icon('trip'),el('strong',trip.title),el('span','查看行程 ›'));
 modal('分享行程',[
  holder('trip-share-actions',button('发送到聊天',()=>void choosePeer(trip),'primary','chat'),button('生成邀请码',()=>generateCode(trip),'','code'),button('生成分享链接',()=>generateLink(trip),'','share')),
  button('管理好友查看／编辑权限',()=>void members(trip)),
  preview,el('p',shareBilling)
 ]);
}
async function choosePeer(trip){
 modal('发送到聊天',[el('p','正在加载可发送的私信会话…')]);
 const serial=dialogEpoch;
 try{
  const items=await peers();if(serial!==dialogEpoch||!dialog.open)return;
  if(!items.length){modal('发送到聊天',[el('p','没有可发送的私信会话。请先在聊天里建立好友会话。')]);return;}
  const choose=select([['','选择好友'],...items.map(t=>[t.id,(t.nickname||t.username)+' (@'+t.username+')'])],'');
  choose.required=true;
  const radios=['仅我可编辑','允许所选好友编辑'].map((label,i)=>{const box=input('radio',String(i));box.name='sharing-role';box.checked=!i;const row=el('label','','role');row.append(box,label);return {box,row};});
  let idempotent,chosen;
  modal('发送到聊天',[field('好友私信会话',choose),...radios.map(o=>o.row),el('p','好友主动保存后才会添加到自己的行程。'+shareBilling)],'发送行程',async()=>{
   const peer=items.find(t=>t.id===choose.value);valid(peer,'请选择一个好友。');
   if(chosen!==peer.id){chosen=peer.id;idempotent=crypto.randomUUID();}
   await operation('share',{id:trip.id,recipient:peer.username,thread:peer.id,message:idempotent,role:radios[1].box.checked?'editor':'viewer'});
   const report='行程邀请已发送，等待好友主动保存。';
   dialog.close();drop(trip.id);
   if(tripId()===trip.id)await refresh({preserve:true});
   say(report);
  });
 }catch(ex){if(serial===dialogEpoch&&dialog.open){if(ex.code==='login')blocked();else error.textContent=ex.message;}}
}
function generateCode(trip){
 modal('生成邀请码',[el('p','邀请码有效期为 24 小时。再次生成会让旧码失效；通过邀请码加入的好友默认仅查看。'+shareBilling)],'生成邀请码',async()=>{
  const {code}=await operation('code',{id:trip.id});valid(/^\d{6}$/.test(code),'未能生成有效邀请码。');
  modal('行程邀请码',[el('p','请把这六位数字发给你想邀请的好友。有效期为 24 小时。'),el('div',code,'code'),button('复制邀请码',async()=>{
   try{await navigator.clipboard.writeText(code);error.textContent='邀请码已复制。';}catch{error.textContent='无法自动复制，请选中上方数字手动复制。';}
  })]);
 });
}
function generateLink(trip){
 const limit=select([['unlimited','不限人数'],['fixed','限制保存人数']],'unlimited');
 const amount=input('number','10');amount.min='1';amount.max='10000';amount.step='1';
 const numberField=field('最多保存人数',amount);numberField.hidden=true;
 limit.onchange=()=>{numberField.hidden=limit.value!=='fixed';amount.required=!numberField.hidden;};
 modal('生成分享链接',[field('保存名额',limit),numberField,el('p',shareBilling),
  el('p','知道链接的人可以查看行程。链接有效期为 7 天，重新生成会让旧链接失效。')],'生成分享链接',async()=>{
  const quota=limit.value==='fixed'?Number(amount.value):null;
  valid(quota===null||(Number.isInteger(quota)&&quota>=1&&quota<=10000),'请输入 1 至 10000 的整数。');
  const {token,expires_at}=await operation('link_create',{id:trip.id,quota});
  valid(/^[A-Za-z0-9_-]{32}$/.test(token??''),'未能生成分享链接。');
  const link=location.origin+'/travel.html#share='+token,fieldValue=input('text',link);
  fieldValue.readOnly=true;fieldValue.onfocus=()=>fieldValue.select();
  const expires=Date.parse(expires_at);
  modal('行程分享链接',[
   el('p',Number.isFinite(expires)?'有效期至 '+new Date(expires).toLocaleString('zh-CN')+'。':'链接有效期 7 天。'),
   field('分享链接',fieldValue),
   button('复制链接',async()=>{
    try{await navigator.clipboard.writeText(link);error.textContent='链接已复制。';}
    catch{fieldValue.select();error.textContent='无法自动复制，请手动复制选中的链接。';}
   })
  ]);
 });
}
async function publicRefresh(){
 const serial=++epoch,token=shareToken();closeMenu();$('login').hidden=true;live=false;
 if(!model||model.publicKey!==token){model=null;draw();}say('正在加载分享行程…');
 try{
  if(!token)throw new RequestError('missing');
  const data=await json('/api/cloud-session',{action:'travel_public',args:{token}});
  if(serial!==epoch)return;
  if(data.status!=='ok')throw new RequestError(data.status??'network');
  if(!uuid(data.id)||typeof data.title!=='string'||!dateRx.test(data.start)||!dateRx.test(data.end)||!Array.isArray(data.events))throw new RequestError('network');
  model={id:data.id,title:data.title,start:data.start,end:data.end,events:data.events,role:'viewer',publicKey:token};
  draw();say('');
 }catch(ex){
  if(serial!==epoch)return;
  model=null;draw();say('');
  content.replaceChildren(holder('panel',el('p',ex.code==='missing'||ex.code==='denied'?'这个行程链接不存在或已失效，请向创建者索取新链接。':'暂时无法加载分享行程，请稍后重试。'),button('重试',()=>void publicRefresh())));
 }
}
function savePublic(){
 const token=shareToken();if(!token)return;
 modal('保存到我的旅行',[el('p','登录后可保存行程。保存后默认仅查看，编辑需要创建者授权。')],'保存行程',async()=>{
  try{
   const {id,newcomer_reward}=await operation('link_join',{token});
   if(!uuid(id))throw new RequestError('network');
   dialog.close();drop('list');navigate(id);
   if(newcomer_reward===true)successReward();
  }catch(ex){
   if(ex.code==='login'){
    const a=el('a','去登录','btn primary');a.href='/account.html?return=travel-share#share='+token;
    const signup=el('a','注册新账号','btn');signup.href='/account.html?return=travel-share&view=signup#share='+token;
    modal('请先登录潼Chat',[el('p','登录后会回到这个分享行程，再点保存即可。'),a,signup]);return;
   }
   if(ex.code==='missing'||ex.code==='denied'){dialog.close();await publicRefresh();return;}
   throw ex;
  }
 });
}
async function members(trip){
 modal('好友权限',[el('p','正在加载…')]);const serial=dialogEpoch;
 try{
  const data=await operation('get',{id:trip.id});if(serial!==dialogEpoch||!dialog.open)return;
  if(data.role!=='owner'){drop(trip.id);throw new RequestError('denied');}
  const entries=Object.entries(data.members??{}).filter(([u,r])=>handleRx.test(u)&&['editor','viewer'].includes(r));
  if(!entries.length){modal('好友权限',[el('p','暂无好友加入。可先发送到聊天，或让好友通过邀请码加入。')]);return;}
  const member=select(entries.map(([u])=>[u,'@'+u]),entries[0][0]),role=select([['viewer','仅查看'],['editor','可编辑']],entries[0][1]);
  const old=new Map(entries);member.onchange=()=>{role.value=old.get(member.value);};
  modal('好友权限',[field('好友',member),field('对该好友的权限',role)],'保存权限',async()=>{
   await operation('role',{id:trip.id,recipient:member.value,role:role.value});dialog.close();drop(trip.id);
   if(tripId()===trip.id)await refresh({preserve:true});say('好友权限已更新。');
  });
 }catch(ex){if(serial===dialogEpoch&&dialog.open){if(ex.code==='login')blocked();else error.textContent=ex.message;}}
}
const moved=()=>{activeDay='';dialog.close();void refresh();};
addEventListener('popstate',moved);addEventListener('hashchange',moved);
addEventListener('storage',e=>{if(e.key==='bowen:travel:logout'){if(publicView()){actor=null;accountEpoch++;}else blocked();}});
addEventListener('pageshow',e=>{if(e.persisted)void refresh({checkAccount:true});});
addEventListener('online',()=>void refresh({checkAccount:true,preserve:live}));
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible'&&!dialog.open)void refresh({checkAccount:true,preserve:live});});
setInterval(()=>void checkAlarms(),15000);
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible')void checkAlarms();});
void refresh().then(()=>{
 const q=new URLSearchParams(location.search);
 if(!live||publicView()||tripId()||dialog.open||q.get('assist')!=='create')return;
 const title=(q.get('title')||'').trim(),start=q.get('start')||'',end=q.get('end')||'';
 const ok=s=>/^\d{4}-\d{2}-\d{2}$/.test(s)&&Number.isFinite(Date.parse(s))&&new Date(s+'T12:00:00Z').toISOString().slice(0,10)===s;
 if(!title||title.length>60||!ok(start)||!ok(end)||end<start||Date.parse(end)-Date.parse(start)>=90*86400000)return;
 history.replaceState(null,'',location.pathname);
 createTrip({title,start,end});
});
