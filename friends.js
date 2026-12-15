import {previews} from '/web-preview-cache.mjs?v=1';
import {profileName} from '/chat-identity.js?v=1';
import {photoPayload} from '/friends-photos.mjs?v=1';
const $=id=>document.getElementById(id),feed=$('feed'),more=$('more');
const login=$('needs-login'),writer=$('writer'),form=$('write-form'),textarea=$('post-body');
const selected=new URLSearchParams(location.search),highlight=selected.get('post'),replyTarget=selected.get('reply');
const review=$('friend-photo-review'),reviewOpen=$('open-photo-review'),files=$('friend-files');
const dt=new Intl.DateTimeFormat('zh-CN',{timeZone:'Asia/Shanghai',month:'numeric',day:'numeric',hour:'2-digit',minute:'2-digit'});
let signedIn=null,mainCursor=null,loading=false,target=null,draftId=null,submitting=false;
const FIRST_COUNT=5;
let feedRun=0,feedAbort=null,canMore=false,initialCount=0,retryFirst=false,retryMore=false,armed=false;
let topSeen=-1,lastY=0,scrollFrame=0,lastIntent=0;
let shown=new Set(),lastAuthStarted=0;
function newNode(tag,classes='',text){
 const n=document.createElement(tag);if(classes)n.className=classes;if(text!==undefined)n.textContent=text;return n;
}
function button(text,fn){
 const b=newNode('button','',text);b.type='button';b.onclick=fn;return b;
}
async function rpc(data,path='/api/friends'){
 const response=await fetch(path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data),cache:'no-store',signal:AbortSignal.timeout(25000)});
 const value=await response.json().catch(()=>null);
 if(!response.ok){const e=new Error(value?.error||'暂时没保存，请重试。');e.http=response.status;throw e;}
 return value;
}
function needLogin(){
 if(writer.open)writer.close();
 if(!login.open)login.showModal();
}
$('dismiss-login').onclick=()=>login.close();
$('dismiss-write').onclick=()=>{if(!submitting)writer.close();};
writer.addEventListener('cancel',e=>{if(submitting)e.preventDefault();});
function ensure(){
 if(signedIn===true)return true;
 if(signedIn===false)needLogin();
 else if(loading)$('who').textContent='正在确认登录状态…';
 else void load();
 return false;
}
function compose(post){
 if(!ensure())return;
 target=post;draftId=crypto.randomUUID();textarea.value='';files.value='';$('friend-file-preview').replaceChildren();$('friend-upload').hidden=!!post;$('write-status').textContent='';
 $('writer-title').textContent=post?'回复 '+post.nickname:'发条动态';
 writer.showModal();textarea.focus();
}
$('publish').onclick=()=>compose(null);
files.onchange=()=>{
 const chosen=[...files.files];
 if(chosen.length>3){files.value='';$('write-status').textContent='一条动态最多放 3 张。';}
 else $('write-status').textContent='';
 $('friend-file-preview').replaceChildren(...Array.from(files.files,x=>newNode('span','',x.name)));
};
const mediaRoot='/api/friend-media';
const imagePath=(id,thumb)=>mediaRoot+'?photo='+encodeURIComponent(id)+(thumb?'&thumb=1':'');
function photos(list){
 const area=newNode('div','friend-photo-grid');
 for(const [i,p] of (list||[]).entries()){
  const link=newNode('a');link.href=imagePath(p.id,false);link.target='_blank';link.rel='noopener noreferrer';
  const img=newNode('img');img.src=imagePath(p.id,true);img.alt='动态图片 '+(i+1);img.loading='lazy';img.decoding='async';
  link.append(img);area.append(link);
 }
 return area;
}
async function mediaRead(path,ms=12000){
 const res=await fetch(mediaRoot+path,{cache:'no-store',signal:AbortSignal.timeout(ms)});
 const data=await res.json().catch(()=>null);
 if(!res.ok){const e=new Error(data?.error||'暂时没加载出来。');e.http=res.status;throw e;}
 return data;
}
const reviewMore=$('friend-review-more');
const reviewNote=$('friend-review-status'),reviewItems=$('friend-review-items');
let reviewRun=0,accessRun=0,reviewCursor=null,reviewBusy=false;
function closeReview(){
 ++reviewRun;
 review.hidden=true;reviewOpen.setAttribute('aria-expanded','false');
 reviewMore.hidden=true;reviewItems.replaceChildren();reviewNote.textContent='';reviewCursor=null;
}
function denyReview(){reviewOpen.hidden=true;closeReview();}
async function loadReview(append=false){
 if(reviewOpen.hidden || append&&!reviewCursor)return;
 review.hidden=false;reviewOpen.setAttribute('aria-expanded','true');
 const run=++reviewRun;
 const q=new URLSearchParams({mode:'pending_review'});
 if(append){q.set('before',reviewCursor.created_at);q.set('prior',reviewCursor.id);}
 else {reviewItems.replaceChildren();reviewCursor=null;}
 reviewMore.disabled=true;
 reviewNote.textContent='正在加载待审核动态…';
 try{
  const data=await mediaRead('?'+q);
  if(run!==reviewRun)return;
  for(const post of data.items){
   if(post.status!=='pending')continue;
   const actions=newNode('div','post-actions'), node=newNode('article','post');
   node.append(profileName(post.username,post.nickname,{avatar:true}),newNode('p','review-state','待审核'),newNode('p','post-body',post.body),photos(post.photos),actions);
   const action=(label,status)=>button(label,async()=>{
    if(reviewBusy || review.hidden || !node.isConnected)return;
    reviewBusy=true;
    for(const b of actions.querySelectorAll('button'))b.disabled=true;
    try{
      await rpc({action:'review_pending',id:post.id,status},mediaRoot);
      if(!review.hidden)await loadReview();
      if(status==='published')await load();
      window.dispatchEvent(new Event('bowen:notices-refresh'));
    }catch(e){
      if(e.http===401||e.http===403)denyReview();
      else if(e.http===404){await loadReview();reviewNote.textContent='这条动态已由其他管理员处理。';}
      else if(!review.hidden && node.isConnected)reviewNote.textContent=e.message;
    }finally{reviewBusy=false;for(const b of actions.querySelectorAll('button'))b.disabled=false;}
   });
   actions.append(action('通过','published'),action('不通过','rejected'));
   reviewItems.append(node);
  }
  reviewCursor=data.items.at(-1)||null;
  reviewMore.hidden=!data.has_more||!reviewCursor;
  reviewNote.textContent=reviewItems.childElementCount?'':'目前没有待审核的动态。';
 }catch(e){
  if(run!==reviewRun)return;
  if(e.http===401||e.http===403)denyReview();
  else reviewNote.textContent=e.message;
 }finally{if(run===reviewRun)reviewMore.disabled=false;}
}
async function setupReview(autoOpen=false){
 const access=++accessRun;
 try{
   const data=await mediaRead('?mode=review_access');
   if(access!==accessRun)return;
   if(data?.can_review!==true){denyReview();return;}
   reviewOpen.hidden=false;
   if(autoOpen&&selected.has('review')){await loadReview();review.scrollIntoView({block:'start'});}
 }catch(e){
   if(access===accessRun&&(e.http===401||e.http===403))denyReview();
 }
}
reviewOpen.onclick=()=>review.hidden?void loadReview():closeReview();
reviewMore.onclick=()=>void loadReview(true);
window.addEventListener('focus',()=>void setupReview());
const editDialog=$('moments-owner-editor'),editForm=$('moments-owner-form'),editInput=$('moments-owner-add');
const editBody=$('moments-owner-body'),editNote=$('moments-owner-note'),editPhotos=$('moments-owner-photos');
const editClose=$('moments-owner-close'),editSave=editForm.querySelector('[type=submit]');
let editDraft=null,editBusy=false,ownerAccessRun=0;
function setOwnerAccess(allowed){
 for(const b of feed.querySelectorAll('[data-moment-edit]'))b.hidden=!allowed;
 canOwnerEdit=allowed;
}
let canOwnerEdit=false;
async function setupOwnerAccess(){
 const run=++ownerAccessRun;
 try{
  const result=await mediaRead('?mode=owner_edit_access');
  if(run===ownerAccessRun)setOwnerAccess(result?.can_edit===true);
 }catch{
  if(run===ownerAccessRun)setOwnerAccess(false);
 }
}
function renderEditPhotos(){
 editPhotos.replaceChildren();
 if(!editDraft)return;
 const render=(id,file)=>{
  const row=newNode('div','owner-edit-photo'),name=newNode('span','',file?file.name:'现有照片');
  if(id){
   const img=newNode('img');img.src=imagePath(id,true);img.alt='现有照片';row.append(img);
  }
  row.append(name);
  if(id){
   const link=newNode('a','','下载');link.href=imagePath(id,false);link.download='朋友圈-'+id.slice(0,8)+'.jpg';row.append(link);
  }
  const remove=button('移除',()=>{
   if(editBusy)return;
   if(id)editDraft.keep=editDraft.keep.filter(x=>x!==id);
   else editDraft.add=editDraft.add.filter(x=>x!==file);
   editDraft.requestId=crypto.randomUUID();
   editNote.textContent='';renderEditPhotos();
  });remove.disabled=editBusy;row.append(remove);editPhotos.append(row);
 };
 for(const id of editDraft.keep)render(id,null);
 for(const file of editDraft.add)render(null,file);
 editInput.disabled=editBusy||editDraft.keep.length+editDraft.add.length>=3;
}
function setEditBusy(busy){
 editBusy=busy;editBody.disabled=editClose.disabled=editSave.disabled=busy;renderEditPhotos();
}
async function openOwnerEdit(post,item){
 if(!canOwnerEdit||editBusy||editDialog.open)return;
 editDraft=null;editNote.textContent='正在加载动态…';editBody.value='';editInput.value='';
 setEditBusy(true);editInput.disabled=true;editDialog.showModal();
 try{
  const result=await mediaRead('?mode=owner_edit&id='+encodeURIComponent(post.id));
  editDraft={post,item,version:result.version,keep:result.photos,add:[],requestId:crypto.randomUUID()};
  editBody.value=result.body;editNote.textContent='';
 }catch(e){
  if(e.http===401||e.http===403)setOwnerAccess(false);
  editNote.textContent=e.message;
 }finally{setEditBusy(false);editSave.disabled=editInput.disabled=!editDraft;if(editDraft){renderEditPhotos();editBody.focus();}}
}
editBody.oninput=()=>{if(editDraft)editDraft.requestId=crypto.randomUUID();};
editInput.onchange=()=>{
 if(!editDraft||editBusy)return;
 const chosen=[...editInput.files];editInput.value='';
 if(chosen.length+editDraft.keep.length+editDraft.add.length>3){editNote.textContent='一条动态最多放 3 张。';return;}
 editDraft.add.push(...chosen);editDraft.requestId=crypto.randomUUID();
 editNote.textContent='';renderEditPhotos();
};
editClose.onclick=()=>{if(!editBusy)editDialog.close();};
editDialog.addEventListener('cancel',e=>{if(editBusy)e.preventDefault();});
editDialog.addEventListener('close',()=>{editDraft=null;editPhotos.replaceChildren();});
editForm.onsubmit=async event=>{
 event.preventDefault();if(!editDraft||editBusy)return;
 const d=editDraft,body=editBody.value.trim();
 if(!body&&!d.keep.length&&!d.add.length){editNote.textContent='请输入正文或保留至少一张照片。';return;}
 setEditBusy(true);editNote.textContent='正在保存…';
 try{
  const encoded=[];
  for(const file of d.add)encoded.push(await photoPayload(file));
  await rpc({action:'owner_edit',id:d.post.id,body,version:d.version,keep:d.keep,photos:encoded,request_id:d.requestId},mediaRoot);
  editDialog.close();
  // Refresh the post in place without replacing the reaction/reply controls.
  try{
   const {item:fresh}=await mediaRead('?post='+encodeURIComponent(d.post.id));
   const oldBody=d.item.querySelector(':scope > .post-body'),oldPhotos=d.item.querySelector(':scope > .friend-photo-grid');
   const actions=d.item.querySelector(':scope > .post-actions');
   oldBody?.remove();oldPhotos?.remove();
   if(fresh.body)actions.before(newNode('p','post-body',fresh.body));
   if(fresh.photos?.length)actions.before(photos(fresh.photos));
   d.post.body=fresh.body;d.post.photos=fresh.photos;
  }catch{await load();}
  $('feed-status').textContent='动态已更新。';
 }catch(e){
  if(e.http===401||e.http===403)setOwnerAccess(false);
  editNote.textContent=e.message;
 }finally{setEditBusy(false);}
};
window.addEventListener('focus',()=>void setupOwnerAccess());
function previewKey(parent,cursor,single=false){
 return 'moments:'+(parent||(single?'feed-single':'feed'))+':'+(cursor?.id||'first');
}
function read(parent,cursor,{single=false,run=feedRun,signal}={}){
 const q=new URLSearchParams(),started=Date.now();
 if(parent)q.set('parent',parent);
 if(single)q.set('limit','1');
 if(cursor){q.set('before',cursor.created_at);q.set('prior',cursor.id);}
 return fetch('/api/friends'+(q.size?'?'+q:''),{cache:'no-store',signal:signal?AbortSignal.any([signal,AbortSignal.timeout(10000)]):AbortSignal.timeout(10000)}).then(async r=>{
  const data=await r.json().catch(()=>null);
  if(run!==feedRun)throw new DOMException('Expired feed request','AbortError');
  const key=previewKey(parent,cursor,single);
  if(!r.ok||!Array.isArray(data?.items)){
   if([401,403,404,410].includes(r.status))previews.drop(key);
   const e=new Error(data?.error||'暂时没加载出来。');e.http=r.status;throw e;
  }
  if(single&&data.items.length>1)throw Error('动态加载暂时不可用，请稍后重试。');
  // bowen_friends_feed only returns published rows. Read permission, the
  // caller's liked flags, and private moderation never enter offline storage.
  if(data.media_complete!==false)previews.put(key,{items:data.items.map(row=>({
   id:row.id,nickname:row.nickname,username:row.username,body:row.body,created_at:row.created_at,
   likes:row.likes,liked:false,replies:row.replies,photos:row.photos
  })),has_more:data.has_more},started);
  if(started>=lastAuthStarted){
   lastAuthStarted=started;signedIn=data.signed_in===true;
   $('who').textContent=signedIn?'聊点什么？':'游客可以浏览，登录后可以互动。';
  }
  return data;
 });
}
function card(post,isReply=false,preview=false){
 const item=newNode('article',isReply?'reply':'post');item.id='post-'+post.id;if(replyTarget===post.id||highlight===post.id)item.classList.add('post-target');
 const meta=newNode('div','post-meta');
 const when=newNode('time','',dt.format(new Date(post.created_at)));when.dateTime=post.created_at;
 meta.append(profileName(post.username,post.nickname,{avatar:true}),when);
 const actions=newNode('div','post-actions');
 const cap=()=>post.liked?'♥ 已赞 '+post.likes:'♡ 点赞 '+post.likes;
 const like=button(cap(),async()=>{
  if(!ensure())return;
  like.disabled=true;
  try{
   const result=await rpc({action:'like',id:post.id,on:!post.liked});
   post.likes=result.likes;post.liked=result.liked;
   like.textContent=cap();like.setAttribute('aria-pressed',String(post.liked));
  }catch(e){if(e.http===401){signedIn=false;needLogin();}else $('feed-status').textContent=e.message;}
  finally{like.disabled=false;}
 });
 like.setAttribute('aria-pressed',String(post.liked));like.disabled=preview;actions.append(like);
 item.append(meta);if(post.body)item.append(newNode('p','post-body',post.body));if(!isReply&&post.photos?.length)item.append(photos(post.photos));item.append(actions);
 if(!isReply){
  const list=newNode('div','replies');list.hidden=true;
  const output=newNode('div'),note=newNode('p','muted');
  const next=button('加载更多回复',()=>loadReplies(true));next.hidden=true;
  const open=button('查看回复（'+post.replies+'）',()=>{
   list.hidden=!list.hidden;open.setAttribute('aria-expanded',String(!list.hidden));
   open.textContent=(list.hidden?'查看回复（':'收起回复（')+post.replies+'）';
   if(!list.hidden)void loadReplies();
  });
  open.setAttribute('aria-expanded','false');let cursor=null,repliesBusy=false;
  async function loadReplies(append=false){
   if(repliesBusy)return;
   const prior=append?cursor:null,key=previewKey(post.id,prior),saved=previews.get(key);
   let painted=[];
   repliesBusy=true;note.textContent=saved?'显示上次回复，正在刷新…':'加载回复中…';next.disabled=true;
   if(saved){
    if(!append)output.replaceChildren();
    painted=saved.items.map(row=>card(row,true,true));output.append(...painted);
   }
   try{
    const v=await read(post.id,prior);
    if(!append)output.replaceChildren();
    else painted.forEach(n=>n.remove());
    for(const row of v.items)output.append(card(row,true));
    cursor=v.items.at(-1)??null;next.hidden=!v.has_more;
    note.textContent=output.children.length?'':'还没有回复。';
   }catch(e){
    if(append||!previews.get(key))painted.forEach(n=>n.remove());
    note.textContent=saved&&painted.some(n=>n.isConnected)?'未能刷新，显示上次回复。':e.message;
    next.hidden=false;
   }
   finally{next.disabled=false;repliesBusy=false;}
  }
  if(highlight===post.id&&replyTarget){list.hidden=false;open.setAttribute('aria-expanded','true');open.textContent='收起回复（'+post.replies+'）';void loadReplies().then(()=>document.getElementById('post-'+replyTarget)?.scrollIntoView({block:'center'}));}
  post.refresh=async()=>{post.replies++;list.hidden=false;open.setAttribute('aria-expanded','true');open.textContent='收起回复（'+post.replies+'）';await loadReplies();};
  const reply=button('回复',()=>compose(post));reply.disabled=preview;
  actions.append(reply,open);
  if(!preview){
   const edit=button('修改',()=>void openOwnerEdit(post,item));
   edit.dataset.momentEdit='';edit.hidden=!canOwnerEdit;actions.append(edit);
  }
  list.append(output,note,next);item.append(list);
 }
 return item;
}
function cursorValid(row){
 return !!(row&&typeof row.id==='string'&&/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(row.id)&&
    typeof row.created_at==='string'&&Number.isFinite(Date.parse(row.created_at)));
}
function after(row,prior){
 if(!prior)return true;
 const millis=Date.parse(row.created_at)-Date.parse(prior.created_at);
 if(millis)return millis<0;
 // Supabase timestamps can differ below JavaScript's millisecond precision.
 const micros=t=>(/\.(\d+)/.exec(t)?.[1]??'').padEnd(6,'0').slice(3,6);
 const left=micros(row.created_at),right=micros(prior.created_at);
 return left===right?row.id<prior.id:left<right;
}
function primeCache(){
 const rows=[],seen=new Set();let prior=null;
 for(let i=0;i<FIRST_COUNT;i++){
  const pack=previews.get(previewKey(null,prior,true)),row=pack?.items?.[0];
  if(!cursorValid(row)||seen.has(row.id)||!after(row,prior))break;
  rows.push(row);seen.add(row.id);prior=row;
  if(!pack.has_more)break;
 }
 if(!rows.length){
  const old=previews.get(previewKey(null,null));
  for(const row of old?.items?.slice(0,FIRST_COUNT)??[]){
   if(!cursorValid(row)||seen.has(row.id)||!after(row,prior))break;
   rows.push(row);seen.add(row.id);prior=row;
  }
 }
 feed.append(...rows.map(row=>card(row,false,true)));return rows;
}
function setControls(){
 more.hidden=highlight?!retryFirst:!canMore&&!retryFirst;
 more.disabled=loading;
 more.textContent=retryFirst?'重新加载':retryMore?'重试加载更多':'加载下一条动态';
}
async function load(append=false){
 if(append){if(loading||!canMore||highlight)return;}else{
  feedAbort?.abort();feedAbort=new AbortController();feedRun++;
  mainCursor=null;canMore=false;retryFirst=false;initialCount=0;armed=false;topSeen=-1;lastY=window.scrollY;lastIntent=0;shown=new Set();
  feed.replaceChildren();
 }
 const run=feedRun,signal=feedAbort.signal,note=$('feed-status');
 let cached=append||highlight?[]:primeCache();
 loading=true;retryFirst=retryMore=false;setControls();
 note.textContent=cached.length?'显示上次动态，正在刷新…':'加载中…';
 try{
  if(highlight){
   const result=await mediaRead('?post='+encodeURIComponent(highlight));
   if(run!==feedRun)return;
   signedIn=result.signed_in;$('who').textContent='正在查看一条动态。';
   feed.replaceChildren(card(result.item));note.textContent='';return;
  }
  const count=append?1:FIRST_COUNT;
  for(let i=0;i<count;i++){
   const prior=mainCursor;
   const data=await read(null,prior,{single:true,run,signal});
   if(run!==feedRun)return;
   const row=data.items[0];
   if(!row){canMore=false;while(feed.children.length>initialCount&&!append)feed.lastElementChild.remove();break;}
   if(!cursorValid(row)||!after(row,prior)||shown.has(row.id)){canMore=false;throw Error('动态顺序有变化，请重新加载。');}
   const fresh=card(row);
   if(!append&&cached[i]?.id===row.id){feed.children[i].replaceWith(fresh);}
   else if(!append&&cached.length>i){
    while(feed.children.length>i)feed.lastElementChild.remove();cached=cached.slice(0,i);
    feed.append(fresh);
   }else feed.append(fresh);
   shown.add(row.id);mainCursor=row;canMore=data.has_more===true;
   if(!append)initialCount++;
   if(!canMore){while(!append&&feed.children.length>initialCount)feed.lastElementChild.remove();break;}
  }
  note.textContent=feed.children.length?'':'还没有动态。来发第一条吧。';
 }catch(e){
  if(run!==feedRun)return;
  if(!append){
   if([401,403,404,410].includes(e.http)){
    while(feed.children.length>initialCount)feed.lastElementChild.remove();
    cached=cached.slice(0,initialCount);
   }
   const retained=cached.length>initialCount;
   if(retained){
    for(const row of cached)shown.add(row.id);
    mainCursor=cached.at(-1);
    canMore=!!previews.get(previewKey(null,mainCursor,true))?.items?.length;
   }
   retryFirst=!retained||!canMore;
   note.textContent=retained?'未能刷新，显示已加载动态和本机缓存。':e.message;
  }else{
   const fallback=previews.get(previewKey(null,mainCursor,true)),row=fallback?.items?.[0];
   if(cursorValid(row)&&after(row,mainCursor)&&!shown.has(row.id)){
    feed.append(card(row,false,true));shown.add(row.id);mainCursor=row;canMore=fallback.has_more===true;
    note.textContent='暂未同步 · 当前显示本机缓存';
   }else{
    canMore=true;retryMore=true;note.textContent=e.message;
   }
  }
 }finally{
  if(run===feedRun){
   loading=false;
   if(!append&&!highlight){armed=true;lastY=window.scrollY;topSeen=advancedThrough();}
   setControls();
  }
 }
}
function advancedThrough(){
 // A post counts once its bottom passes a reading line near the top.
 // This follows the actual card height instead of counting every wheel tick.
 const readingLine=Math.min(140,window.innerHeight*.27),cards=feed.children;
 let lo=0,hi=cards.length;
 while(lo<hi){const mid=(lo+hi)>>1;if(cards[mid].getBoundingClientRect().bottom<=readingLine)lo=mid+1;else hi=mid;}
 return lo-1;
}
function onScroll(){
 if(scrollFrame)return;
 scrollFrame=requestAnimationFrame(()=>{
  scrollFrame=0;
  const y=window.scrollY,down=y>lastY;lastY=y;
  if(!armed||!down||retryFirst||!canMore||performance.now()-lastIntent>1000)return;
  const seen=advancedThrough();
  if(seen<=topSeen)return;
  // No queued catch-up: scrolling back or stopping never loads more.
  topSeen=seen;
  if(!loading)void load(true);
 });
}
const intent=()=>{lastIntent=performance.now();};
for(const event of ['wheel','touchmove','pointerdown','pointerup'])window.addEventListener(event,intent,{passive:true});
window.addEventListener('keydown',e=>{if(['ArrowDown','PageDown','End',' '].includes(e.key))intent();});
window.addEventListener('scroll',onScroll,{passive:true});
more.onclick=()=>load(!retryFirst&&Boolean(mainCursor));
form.onsubmit=async e=>{
 e.preventDefault();if(submitting)return;
 const value=textarea.value.trim(),chosen=target?[]:[...files.files];if(!value&&!chosen.length){$('write-status').textContent='写点内容或添加一张照片再发。';return;}
 const parent=target,id=draftId,send=form.querySelector('button[type=submit]');
 submitting=true;send.disabled=true;$('dismiss-write').disabled=true;$('write-status').textContent='正在发表…';
 try{
  let saved;
  if(chosen.length){
   if(chosen.length>3)throw Error('一条动态最多放 3 张。');
   const encoded=[];
   for(const image of chosen)encoded.push(await photoPayload(image));
   saved=await rpc({action:'post',id,body:value,photos:encoded},mediaRoot);
  }else saved=await rpc({action:'post',id,parent:parent?.id??null,body:value});
  writer.close();
  if(parent)await parent.refresh();else await load();
  if(saved?.status==='pending')$('feed-status').textContent='动态已提交审核，通过后才会公开。你可以在个人中心查看进度。';
  if(saved?.status==='published')$('feed-status').textContent='动态图文已发表。';
 }catch(err){
  if(err.http===401){signedIn=false;needLogin();}
  else $('write-status').textContent=err.message;
 }finally{submitting=false;send.disabled=false;$('dismiss-write').disabled=false;}
};
void load();void setupReview(true);void setupOwnerAccess();
window.addEventListener('pageshow',event=>{
 if(!event.persisted)return;
 // Returning via Back can restore the old DOM after a logout on another page.
 signedIn=null;mainCursor=null;feed.replaceChildren();
 if(login.open)login.close();
 denyReview();setOwnerAccess(false);void load();void setupReview(true);void setupOwnerAccess();
});
