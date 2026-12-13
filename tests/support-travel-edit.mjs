import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const root=new URL('../',import.meta.url);
let chatCalls=0;const ops=[];
const owner='11111111-1111-1111-1111-111111111111',editor='22222222-2222-2222-2222-222222222222',viewer='33333333-3333-3333-3333-333333333333',evId='44444444-4444-4444-4444-444444444444';
const trip=(id,role)=>({id,role,title:role+' 旅行',start:'2026-12-14',end:'2026-12-15'});
const trips=[trip(owner,'owner'),trip(editor,'editor'),trip(viewer,'viewer')];
const reply=(res,data,status=200)=>{res.writeHead(status,{'Content-Type':'application/json'});res.end(JSON.stringify(data));};
const server=createServer(async(req,res)=>{
 const path=new URL(req.url,'http://localhost').pathname;
 if(path==='/api/site-help'){chatCalls++;return reply(res,{answer:'测试客服答复。'});}
 if(path==='/api/cloud-session'){
  let raw='';for await(const c of req)raw+=c;
  const data=JSON.parse(raw||'{}');
  if(data.action==='travel_identity')return reply(res,{id:owner});
  if(data.action!=='travel')return reply(res,{},401);
  const {op,p}=data.args;ops.push({op,p});
  if(op==='list')return reply(res,{status:'ok',items:trips});
  if(op==='get')return reply(res,{status:'ok',...trips.find(t=>t.id===p.id),events:[{id:evId,day:'2026-12-14',at:'12:00',place:'午餐',note:'门口见',rev:8}]});
  return reply(res,{status:'ok'});
 }
 if(path.startsWith('/api/'))return reply(res,{},401);
 if(path==='/embed-test.html'){res.writeHead(200,{'Content-Type':'text/html'});return res.end('<iframe sandbox="allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox" src="/site-help.html?widget=1" style="width:100%;height:550px"></iframe>');}
 try{
  const bytes=await readFile(new URL(path.slice(1),root));
  const mime=Object.entries({html:'text/html',css:'text/css',js:'application/javascript',mjs:'application/javascript',json:'application/json',svg:'image/svg+xml'}).find(([ext])=>path.endsWith('.'+ext))?.[1]||'application/octet-stream';
  res.writeHead(200,{'Content-Type':mime});res.end(bytes);
 }catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const profile=await mkdtemp(join(tmpdir(),'choice-chromium-'));
const browser=spawn(process.env.CHROMIUM_BIN||'chromium',['--headless=new','--no-sandbox','--disable-dev-shm-usage','--remote-debugging-port=0',`--user-data-dir=${profile}`,'about:blank'],{stdio:'ignore'});
const delay=ms=>new Promise(r=>setTimeout(r,ms));let ws;
try{
 let port;for(let i=0;i<80&&!port;i++){try{port=+(await readFile(join(profile,'DevToolsActivePort'),'utf8')).split('\n')[0];}catch{await delay(75);}}
 const tab=(await(await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find(t=>t.type==='page');
 ws=new WebSocket(tab.webSocketDebuggerUrl);
 await new Promise((resolve,reject)=>{ws.onopen=resolve;ws.onerror=reject;});
 let seq=0;const pending=new Map();
 ws.onmessage=e=>{const d=JSON.parse(e.data),p=pending.get(d.id);if(p){pending.delete(d.id);d.error?p[1](d.error):p[0](d.result);}};
 const call=(method,params={})=>new Promise((resolve,reject)=>{pending.set(++seq,[resolve,reject]);ws.send(JSON.stringify({id:seq,method,params}));});
 const evaluate=async expression=>(await call('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true})).result.value;
 const wait=async expression=>{for(let i=0;i<180;i++){const value=await evaluate(expression);if(value)return value;await delay(90);}throw Error('Timeout '+expression);};
 const go=path=>call('Page.navigate',{url:'http://127.0.0.1:'+server.address().port+path});
 const embedded="document.querySelector('iframe')?.contentDocument";
 await call('Emulation.setDeviceMetricsOverride',{width:390,height:800,deviceScaleFactor:1,mobile:true});
 await go('/embed-test.html');
 await wait(embedded+"?.getElementById('send')?.disabled===false");
 await evaluate("(()=>{const d="+embedded+";d.getElementById('question').value='帮我修改旅行行程正餐的时间';d.getElementById('ask').requestSubmit()})()");
 const href=await wait(embedded+"?.querySelector('.assistant-action')?.getAttribute('href')");
 assert.equal(href,'/travel.html?assist=edit');
 const title=()=>evaluate("document.getElementById('dialog-title')?.textContent");
 const choose=(id,value)=>evaluate("(()=>{const x=document.getElementById("+JSON.stringify(id)+");x.value="+JSON.stringify(value)+";x.dispatchEvent(new Event('change'));})()");
 const confirm=()=>evaluate("document.querySelector('#dialog-actions [type=submit]').click()");
 await go(href);
 await wait("document.getElementById('assist-trip')");
 assert.equal(await title(),'选择要编辑的行程');
 assert.deepEqual(await evaluate("[...document.querySelectorAll('#assist-trip option')].map(o=>o.value)"),['',owner,editor]);
 await choose('assist-trip',editor);await confirm();
 await wait("document.getElementById('assist-event')");
 assert.equal(await title(),'选择要编辑的安排');
 await choose('assist-event',evId);
 assert.match(await evaluate("document.getElementById('dialog-body').textContent"),/12:00 · 午餐/);
 assert.deepEqual(ops.map(x=>x.op),['list','get']);
 await confirm();await wait("document.getElementById('dialog-title')?.textContent==='编辑安排'");
 assert.equal(await evaluate("document.querySelector('#dialog-body input[type=text]').value"),'午餐');
 assert.deepEqual(ops.map(x=>x.op),['list','get']);
 await evaluate("document.querySelector('#dialog-body input[type=text]').value='午餐（已调整）'");
 await confirm();await wait("!document.getElementById('dialog')?.open");
 assert.deepEqual(ops.find(x=>x.op==='save').p,{id:editor,day:'2026-12-14',at:'12:00',place:'午餐（已调整）',map:'',note:'门口见',event:evId,rev:8});
 await go('/travel.html?trip='+viewer+'&assist=edit');
 await wait("document.getElementById('dialog-title')?.textContent==='这个行程仅可查看'");
 assert.equal(await evaluate("!!document.querySelector('#dialog-actions [type=submit]')"),false);
 assert.equal(ops.filter(x=>x.op==='save').length,1);
 await go('/travel.html?assist=edit');await wait("document.getElementById('assist-trip')");
 await evaluate("document.querySelector('#dialog-actions button').click()");
 assert.equal(ops.filter(x=>x.op==='save').length,1);
 assert.equal(chatCalls,0);
 console.log('Verified mobile embedded action, editable ACL list, existing-event preview and revision-safe explicit save, viewer blocked and cancel read only.');
}finally{ws?.close();browser.kill();server.close();await delay(200);await rm(profile,{recursive:true,force:true}).catch(()=>{});}
