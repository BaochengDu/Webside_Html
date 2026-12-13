import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile,mkdtemp,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawn} from 'node:child_process';
const today=new Date(),key=[today.getFullYear(),String(today.getMonth()+1).padStart(2,'0'),String(today.getDate()).padStart(2,'0')].join('-');
const base=new URL('../',import.meta.url), ops=[];
const server=createServer(async(req,res)=>{
 const path=new URL(req.url,'http://localhost').pathname;
 const type={'.js':'application/javascript','.svg':'image/svg+xml','.css':'text/css','.html':'text/html'}[path.match(/\.[a-z]+$/)?.[0]];
 if(path==='/api/cloud-session'){
  let s='';for await(const part of req)s+=part;ops.push(JSON.parse(s).args.op);
  res.setHeader('Content-Type','application/json');return res.end(JSON.stringify({status:'ok',active:true,data:{notes:[{date:key,title:'夜班',body:'',time:'',color:'pink'}]}}));
 }
 if(!type||path.includes('..')){res.writeHead(404);return res.end();}
 try{const bytes=await readFile(new URL(path.slice(1),base));res.setHeader('Content-Type',type);res.end(bytes);}
 catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const dir=await mkdtemp(join(tmpdir(),'brand-qa-'));
const chrome=spawn(process.env.CHROMIUM_BIN??'chromium',['--headless=new','--no-sandbox','--disable-dev-shm-usage','--remote-debugging-port=0','--user-data-dir='+dir,'about:blank'],{stdio:'ignore'});
const pause=ms=>new Promise(r=>setTimeout(r,ms));let ws;
try{
 let port;for(let n=0;n<90&&!port;n++)try{port=(await readFile(join(dir,'DevToolsActivePort'),'utf8')).split('\n')[0];}catch{await pause(80)}
 const tabs=await(await fetch('http://127.0.0.1:'+port+'/json/list')).json();ws=new WebSocket(tabs.find(x=>x.type==='page').webSocketDebuggerUrl);
 await new Promise((r,j)=>{ws.onopen=r;ws.onerror=j});let serial=0;const pending=new Map();
 ws.onmessage=e=>{const o=JSON.parse(e.data),p=pending.get(o.id);if(p){pending.delete(o.id);o.error?p[1](o.error):p[0](o.result)}};
 const call=(method,params={})=>new Promise((r,j)=>{const id=++serial;pending.set(id,[r,j]);ws.send(JSON.stringify({id,method,params}));});
 const js=async s=>(await call('Runtime.evaluate',{expression:s,returnByValue:true})).result.value;
 const wait=async s=>{for(let n=0;n<90;n++){const a=await js(s);if(a)return a;await pause(70)}throw Error(s)};
 const url='http://127.0.0.1:'+server.address().port;
 for(const mobile of [false,true]){
  await call('Emulation.setDeviceMetricsOverride',{width:mobile?Number(process.env.TONG_QA_WIDTH)||360:1080,height:750,deviceScaleFactor:1,mobile});
  await call('Emulation.setTouchEmulationEnabled',{enabled:mobile});
  await call('Page.navigate',{url:url+'/calendar.html'});await wait("document.querySelector('.hero-icon img')?.naturalWidth>0 && document.querySelector('.memo')?.dataset.noteColor==='pink'");
  assert.equal(await js("document.documentElement.scrollWidth<=document.documentElement.clientWidth+1"),true);
  if(process.env.TONG_QA_SCREEN){
   const snapshot=await call('Page.captureScreenshot',{format:'png'});
   await writeFile(join(process.env.TONG_QA_SCREEN,'calendar-'+(mobile?'phone':'desktop')+'.png'),Buffer.from(snapshot.data,'base64'));
  }
  const month=await js("document.querySelector('#month-title').textContent");
  const point=()=>js("(()=>{const r=document.querySelectorAll('.day')[17].getBoundingClientRect();return {x:r.x+r.width/2,y:r.y+r.height/2}})()");
  let pt=await point();
  const grid="document.getElementById('calendar-days')";
  const shift=()=>js("Number(new DOMMatrix(getComputedStyle("+grid+").transform).m41)");
  const agenda=await js('document.querySelector("#agenda-items").getBoundingClientRect().toJSON()');
  const at=(dx,dy)=>({x:pt.x+dx,y:pt.y+dy});
  const start=()=>mobile?call('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[pt]}):
   call('Input.dispatchMouseEvent',{type:'mousePressed',...pt,button:'left',buttons:1,clickCount:1});
  const move=(dx,dy)=>mobile?call('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[at(dx,dy)]}):
   call('Input.dispatchMouseEvent',{type:'mouseMoved',...at(dx,dy),button:'left',buttons:1});
  const release=(dx,dy)=>mobile?call('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]}):
   call('Input.dispatchMouseEvent',{type:'mouseReleased',...at(dx,dy),button:'left',clickCount:1});
  const current=()=>js('document.querySelector("#month-title").textContent');
  const settled=()=>wait('!document.querySelector(".calendar-slide-preview:not([hidden])")');
  // A partial drag visibly tracks and shows a preview; it must not pick a day
  // or move other content. Releasing short of threshold restores the same month.
  await start();await move(-24,0);
  await wait(grid+'.style.transform.includes("-24")');
  assert.equal(await shift(),-24);
  assert.equal(await current(),month);
  assert.deepEqual(await js('document.querySelector("#agenda-items").getBoundingClientRect().toJSON()'),agenda);
  assert.equal(await js('document.querySelector(".calendar-slide-preview").inert'),true);
  await release(-24,0);await settled();assert.equal(await current(),month);assert.equal(await shift(),0);
  assert.equal(await js('document.activeElement.id || document.querySelector("[aria-current=date]").getAttribute("aria-pressed")'),'true');
  // Complete left and right swipes, both mouse and touch.
  await start();for(let i=1;i<=5;i++)await move(-15*i,0);
  await release(-75,0);await wait('document.querySelector("#month-title").textContent!=='+JSON.stringify(month));
  assert.equal(await js("document.querySelectorAll('#calendar-days .day').length"),42);
  await start();for(let i=1;i<=5;i++)await move(15*i,0);
  await release(75,0);await wait('document.querySelector("#month-title").textContent==='+JSON.stringify(month));
  await start();await move(1,-55);await release(1,-55);assert.equal(await current(),month);assert.equal(await shift(),0);
  // Reduced-motion mode changes the month without moving the date grid.
  await call('Emulation.setEmulatedMedia',{features:[{name:'prefers-reduced-motion',value:'reduce'}]});
  await pause(180);pt=await point();
  await start();await move(-70,0);assert.equal(await shift(),0);
  await release(-70,0);await wait('document.querySelector("#month-title").textContent!=='+JSON.stringify(month));
  await call('Emulation.setEmulatedMedia',{features:[]});

 }
 await call('Page.navigate',{url:url+'/function.html'});
 await wait("document.querySelector('.calendar-card img')?.complete&&document.querySelector('.calendar-card img').naturalWidth>0");
 assert.ok(ops.length>=2&&ops.every(op=>op==='get'));
 console.log('PASS: same calendar artwork at both Web entries, mouse and touch tracking, snap-back, both directions, reduced motion, read-only colored notes');
}finally{ws?.close();chrome.kill('SIGTERM');server.close();await pause(180);await rm(dir,{recursive:true,force:true}).catch(()=>{});}
