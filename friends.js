const $=id=>document.getElementById(id),feed=$('feed'),more=$('more');
const login=$('needs-login'),writer=$('writer'),form=$('write-form'),textarea=$('post-body');
const dt=new Intl.DateTimeFormat('zh-CN',{timeZone:'Asia/Shanghai',month:'numeric',day:'numeric',hour:'2-digit',minute:'2-digit'});
let signedIn=false,mainCursor=null,loading=false,target=null,draftId=null,submitting=false;
function newNode(tag,classes='',text){
 const n=document.createElement(tag);if(classes)n.className=classes;if(text!==undefined)n.textContent=text;return n;
}
function button(text,fn){
 const b=newNode('button','',text);b.type='button';b.onclick=fn;return b;
}
async function rpc(data){
 const response=await fetch('/api/friends',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data),cache:'no-store',signal:AbortSignal.timeout(12000)});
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
 if(signedIn)return true;needLogin();return false;
}
function compose(post){
 if(!ensure())return;
 target=post;draftId=crypto.randomUUID();textarea.value='';$('write-status').textContent='';
 $('writer-title').textContent=post?'回复 '+post.nickname:'发条动态';
 writer.showModal();textarea.focus();
}
$('publish').onclick=()=>compose(null);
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
 const item=newNode('article',isReply?'reply':'post');
 const meta=newNode('div','post-meta');
 const when=newNode('time','',dt.format(new Date(post.created_at)));when.dateTime=post.created_at;
 meta.append(newNode('strong','',post.nickname),when);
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
 item.append(meta,newNode('p','post-body',post.body),actions);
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
  post.refresh=async()=>{post.replies++;list.hidden=false;open.setAttribute('aria-expanded','true');open.textContent='收起回复（'+post.replies+'）';await loadReplies();};
  actions.append(button('回复',()=>compose(post)),open);
  list.append(output,note,next);item.append(list);
 }
 return item;
}
async function load(append=false){
 if(loading)return;loading=true;more.disabled=true;$('feed-status').textContent='加载中…';
 try{
  const data=await read(null,append?mainCursor:null);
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
 const value=textarea.value.trim();if(!value){$('write-status').textContent='请先写点内容。';return;}
 const parent=target,id=draftId,send=form.querySelector('button[type=submit]');
 submitting=true;send.disabled=true;$('dismiss-write').disabled=true;$('write-status').textContent='正在发表…';
 try{
  await rpc({action:'post',id,parent:parent?.id??null,body:value});
  writer.close();
  if(parent)await parent.refresh();else await load();
 }catch(err){
  if(err.http===401){signedIn=false;needLogin();}
  else $('write-status').textContent=err.message;
 }finally{submitting=false;send.disabled=false;$('dismiss-write').disabled=false;}
};
void load();
window.addEventListener('pageshow',event=>{
 if(!event.persisted)return;
 // Returning via Back can restore the old DOM after a logout on another page.
 signedIn=false;
 void load();
});
