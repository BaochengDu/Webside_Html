import {onAndroid} from '/site-device.js?v=1';
const untilKey='tongchat.android-prompt.hide-until.v1', hideFor=3*24*60*60*1000;
const dialog=document.getElementById('toolkit-nav-options'),web=document.getElementById('toolkit-nav-web'),later=document.getElementById('toolkit-nav-web-snooze');
function deferPrompt(){
 try{const n=Date.now(),until=Number(localStorage.getItem(untilKey));return Number.isSafeInteger(until)&&until>n&&until<=n+hideFor;}catch{return false;}
}
function ordinary(ev){return !ev.defaultPrevented&&ev.button===0&&!ev.ctrlKey&&!ev.metaKey&&!ev.shiftKey&&!ev.altKey;}
if(onAndroid()&&typeof dialog?.showModal==='function'&&web&&later){
 for(const link of document.querySelectorAll('a[href="function.html"],a[href="/function.html"]')){
  if(link.closest('dialog'))continue;
  link.setAttribute('aria-haspopup','dialog');
  link.addEventListener('click',ev=>{
   if(!ordinary(ev)||deferPrompt())return;
   web.href=later.href=link.href;
   if(!dialog.open)dialog.showModal();
   ev.preventDefault();
  });
 }
 web.addEventListener('click',ev=>{if(ordinary(ev))dialog.close();});
 later.addEventListener('click',ev=>{
  if(!ordinary(ev))return;
  try{localStorage.setItem(untilKey,String(Date.now()+hideFor));}catch{}
  dialog.close();
 });
}
