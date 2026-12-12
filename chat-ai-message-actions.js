import {installMessageActions,drawMessageMeta,findMessage,markRecalled,isRecalled,quoteText} from '/chat-message-actions.js?v=1';
const uuid=/^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i;
const after=(a,b)=>Date.parse(a.created_at)-Date.parse(b.created_at)||(a.id<b.id?-1:a.id>b.id?1:0);
const api=(peer)=>'/api/direct-messages?'+new URLSearchParams({ai_sessions:'1',peer});
const revision=r=>Date.parse(r?.recalled_at||r?.edited_at||r?.created_at)||0;
const newer=(local,remote)=>!local||(!local.pending&&(!local.recalled_at||Boolean(remote.recalled_at))&&revision(remote)>=revision(local));
const jsonHeaders={'Content-Type':'application/json'};
const clean=x=>x&&typeof x.id==='string'&&uuid.test(x.id)&&typeof x.body==='string'&&x.body.length<=24000&&typeof x.mine==='boolean'&&Number.isFinite(Date.parse(x.created_at));
async function account(){
 try{
  const r=await fetch('/api/cloud-session',{method:'PUT',headers:jsonHeaders,credentials:'same-origin',cache:'no-store',
   body:JSON.stringify({action:'bowen_account',args:{}}),signal:AbortSignal.timeout(3500)});
  if([401,403].includes(r.status))return '';
  if(!r.ok)return null;
  const x=await r.json();return typeof x.username==='string'&&/^\w{3,32}$/.test(x.username)?x.username.toLowerCase():'';
 }catch{return null;}
}
export function installAiMessageActions({peer,root,input,composer,render,busy,assistant,note}){
 let rows=new Map(),visible=new Map(),originals=new Map(),scope=undefined,initializing=null,queue=Promise.resolve(),operations=new Map(),activeMutations=new Set(),run=0,next=null;
 const author=r=>r.mine?'你':assistant;
 const index=id=>rows.get(id);
 function trim(){
  const excess=[...rows.values()].sort(after).slice(0,Math.max(0,rows.size-45));
  for(const r of excess){rows.delete(r.id);visible.get(r.id)?.remove();visible.delete(r.id);originals.delete(r.id);}
 }
 const context=()=>[...rows.values()].filter(x=>!x.local_only&&!isRecalled(x)).sort(after).slice(-8).map(x=>({role:x.mine?'user':'assistant',content:x.body}));
 function snapshot(){
  if(scope===undefined)return;
  try{sessionStorage.setItem('bowen-message-actions:'+peer+':'+scope,JSON.stringify([...rows.values()].filter(x=>!x.local_only).sort(after).slice(-45)));}catch{}
 }
 function decorate(node,row){
  node.dataset.messageId=row.id;node.tabIndex=0;
  if(isRecalled(row)){markRecalled(node,row,{author,original:originals.get(row.id),onRecover:actions.recover});return;}
  drawMessageMeta(node,row,{lookup:index,author,onFind:id=>{if(!findMessage(root,id))note('原消息不在当前记录里。');}});
 }
 function mount(row){
  let node;
  if(visible.has(row.id)){
   node=visible.get(row.id);
   if(!node.isConnected){visible.delete(row.id);return mount(row);}
   const before=node.querySelector(':scope > p');
   if(!isRecalled(row)&&before&&before.textContent!==row.body&&!row.local_only)before.textContent=row.body;
  } else{
   node=render(row);if(!node)return;visible.set(row.id,node);
   const previous=[...visible.keys()].filter(k=>k!==row.id&&rows.has(k)&&visible.get(k).isConnected&&after(rows.get(k),row)>0).sort((a,b)=>after(rows.get(a),rows.get(b)))[0];
   if(previous)visible.get(previous).before(node);
  }
  decorate(node,row);return node;
 }
 function add(body,mine,node,options={}){
  const r={id:crypto.randomUUID(),body,mine,created_at:new Date().toISOString(),...(next&&mine?{reply_to_id:next}:{}),...(options.localOnly?{local_only:true}:{}),...(options.actionText?{actionText:options.actionText}:{})};
  if(mine)next=null;
  rows.set(r.id,r);visible.set(r.id,node);decorate(node,r);trim();snapshot();
  if(!r.local_only&&scope)backgroundAppend(r,scope);
  return r;
 }
 async function request(payload){
  const r=await fetch(api(peer),{credentials:'same-origin',cache:'no-store',signal:AbortSignal.timeout(6500),
    ...(payload?{method:'POST',headers:jsonHeaders,body:JSON.stringify(payload)}:{})});
  const data=await r.json().catch(()=>null);
  if(!r.ok||!data)throw Error(data?.error||'暂时不能同步聊天记录。');
  return data;
 }
 function backgroundAppend(row,owner){
  row.pending=true;
  const task=queue.catch(()=>{}).then(async()=>{
   if(scope!==owner||await account()!==owner)throw Error('登录状态已变化。');
   const result=await request({id:row.id,peer,body:row.body,mine:row.mine,...(row.reply_to_id?{reply_to_id:row.reply_to_id}:{})});
   if(!clean({...row,created_at:result.created_at}))throw Error('未收到同步确认。');
   row.created_at=result.created_at;row.pending=false;
   if(scope===owner)snapshot();
  });
  queue=task;operations.set(row.id,task);
  task.catch(()=>{row.pending=false;if(scope===owner){row.unsynced=true;snapshot();}}).finally(()=>operations.delete(row.id));
 }
 async function ready({active=false}={}){
  if(active&&(!scope||document.hidden||busy()))return;
  if(initializing)return initializing;
  const epoch=run;
  initializing=(async()=>{
   const owner=await account(),key=owner===null?scope??'':owner;
   if(epoch!==run)return;
   if(scope!==key){
    scope=key;rows.clear();originals.clear();actions.reset();
    for(const n of visible.values())n.remove();
    visible.clear();
    try{const saved=JSON.parse(sessionStorage.getItem('bowen-message-actions:'+peer+':'+key)||'[]');for(const x of saved)if(clean(x))rows.set(x.id,{...x,pending:false});}catch{}
   }
   const prior=new Set(rows.keys());
   if(key&&owner===key)try{
    const result=await request();
    if(epoch!==run||scope!==key)return;
    for(const x of (Array.isArray(result.messages)?result.messages:[]))if(clean(x)&&newer(rows.get(x.id),x))rows.set(x.id,x);
    for(const change of (Array.isArray(result.changes)?result.changes:[])){
     const local=rows.get(change?.id);
     if(!local)continue;
     const x={...local,...change};
     if(clean(x)&&newer(local,x))rows.set(x.id,x);
    }
   }catch{}
   if(epoch!==run)return;
   trim();for(const x of [...rows.values()].sort(after))mount(x);
   if([...rows.keys()].some(id=>!prior.has(id)))root.scrollTop=root.scrollHeight;
   snapshot();
  })().finally(()=>{if(epoch===run)initializing=null;});
  return initializing;
 }
 async function mutate(action,row,body){
  if(!row?.mine||isRecalled(row)||row.local_only||activeMutations.has(row.id))throw Error('只能修改自己发出的消息。');
  activeMutations.add(row.id);
  try {
  const release=operations.get(row.id);if(release)await release.catch(()=>{});
  const saved=scope,epoch=run;
  let updated;
  if(saved&&!row.unsynced){
   if(await account()!==saved)throw Error('登录已变化，请刷新。');
   const ack=await request({action,peer,message_id:row.id,...(action==='edit'?{body}:{})});
   updated=ack.message;
  }
  if(saved!==scope||epoch!==run)return;
  if(action==='recall'){originals.set(row.id,row.body);if(originals.size>20)originals.delete(originals.keys().next().value);}
  const next=clean(updated)?updated:{...row,...(action==='edit'?{body,edited_at:new Date().toISOString()}:{body:'消息已撤回',recalled_at:new Date().toISOString()})};
  rows.set(row.id,next);mount(next);
  for(const dependent of rows.values())if(dependent.reply_to_id===row.id)mount(dependent);
  snapshot();if(actions.draft?.id===row.id)actions.clear();
  } finally {activeMutations.delete(row.id);}
 }
 const actions=installMessageActions({root,input,composer,lookup:index,author,
  canCompose:()=>!busy(),canMutate:x=>x.mine&&!x.local_only,change:mutate,note});
 async function submit(message,draft=actions.draft){
  if(scope===undefined)await ready();
  if(draft?.kind==='edit'){
   await mutate('edit',index(draft.id),message);
   input.value='';return {handled:true};
  }
  if(draft?.kind==='reply'){next=draft.id;actions.clear();return{handled:false,quote:quoteText(index(next))};}
  return{handled:false};
 }
 function resetView(){
  run++;initializing=null;visible.clear();actions.reset();next=null;
 }
 window.addEventListener('focus',()=>void ready());
 document.addEventListener('visibilitychange',()=>{if(!document.hidden)void ready();});
 const pulse=window.setInterval(()=>void ready({active:true}),4200);
 window.addEventListener('pagehide',e=>{if(!e.persisted)window.clearInterval(pulse);});
 return {add,submit,ready,resetView,context};
}

