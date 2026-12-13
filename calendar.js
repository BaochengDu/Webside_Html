const $=id=>document.getElementById(id);
const make=(tag,text,classes)=>{const el=document.createElement(tag);if(text!==undefined)el.textContent=text;if(classes)el.className=classes;return el;};
const asDay=d=>new Date(d.getFullYear(),d.getMonth(),d.getDate(),12);
const key=d=>[d.getFullYear(),String(d.getMonth()+1).padStart(2,'0'),String(d.getDate()).padStart(2,'0')].join('-');
const monthOf=d=>new Date(d.getFullYear(),d.getMonth(),1,12);
const longDate=new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'long',day:'numeric',weekday:'long'});
const dateOnly=new Intl.DateTimeFormat('zh-CN',{month:'long',day:'numeric',weekday:'long'});
const monthLabel=new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'long'});
let today=asDay(new Date()),selected=today,month=monthOf(today),notes=new Map(),cloudKind='loading',seq=0;
function paint(focusKey){
 $('month-title').textContent=monthLabel.format(month);
 $('month-prev').disabled=month.getFullYear()===1900&&month.getMonth()===0;
 $('month-next').disabled=month.getFullYear()===2199&&month.getMonth()===11;
 const box=$('calendar-days'),start=1-(month.getDay()+6)%7,days=[];
 for(let i=0;i<42;i++){
  const day=new Date(month.getFullYear(),month.getMonth(),start+i,12),date=key(day),n=notes.get(date)?.length||0;
  const b=make('button',String(day.getDate()),day.getMonth()===month.getMonth()?'day':'day other');
  b.type='button';b.dataset.date=date;b.setAttribute('aria-pressed',String(date===key(selected)));
  if(date===key(today))b.setAttribute('aria-current','date');
  b.setAttribute('aria-label',longDate.format(day)+(n?'，'+n+' 条备忘':''));
  const mark=make('span',undefined,n?'day-dot':'day-dot blank');mark.setAttribute('aria-hidden','true');b.append(mark);
  b.onclick=()=>{if(day.getFullYear()<1900||day.getFullYear()>2199)return;selected=day;month=monthOf(day);paint(date);};
  days.push(b);
 }
 box.replaceChildren(...days);
 if(focusKey)days.find(b=>b.dataset.date===focusKey)?.focus({preventScroll:true});
 const list=$('agenda-items'),rows=notes.get(key(selected))||[];
 $('agenda-title').textContent=dateOnly.format(selected)+(key(selected)===key(today)?' · 今天':'');
 $('agenda-count').textContent=rows.length+' 条';
 list.replaceChildren(...rows.map(n=>{
  const a=make('article',undefined,'memo');
  a.append(make('h3',n.title));
  if(n.body)a.append(make('p',n.body));
  if(n.time)a.append(make('span',n.time+(n.remind?' · 已设时间提醒':'') ,'meta'));
  return a;
 }));
 if(!rows.length)list.append(make('p',cloudKind==='active'?'这一天没有已同步的备忘。':'暂无可查看的云端备忘。','empty'));
}
function nextMonth(diff){
 const target=new Date(month.getFullYear(),month.getMonth()+diff,1,12);
 if(target.getFullYear()<1900||target.getFullYear()>2199)return;
 month=target;selected=target;paint();
}
$('month-prev').onclick=()=>nextMonth(-1);
$('month-next').onclick=()=>nextMonth(1);
$('month-today').onclick=()=>{today=asDay(new Date());month=monthOf(today);selected=today;paint();};
function present(state,message,login=false){cloudKind=state;$('cloud-message').textContent=message;$('cloud-login').hidden=!login;paint();}
function collect(data){
 const result=new Map();
 for(const n of (Array.isArray(data?.notes)?data.notes:[]).slice(0,2200)){
  if(!n||typeof n.date!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(n.date)||typeof n.title!=='string'||typeof n.body!=='string')continue;
  const group=result.get(n.date)||[];
  group.push({title:n.title,body:n.body,time:typeof n.time==='string'&&/^\d\d:\d\d$/.test(n.time)?n.time:'',remind:n.remind===true});
  result.set(n.date,group);
 }
 for(const group of result.values())group.sort((a,b)=>(a.time||'99:99').localeCompare(b.time||'99:99'));
 return result;
}
async function refresh(){
 const job=++seq,refreshButton=$('cloud-refresh');refreshButton.disabled=true;
 try{
  const r=await fetch('/api/cloud-session',{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'calendar',args:{op:'get',p:{}}}),credentials:'same-origin',cache:'no-store',signal:AbortSignal.timeout(12000)});
  if(job!==seq)return;
  if(r.status===401){notes.clear();present('login','登录后可查看已同步的日历备忘。',true);return;}
  if(!r.ok)throw Error();
  const d=await r.json();if(job!==seq)return;
  if(d.status==='disabled'){notes.clear();present('disabled','云端日历目前未开放；客户端可继续使用本地备忘。');return;}
  if(d.status==='login'){notes.clear();present('login','登录后可查看已同步的日历备忘。',true);return;}
  if(d.status!=='ok')throw Error();
  if(!d.active){notes.clear();present('inactive',d.expires_at?'云同步已到期。可在客户端选择续开；本地备忘不受影响。':'还没开通云同步。仅存在设备里的备忘不会显示在这里。');return;}
  notes=collect(d.data);present('active','已加载云端备忘。网页仅查看，时间提醒由客户端处理。');
 }catch{if(job===seq){notes.clear();present('error','暂时无法读取云端备忘，请稍后刷新。');}}
 finally{if(job===seq)refreshButton.disabled=false;}
}
$('cloud-refresh').onclick=()=>void refresh();
document.addEventListener('visibilitychange',()=>{if(!document.hidden){today=asDay(new Date());void refresh();}else{++seq;notes.clear();cloudKind='loading';$('cloud-message').textContent='正在确认同步状态…';paint();}});
window.addEventListener('pageshow',event=>{if(event.persisted){notes.clear();paint();void refresh();}});
paint();void refresh();
