const $=id=>document.getElementById(id);
const make=(tag,text,classes)=>{const el=document.createElement(tag);if(text!==undefined)el.textContent=text;if(classes)el.className=classes;return el;};
const asDay=d=>new Date(d.getFullYear(),d.getMonth(),d.getDate(),12);
const key=d=>[d.getFullYear(),String(d.getMonth()+1).padStart(2,'0'),String(d.getDate()).padStart(2,'0')].join('-');
const monthOf=d=>new Date(d.getFullYear(),d.getMonth(),1,12);
const longDate=new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'long',day:'numeric',weekday:'long'});
const dateOnly=new Intl.DateTimeFormat('zh-CN',{month:'long',day:'numeric',weekday:'long'});
const monthLabel=new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'long'});
const cloudView = {
 loading:['正在连接云端','正在确认账号与备份状态。','正在加载备忘','连接完成后，这里会显示对应日期的云端内容。'],
 login:['登录后查看','登录同一个潼Chat账号，查看已备份的内容。','尚未登录','登录之后，就能在这里查看云端备忘。'],
 disabled:['云备份暂未开放','本机日历不受影响，可继续在客户端使用。','云端备忘暂不可用','客户端上的本机备忘仍可正常使用。'],
 inactive:['尚未开通云备份','只有备份到云端的内容才会显示。','还没有云端备忘','可在潼Chat客户端开通并备份。'],
 expired:['云备份已到期','可在客户端重新开通；本机备忘不受影响。','云备份已到期','重新开通后即可查看云端备忘。'],
 active:['已连接云备份','这里显示上次备份的内容，提醒由客户端处理。','这一天没有备忘','可以选择其他日期，或在客户端添加并备份。'],
 error:['暂时无法连接云端','请稍后刷新重试，本机备忘不受影响。','暂时无法查看备忘','点击上方「刷新」重新连接。']
};
const colors=new Set(["purple","blue","green","amber","pink","gray"]);
const supported=d=>d.getFullYear()>=1900&&d.getFullYear()<=2199;
let today=asDay(new Date()),selected=today,month=monthOf(today),notes=new Map(),cloudKind='loading',seq=0;
function monthTiles(shownMonth,shownSelection,interactive=true){
 const start=1-(shownMonth.getDay()+6)%7,days=[];
 for(let i=0;i<42;i++){
  const day=new Date(shownMonth.getFullYear(),shownMonth.getMonth(),start+i,12),date=key(day),n=notes.get(date)?.length||0;
  const b=make(interactive?'button':'div',String(day.getDate()),day.getMonth()===shownMonth.getMonth()?'day':'day other');
  if(interactive){
   b.type='button';b.dataset.date=date;b.tabIndex=date===key(shownSelection)?0:-1;
   b.disabled=!supported(day);
  }
  b.setAttribute('aria-pressed',String(date===key(shownSelection)));
  if(date===key(today))b.setAttribute('aria-current','date');
  b.setAttribute('aria-label',longDate.format(day)+(n?'，'+n+' 条备忘':''));
  const mark=make('span',undefined,n?'day-dot':'day-dot blank');mark.setAttribute('aria-hidden','true');
  const color=notes.get(date)?.find(v=>v.color)?.color;if(color)mark.dataset.noteColor=color;
  b.append(mark);
  if(interactive)b.onclick=()=>selectDay(day,true);
  if(interactive)b.onkeydown=event=>{
   const jumps={ArrowLeft:-1,ArrowRight:1,ArrowUp:-7,ArrowDown:7,Home:-((day.getDay()+6)%7),End:6-((day.getDay()+6)%7)};
   if(!Object.hasOwn(jumps,event.key))return;
   event.preventDefault();
   selectDay(new Date(day.getFullYear(),day.getMonth(),day.getDate()+jumps[event.key],12),true);
  };
  days.push(b);
 }
 return days;
}
function paint(focusKey){
 $('month-title').textContent=monthLabel.format(month);
 $('month-prev').disabled=month.getFullYear()===1900&&month.getMonth()===0;
 $('month-next').disabled=month.getFullYear()===2199&&month.getMonth()===11;
 const days=monthTiles(month,selected);
 $('calendar-days').replaceChildren(...days);
 if(focusKey)days.find(b=>b.dataset.date===focusKey)?.focus({preventScroll:true});
 const list=$('agenda-items'),rows=notes.get(key(selected))||[];
 $('agenda-title').textContent=dateOnly.format(selected)+(key(selected)===key(today)?' · 今天':'');
 $('agenda-count').textContent=rows.length+' 条';$('agenda-count').hidden=cloudKind!=='active';
 list.replaceChildren(...rows.map(n=>{
  const a=make('article',undefined,'memo');
  if(n.color)a.dataset.noteColor=n.color;
  if(n.time||n.remind){
   const meta=make('div',undefined,'meta');
   if(n.time){const t=make('time',n.time,'memo-time');t.dateTime=n.time;meta.append(t);}
   if(n.remind)meta.append(make('span','客户端提醒'));
   a.append(meta);
  }
  a.append(make('h3',n.title));
  if(n.body)a.append(make('p',n.body));
  return a;
 }));
 if(!rows.length){
  const empty=make('div',undefined,'empty'),mark=make('span',cloudKind==='active'?'✓':'·','empty-mark'),message=make('div');
  mark.setAttribute('aria-hidden','true');
  const view=cloudView[cloudKind];message.append(make('strong',view[2]),make('p',view[3]));
  empty.append(mark,message);list.append(empty);
 }
}
function selectDay(day,focus=false){
 if(!supported(day))return;
 selected=day;month=monthOf(day);paint(focus?key(day):undefined);
}
const shifted=diff=>new Date(month.getFullYear(),month.getMonth()+diff,1,12);
function nextMonth(diff){
 const target=shifted(diff);if(!supported(target))return;
 month=target;selected=target;paint();
}
// Only the date grids move. The incoming grid is inert, and the selected date
// and agenda commit once the gesture settles.
const dayGrid=$('calendar-days'), viewport=$('calendar-viewport');
const preview=make('div',undefined,'calendar-days calendar-slide-preview');
preview.setAttribute('aria-hidden','true');preview.inert=true;preview.hidden=true;viewport.append(preview);
const reduced=matchMedia('(prefers-reduced-motion: reduce)');
let drag=null,motion=null,suppressUntil=0;
const transform=x=>'translateX('+x+'px)';
function resetSlide(){
 const closing=motion;motion=null;
 if(closing)for(const a of closing)a.cancel();
 dayGrid.style.transform='';preview.style.transform='';preview.hidden=true;
 preview.replaceChildren();viewport.classList.remove('calendar-is-sliding');
}
function offset(g,dx){
 const diff=dx<0?1:dx>0?-1:0, width=viewport.clientWidth;
 const target=diff?shifted(diff):null,canMove=!!target&&supported(target);
 if(reduced.matches||!width){g.diff=diff;g.x=0;return;}
 if(g.diff!==diff||preview.hidden===canMove){
  preview.hidden=!canMove;
  if(canMove)preview.replaceChildren(...monthTiles(target,target,false));
 }
 g.diff=diff;g.width=width;g.x=Math.max(-width,Math.min(width,canMove?dx:dx*.26));
 viewport.classList.add('calendar-is-sliding');
 dayGrid.style.transform=transform(g.x);
 if(canMove)preview.style.transform=transform(g.x+diff*width);
}
function settle(g,commit){
 const diff=commit&&g.diff&&supported(shifted(g.diff))?g.diff:0;
 const end=diff?-diff*g.width:0;
 if(reduced.matches||!g.x||typeof dayGrid.animate!=='function'){
  resetSlide();if(diff)nextMonth(diff);return;
 }
 const timing={duration:diff?195:150,easing:'cubic-bezier(.22,.74,.28,1)',fill:'forwards'};
 const anim=[dayGrid.animate([{transform:transform(g.x)},{transform:transform(end)}],timing)];
 if(!preview.hidden)anim.push(preview.animate(
  [{transform:transform(g.x+g.diff*g.width)},{transform:transform(end+g.diff*g.width)}],timing));
 motion=anim;
 anim[0].finished.then(()=>{
  if(motion!==anim)return;
  if(diff)nextMonth(diff);
  resetSlide();
 },()=>{});
}
viewport.addEventListener('pointerdown',e=>{
 if(!e.isPrimary||e.button!==0||motion)return;
 suppressUntil=0;
 drag={id:e.pointerId,x0:e.clientX,y0:e.clientY,tile:e.target.closest('button[data-date]:not(:disabled)'),axis:null,diff:0,width:0,x:0};
});
window.addEventListener('pointermove',e=>{
 const g=drag;if(g?.id!==e.pointerId)return;
 const dx=e.clientX-g.x0,dy=e.clientY-g.y0;
 if(g.axis===null&&Math.max(Math.abs(dx),Math.abs(dy))>=8)g.axis=Math.abs(dx)>Math.abs(dy)*1.35?'x':'y';
 if(g.axis==='x')offset(g,dx);
},{passive:true});
window.addEventListener('pointercancel',e=>{
 if(drag?.id!==e.pointerId)return;
 const g=drag;drag=null;if(g.axis==='x')settle(g,false);
});
window.addEventListener('blur',()=>{drag=null;resetSlide();suppressUntil=0;});
window.addEventListener('pointerup',e=>{
 const g=drag;if(g?.id!==e.pointerId)return;drag=null;
 const dx=e.clientX-g.x0,dy=e.clientY-g.y0;
 if(g.axis==='x'||(!g.axis&&Math.abs(dx)>=8&&Math.abs(dx)>Math.abs(dy)*1.35)){
  suppressUntil=performance.now()+550;offset(g,dx);
  settle(g,Math.abs(dx)>=42&&Math.abs(dx)>Math.abs(dy)*1.35);return;
 }
 if(e.pointerType==='touch'&&g.axis===null&&Math.abs(dx)<8&&Math.abs(dy)<8&&g.tile?.isConnected){
  const m=/^(\d{4})-(\d{2})-(\d{2})$/.exec(g.tile.dataset.date||'');
  if(m){suppressUntil=performance.now()+550;selectDay(new Date(+m[1],+m[2]-1,+m[3],12),true);}
 }
});
viewport.addEventListener('click',e=>{
 if((motion||performance.now()<suppressUntil)&&e.detail>0){e.preventDefault();e.stopImmediatePropagation();}
},true);
function navigate(diff){drag=null;resetSlide();nextMonth(diff);}
$('month-prev').onclick=()=>navigate(-1);
$('month-next').onclick=()=>navigate(1);
$('month-today').onclick=()=>{drag=null;resetSlide();today=asDay(new Date());month=monthOf(today);selected=today;paint();};
function present(state){
 cloudKind=state;const view=cloudView[state];
 $('cloud-status').dataset.state=state;
 $('cloud-label').textContent=view[0];
 $('cloud-message').textContent=view[1];
 $('cloud-login').hidden=state!=='login';
 const focusKey=document.activeElement?.dataset.date;
 paint(focusKey);
}
function collect(data){
 const result=new Map();
 for(const n of (Array.isArray(data?.notes)?data.notes:[]).slice(0,2200)){
  if(!n||typeof n.date!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(n.date)||typeof n.title!=='string'||typeof n.body!=='string')continue;
  const group=result.get(n.date)||[];
  group.push({title:n.title,body:n.body,time:typeof n.time==='string'&&/^\d\d:\d\d$/.test(n.time)?n.time:'',remind:n.remind===true,color:colors.has(n.color)?n.color:''});
  result.set(n.date,group);
 }
 for(const group of result.values())group.sort((a,b)=>(a.time||'99:99').localeCompare(b.time||'99:99'));
 return result;
}
async function refresh(){
 const job=++seq,refreshButton=$('cloud-refresh');refreshButton.disabled=true;
 notes.clear();present('loading');
 try{
  const r=await fetch('/api/cloud-session',{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'calendar',args:{op:'get',p:{}}}),credentials:'same-origin',cache:'no-store',signal:AbortSignal.timeout(12000)});
  if(job!==seq)return;
  if(r.status===401){notes.clear();present('login');return;}
  if(!r.ok)throw Error();
  const d=await r.json();if(job!==seq)return;
  if(d.status==='disabled'){notes.clear();present('disabled');return;}
  if(d.status==='login'){notes.clear();present('login');return;}
  if(d.status!=='ok')throw Error();
  if(!d.active){notes.clear();present(d.expires_at?'expired':'inactive');return;}
  notes=collect(d.data);present('active');
 }catch{if(job===seq){notes.clear();present('error');}}
 finally{if(job===seq)refreshButton.disabled=false;}
}
$('cloud-refresh').onclick=()=>void refresh();
document.addEventListener('visibilitychange',()=>{if(!document.hidden){today=asDay(new Date());void refresh();}else{++seq;notes.clear();present('loading');}});
window.addEventListener('pageshow',event=>{if(event.persisted){notes.clear();void refresh();}});
paint();void refresh();
