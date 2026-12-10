import {profileName} from '/chat-identity.js?v=1';
const $=id=>document.getElementById(id),feed=$('feed'),more=$('more');
const login=$('needs-login'),writer=$('writer'),form=$('write-form'),textarea=$('post-body');
const selected=new URLSearchParams(location.search),highlight=selected.get('post'),replyTarget=selected.get('reply');
const review=$('friend-photo-review'),reviewOpen=$('open-photo-review'),files=$('friend-files');
const dt=new Intl.DateTimeFormat('zh-CN',{timeZone:'Asia/Shanghai',month:'numeric',day:'numeric',hour:'2-digit',minute:'2-digit'});
let signedIn=null,mainCursor=null,loading=false,target=null,draftId=null,submitting=false;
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
const stateLabel={pending:'待审核',published:'已公开',rejected:'未通过',hidden:'已隐藏'};
async function loadReview(open=true){
 review.hidden=!open;reviewOpen.setAttribute('aria-expanded',String(open));
 if(!open)return;
 const box=$('friend-review-items'),note=$('friend-review-status');note.textContent='正在加载待审核动态…';
 try{
  const {items}=await mediaRead('?mode=review');box.replaceChildren();
  for(const p of items){
   const x=newNode('article','post'),h=profileName(p.username,p.nickname,{avatar:true}),commands=newNode('div','post-actions');
   x.append(h,newNode('p','review-state',stateLabel[p.status]||''),newNode('p','post-body',p.body),photos(p.photos),commands);
   const action=(label,status)=>button(label,async()=>{
    for(const b of commands.querySelectorAll('button'))b.disabled=true;
    try{await rpc({action:'review',id:p.id,status},mediaRoot);await loadReview();await load();window.dispatchEvent(new Event('bowen:notices-refresh'));}
    catch(e){note.textContent=e.message;for(const b of commands.querySelectorAll('button'))b.disabled=false;}
   });
   if(p.status==='pending')commands.append(action('通过并发布','published'),action('拒绝发布','rejected'));
   if(p.status==='published')commands.append(action('隐藏动态','hidden'));
   box.append(x);
  }
  note.textContent=items.length?'':'目前没有待处理的照片。';
 }catch(e){note.textContent=e.message;}
}
async function setupReview(){
 try{await mediaRead('?mode=review');reviewOpen.hidden=false;if(selected.has('review')){await loadReview();review.scrollIntoView({block:'start'});}}
 catch{review.hidden=true;reviewOpen.hidden=true;}
}
reviewOpen.onclick=()=>loadReview(review.hidden);
async function photoPayload(file){
 if(file.size>20000000)throw new Error('单张原图不能超过 20 MB。');
 let bitmap;
 try{bitmap=await createImageBitmap(file);}catch{throw new Error('无法读取图片，请改用 JPG、PNG 或 WebP。');}
 try{
  const canvas=document.createElement('canvas'),budget=1800;
  for(const factor of [1,.83,.62]){
   const scale=Math.min(1,budget*factor/Math.max(bitmap.width,bitmap.height));
   canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
   const ctx=canvas.getContext('2d',{alpha:false});ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);
   const data=canvas.toDataURL('image/jpeg',.8).split(',')[1];if(data?.length<=1000000)return data;
  }
  throw new Error('照片压缩后仍然太大，请换一张。');
 }finally{bitmap.close();}
}
function read(parent,cursor){
 const q=new URLSearchParams();
 if(parent)q.set('parent',parent);
 if(cursor){q.set('before',cursor.created_at);q.set('prior',cursor.id);}
 return fetch('/api/friends'+(q.size?'?'+q:''),{cache:'no-store',signal:AbortSignal.timeout(10000)}).then(async r=>{
  const data=await r.json().catch(()=>null);if(!r.ok||!Array.isArray(data?.items))throw Error(data?.error||'暂时没加载出来。');
  signedIn=data.signed_in;
  $('who').textContent=signedIn?'聊点什么？':'游客可以浏览，登录后可以互动。';
  return data;
 });
}
function card(post,isReply=false){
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
 like.setAttribute('aria-pressed',String(post.liked));actions.append(like);
 item.append(meta);if(post.body)item.append(newNode('p','post-body',post.body));if(!isReply&&post.photos?.length)item.append(photos(post.photos));item.append(actions);
 if(!isReply){
  const list=newNode('div','replies');list.hidden=true;
  const output=newNode('div'),note=newNode('p','muted');
  const next=button('加载更多回复',()=>loadReplies(true));next.hidden=true;
  const open=button('查看回复（'+post.replies+'）',()=>{
   list.hidden=!list.hidden;open.setAttribute('aria-expanded',String(!list.hidden));
   open.textContent=(list.hidden?'查看回复（':'收起回复（')+post.replies+'）';
   if(!list.hidden&&!loaded)void loadReplies();
  });
  open.setAttribute('aria-expanded','false');let cursor=null,loaded=false,repliesBusy=false;
  async function loadReplies(append=false){
   if(repliesBusy)return;
   repliesBusy=true;note.textContent='加载回复中…';next.disabled=true;
   try{
    const v=await read(post.id,append?cursor:null);
    if(!append)output.replaceChildren();
    for(const row of v.items)output.append(card(row,true));
    cursor=v.items.at(-1)??null;loaded=true;next.hidden=!v.has_more;
    note.textContent=output.children.length?'':'还没有回复。';
   }catch(e){note.textContent=e.message;next.hidden=false;}
   finally{next.disabled=false;repliesBusy=false;}
  }
  if(highlight===post.id&&replyTarget){list.hidden=false;open.setAttribute('aria-expanded','true');open.textContent='收起回复（'+post.replies+'）';void loadReplies().then(()=>document.getElementById('post-'+replyTarget)?.scrollIntoView({block:'center'}));}
  post.refresh=async()=>{post.replies++;list.hidden=false;open.setAttribute('aria-expanded','true');open.textContent='收起回复（'+post.replies+'）';await loadReplies();};
  actions.append(button('回复',()=>compose(post)),open);
  list.append(output,note,next);item.append(list);
 }
 return item;
}
async function load(append=false){
 if(loading)return;loading=true;more.disabled=true;$('feed-status').textContent='加载中…';
 try{
  const data=highlight&&!append?await mediaRead('?post='+encodeURIComponent(highlight)).then(result=>{signedIn=result.signed_in;$('who').textContent='正在查看一条动态。';return {items:[result.item],has_more:false};}):await read(null,append?mainCursor:null);
  if(!append)feed.replaceChildren();
  for(const row of data.items)feed.append(card(row));
  mainCursor=data.items.at(-1)??null;more.textContent='加载更多动态';more.hidden=!data.has_more;
  $('feed-status').textContent=feed.children.length?'':'还没有动态。来发第一条吧。';
 }catch(e){$('feed-status').textContent=e.message;more.textContent=mainCursor?'重试加载更多':'重新加载';more.hidden=false;}
 finally{more.disabled=false;loading=false;}
}
more.onclick=()=>load(Boolean(mainCursor));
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
  if(saved?.status==='pending')$('feed-status').textContent='照片已提交审核，通过后才会公开。你可以在个人中心查看进度。';
  if(saved?.status==='published')$('feed-status').textContent='动态图文已发表。';
 }catch(err){
  if(err.http===401){signedIn=false;needLogin();}
  else $('write-status').textContent=err.message;
 }finally{submitting=false;send.disabled=false;$('dismiss-write').disabled=false;}
};
void load();void setupReview();
window.addEventListener('pageshow',event=>{
 if(!event.persisted)return;
 // Returning via Back can restore the old DOM after a logout on another page.
 signedIn=null;
 if(login.open)login.close();
 void load();void setupReview();
});
