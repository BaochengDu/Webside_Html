import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const root=new URL('../',import.meta.url);
let chatCalls=0,blockedModel=false,methodLeaks=[];
const reply=(res,data,status=200)=>{res.writeHead(status,{'Content-Type':'application/json'});res.end(JSON.stringify(data));};
const server=createServer(async(req,res)=>{
 const path=new URL(req.url,'http://localhost').pathname;
 if(path==='/api/site-help'){chatCalls++;return reply(res,{answer:'测试客服答复。'});}
 if(path.startsWith('/api/'))return reply(res,{},401);
 if(req.method!=='GET')methodLeaks.push(path);
 if(path==='/embed-test.html'){res.writeHead(200,{'Content-Type':'text/html'});return res.end('<iframe sandbox="allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox" src="/site-help.html?widget=1" style="width:100%;height:550px"></iframe>');}
 if(blockedModel&&path.endsWith('/model-assets.json'))return reply(res,{},503);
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
 let chosen='';
 for(const width of [1200,390]){
  await call('Emulation.setDeviceMetricsOverride',{width,height:840,deviceScaleFactor:1,mobile:width<600});
  await go('/embed-test.html');
  const submit=async text=>{
   await wait(embedded+"?.getElementById('send')?.disabled===false");
   await evaluate("(()=>{const d="+embedded+";d.getElementById('question').value="+JSON.stringify(text)+";d.getElementById('ask').requestSubmit()})()");
  };
  await submit('帮我做证件照');
  await wait(embedded+"?.querySelectorAll('.assistant-choices button').length===4");
  await evaluate("(()=>{const d="+embedded+";const b=d.querySelector('.assistant-choices button');b.focus();b.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight',bubbles:true}));})()");
  assert.match(await evaluate(embedded+".activeElement.textContent"),/白底/);
  await submit('一');
  chosen=await wait(embedded+"?.querySelector('.assistant-action')?.getAttribute('href')");
  assert.equal(chosen,'/image-tools.html?assist=portrait&color=blue#portraitPick');
  assert.equal(await evaluate(embedded+".querySelector('.assistant-action').target"),'_blank');
  await submit('帮我做证件照');
  await wait(embedded+"?.querySelectorAll('.assistant-choices button:not(:disabled)').length===4");
  await submit('取消');
  assert.equal(await evaluate(embedded+".querySelectorAll('.assistant-choices button:not(:disabled)').length"),0);
  await submit('我今天拍了照片');
  await wait(embedded+"?.getElementById('messages')?.textContent.includes('测试客服答复')");
 }
 assert.equal(chatCalls,2);
 const file=async bad=>{
  const base64=await evaluate(`(()=>{const c=document.createElement('canvas');c.width=240;c.height=320;const g=c.getContext('2d');if(${bad}){for(let y=0;y<320;y+=20)for(let x=0;x<240;x+=20){g.fillStyle=((x+y)/20)%2?'#00ff00':'#ff00ff';g.fillRect(x,y,20,20);}}else{g.fillStyle='#fafafa';g.fillRect(0,0,240,320);g.fillStyle='#381e18';g.beginPath();g.ellipse(120,102,46,54,0,0,7);g.fill();g.fillStyle='#c69c75';g.beginPath();g.ellipse(120,110,33,43,0,0,7);g.fill();g.fillStyle='#35262f';g.beginPath();g.ellipse(120,252,64,87,0,0,7);g.fill();}return c.toDataURL('image/png').split(',')[1]})()`);
  const path=join(profile,bad?'checker.png':'synthetic.png');await writeFile(path,Buffer.from(base64,'base64'));
  const {root}=await call('DOM.getDocument');const {nodeId}=await call('DOM.querySelector',{nodeId:root.nodeId,selector:'#portraitPicker'});
  await call('DOM.setFileInputFiles',{files:[path],nodeId});
 };
 await go(chosen);
 await wait("document.querySelector('[data-color=\"#438edb\"]')?.getAttribute('aria-pressed')==='true'");
 await file(false);
 await wait("document.getElementById('exportPhoto')?.disabled===false");
 const pixel=await evaluate("Array.from(document.getElementById('portraitPreview').getContext('2d').getImageData(2,2,1,1).data)");
 assert.deepEqual(pixel,[67,142,219,255]);
 assert.equal(await evaluate("document.getElementById('portraitResult').hidden"),true);
 await evaluate("document.getElementById('exportPhoto').click()");
 await wait("!document.getElementById('portraitResult')?.hidden&&document.getElementById('portraitDownload').href.startsWith('blob:')");
 const jpgPixel=await evaluate("(()=>new Promise((ok,no)=>{const i=new Image();i.onload=()=>{const c=document.createElement('canvas');c.width=i.width;c.height=i.height;const g=c.getContext('2d');g.drawImage(i,0,0);ok(Array.from(g.getImageData(3,3,1,1).data))};i.onerror=no;i.src=document.getElementById('portraitDownload').href}))()");
 assert.ok([67,142,219].every((v,i)=>Math.abs(jpgPixel[i]-v)<5),String(jpgPixel));
 blockedModel=true;await go(chosen);await wait("document.querySelector('[data-color=\"#438edb\"]')?.getAttribute('aria-pressed')==='true'");await file(true);
 await wait("document.getElementById('portraitStatus')?.textContent.includes('无法导出所选底色')");
 assert.deepEqual(await evaluate("['exportPhoto','exportA4'].map(x=>document.getElementById(x).disabled)"),[true,true]);
 assert.equal(await evaluate("document.getElementById('portraitDownload').hasAttribute('href')"),false);
 await evaluate("document.querySelector('[data-color=original]').click()");
 assert.equal(await evaluate("document.getElementById('exportPhoto').disabled"),false);
 assert.deepEqual(methodLeaks,[]);
 console.log('Verified desktop/mobile embedded choices, keyboard and typed selection/cancel, real blue preview and JPEG pixels, blocked failure and explicit original fallback, no file network writes.');
}finally{ws?.close();browser.kill();server.close();await delay(200);await rm(profile,{recursive:true,force:true}).catch(()=>{});}
