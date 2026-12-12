const make=(tag,text='')=>Object.assign(document.createElement(tag),{textContent:text});
const interactive='button:not(.dm-chat-photo),a,input,textarea,select,audio,video,[contenteditable]';
export const isRecalled=x=>Boolean(x?.recalled_at);
export function quoteText(row){
 if(!row)return '原消息不可用';
 if(isRecalled(row))return '消息已撤回';
 return (row.actionText??row.body??'').replace(/\s+/gu,' ').trim().slice(0,100)||'语音消息';
}
export function drawMessageMeta(node,row,{lookup=()=>null,author=x=>x.mine?'你':'对方',onFind=()=>{}}={}){
 node.querySelector(':scope > .msg-quote')?.remove();node.querySelector(':scope > .msg-edited')?.remove();
 if(isRecalled(row))return;
 if(row.reply_to_id){
  const target=lookup(row.reply_to_id);
  const preview=target?quoteText(target):typeof row.reply_preview==='string'?row.reply_preview.slice(0,100):'原消息不可用';
  const quote=make('button',(target?author(target)+'：':'')+preview);quote.type='button';quote.className='msg-quote';
  quote.setAttribute('aria-label','定位回复的消息：'+preview);
  quote.addEventListener('click',()=>onFind(row.reply_to_id));node.prepend(quote);
 }
 if(row.edited_at){const edited=make('span','已编辑');edited.className='msg-edited';node.append(edited);}
}
export function markRecalled(node,row,{author=x=>x.mine?'你':'对方',original,onRecover}={}){
 node.classList.add('msg-recalled');node.replaceChildren(make('span',row.mine?'你撤回了一条消息':author(row)+' 撤回了一条消息'));
 if(row.mine&&original&&onRecover){const b=make('button','重新编辑');b.type='button';b.addEventListener('click',()=>onRecover(original));node.append(b);}
}
export function findMessage(root,id){
 const el=[...root.querySelectorAll('[data-message-id]')].find(el=>el.dataset.messageId===id);
 if(!el)return false;
 el.scrollIntoView({block:'center',behavior:matchMedia('(prefers-reduced-motion: reduce)').matches?'instant':'smooth'});
 el.classList.remove('msg-found');requestAnimationFrame(()=>el.classList.add('msg-found'));return true;
}
async function copy(text){
 try{await navigator.clipboard.writeText(text);return;}catch{}
 const box=make('textarea');box.value=text;box.readOnly=true;box.className='msg-copy-helper';document.body.append(box);
 try{box.select();if(!document.execCommand('copy'))throw Error();}finally{box.remove();}
}
export function installMessageActions({root,input,composer=input.parentElement,lookup,author=x=>x.mine?'你':'对方',canMutate=x=>x.mine===true,canCompose=()=>!input.disabled,change,note=()=>{}}){
 let draft=null,menu=null,touch=null,swallow=null;
 const preview=make('div');preview.className='msg-draft';preview.hidden=true;
 const desc=make('span'),cancel=make('button','×');cancel.type='button';cancel.setAttribute('aria-label','取消引用或编辑');
 preview.append(desc,cancel);composer.prepend(preview);
 function clear(){draft=null;preview.hidden=true;}
 function reset(){clear();cancelTouch();close(false);}
 cancel.addEventListener('click',()=>clear());
 function choose(row,kind){
  if(!canCompose())return;
  draft={id:row.id,kind};desc.textContent=kind==='reply'?'回复 '+author(row)+'：'+quoteText(row):'正在编辑消息';
  preview.hidden=false;if(kind==='edit')input.value=row.body;
  input.focus();if(kind==='edit')input.setSelectionRange(input.value.length,input.value.length);
 }
 function recover(body){if(!canCompose())return;clear();input.value=body;input.focus();}
 function hit(target){const n=target?.closest?.('[data-message-id]');return n&&root.contains(n)?n:null;}
 function close(refocus){if(!menu)return;const el=menu;menu=null;el.remove();if(refocus&&el.origin?.isConnected)el.origin.focus({preventScroll:true});}
 function open(origin,x,y){
  close(false);const row=lookup(origin.dataset.messageId);if(!row||isRecalled(row))return false;
  const panel=make('div');menu=panel;panel.origin=origin;panel.className='msg-menu';panel.setAttribute('role','menu');panel.setAttribute('aria-label','消息操作');
  const choices=[];
  if((row.actionText??row.body)?.trim())choices.push(['♧','复制',async current=>{await copy(current.actionText??current.body);note('已复制。');}]);
  if(canCompose()&&row.id)choices.push(['↪','回复',current=>choose(current,'reply')]);
  if(canMutate(row)&&canCompose()&&typeof row.body==='string'){
   choices.push(['✎','编辑',current=>choose(current,'edit')],['↶','撤回',current=>change('recall',current)]);
  }
  if(!choices.length){menu=null;return false;}
  for(const [icon,label,run] of choices){
   const b=make('button');b.type='button';b.setAttribute('role','menuitem');const shape=make('span',icon);shape.setAttribute('aria-hidden','true');b.append(shape,make('span',label));
   b.addEventListener('click',()=>{close(false);const current=lookup(row.id);if(!current||isRecalled(current))return;
    if((label==='编辑'||label==='撤回')&&!canMutate(current))return;
    Promise.resolve().then(()=>run(current)).catch(e=>note(e?.message||'操作未完成，请重试。'));
   });panel.append(b);
  }
  if(origin.tabIndex<0)origin.tabIndex=0;
  document.body.append(panel);const r=panel.getBoundingClientRect(),width=document.documentElement.clientWidth,height=document.documentElement.clientHeight;
  panel.style.left=Math.max(6,Math.min(x-width*.04,width-r.width-6))+'px';panel.style.top=Math.max(6,Math.min(y-r.height-8,height-r.height-6))+'px';
  panel.firstElementChild.focus({preventScroll:true});return true;
 }
 root.addEventListener('contextmenu',e=>{const origin=hit(e.target);if(origin&&!e.target.closest(interactive)&&open(origin,e.clientX,e.clientY))e.preventDefault();});
 root.addEventListener('keydown',e=>{if(e.defaultPrevented||e.target.closest(interactive)||!(e.key==='ContextMenu'||(e.shiftKey&&e.key==='F10')))return;
  const origin=hit(e.target);if(origin){const r=origin.getBoundingClientRect();if(open(origin,r.left,r.top))e.preventDefault();}
 });
 function cancelTouch(){if(touch){clearTimeout(touch.timer);touch=null;}}
 root.addEventListener('pointerdown',e=>{if(e.pointerType==='mouse'||e.button!==0||e.target.closest(interactive))return;
  const origin=hit(e.target);if(!origin)return;cancelTouch();const {clientX:x,clientY:y,pointerId:id}=e;
  const next={x,y,id,timer:setTimeout(()=>{if(touch!==next)return;if(open(origin,x,y))swallow={origin,until:Date.now()+750};touch=null;},520)};touch=next;
 });
 document.addEventListener('pointermove',e=>{if(touch?.id===e.pointerId&&Math.hypot(e.clientX-touch.x,e.clientY-touch.y)>10)cancelTouch();},{passive:true});
 for(const n of ['pointerup','pointercancel'])document.addEventListener(n,e=>{if(touch?.id===e.pointerId)cancelTouch();},{passive:true});
 root.addEventListener('click',e=>{if(swallow&&Date.now()<swallow.until&&swallow.origin.contains(e.target)){e.preventDefault();e.stopImmediatePropagation();swallow=null;}},true);
 document.addEventListener('pointerdown',e=>{if(menu&&!menu.contains(e.target))close(false);},true);
 document.addEventListener('keydown',e=>{
  if(!menu)return;
  if(e.key==='Escape'){e.preventDefault();e.stopPropagation();close(true);return;}
  if(e.key==='Tab'){close(false);return;}
  if(!['ArrowLeft','ArrowRight','ArrowUp','ArrowDown'].includes(e.key))return;
  e.preventDefault();const opts=[...menu.children],i=opts.indexOf(document.activeElement),dir=['ArrowRight','ArrowDown'].includes(e.key)?1:-1;
  opts[(i+dir+opts.length)%opts.length].focus();
 },true);
 window.addEventListener('resize',()=>close(false));root.addEventListener('scroll',()=>{cancelTouch();if(menu&&!swallow)close(false);},{passive:true,capture:true});
 return {clear,reset,recover,get draft(){return draft;}};
}
