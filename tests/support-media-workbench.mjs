import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const root=new URL('../',import.meta.url);
const requests=[];
const ok=(res,value,status=200)=>{res.writeHead(status,{'Content-Type':'application/json'});res.end(JSON.stringify(value));};
const server=createServer(async(req,res)=>{
 const url=new URL(req.url,'http://localhost'),path=url.pathname;
 if(path.startsWith('/api/')){
  let raw='';for await(const b of req)raw+=b;
  let payload;try{payload=JSON.parse(raw||'{}')}catch{payload=raw}
  requests.push({path,method:req.method,op:url.searchParams.get('op'),kind:url.searchParams.get('tool'),payload,quote:req.headers['x-bowen-quote'],id:req.headers['x-bowen-request']});
  if(path==='/api/cloud-session')return ok(res,{username:'',balance_quanta:'5000',units_per_coin:'10000'});
  if(path==='/api/site-help')return ok(res,{answer:'仅限测试。'});
  if((path==='/api/subtitle-translate'||path==='/api/subtitle-baidu')&&url.searchParams.get('op')==='quote')return ok(res,{quote_token:'fixture-signed-quote',max_quanta:'10',units_per_coin:'10000',expires_at:new Date(Date.now()+100000).toISOString()});
  if(path==='/api/subtitle-translate'&&url.searchParams.get('op')==='run'){
   assert.equal(req.headers['x-bowen-quote'],'fixture-signed-quote');
   if(url.searchParams.get('tool')==='minutes')return ok(res,{minutes:{title:'例会',summary:'核对进度',topics:['计划'],decisions:['确认新时间'],actions:[{task:'群里通知',owner:'',due:''}],open:[]},charge_quanta:'10',units_per_coin:'10000',balance_quanta:'4990'});
   return ok(res,{translations:['first','second'],charge_quanta:'10',units_per_coin:'10000',balance_quanta:'4990'});
  }
  return ok(res,{},401);
 }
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
 const seen=async expression=>await wait(expression);
 const width=Number(process.env.TONG_QA_WIDTH)||390;
 const capture=async name=>{if(process.env.TONG_QA_SCREEN){const r=await call('Page.captureScreenshot',{format:'png'});await writeFile(join(process.env.TONG_QA_SCREEN,width+'-'+name+'.png'),Buffer.from(r.data,'base64'));}};
 await call('Emulation.setDeviceMetricsOverride',{width,height:840,deviceScaleFactor:1,mobile:true});
 await call('Emulation.setUserAgentOverride',{userAgent:'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 Version/17.0 Mobile/15E148 Safari/604.1'});
 await go('/function.html');
 await seen("document.querySelector('#bowen-help-launch')");
 await evaluate("document.querySelector('#bowen-help-launch').click()");
 const help="document.querySelector('iframe[title=\"AI 小助手\"]')?.contentDocument";
 const tool=(title)=>help+".querySelector('iframe[title=\""+title+"工作台\"]')?.contentDocument";
 const submit=async text=>{
  await seen(help+"?.getElementById('send')?.disabled===false");
  await evaluate("(()=>{const d="+help+";d.getElementById('question').value="+JSON.stringify(text)+";d.getElementById('ask').requestSubmit()})()");
 };
 await submit('帮我处理视频字幕');
 await seen(help+"?.querySelectorAll('.assistant-choices button:not(:disabled)').length===3");
 await submit('3');
 await seen(help+"?.querySelectorAll('.assistant-choices button:not(:disabled)').length===2");
 await submit('1');
 const sub=tool('视频字幕');await seen(sub+"?.documentElement.classList.contains('assistant-media')");
 const noHorizontalOverflow=async expr=>{
  const size=await evaluate("(()=>{const d="+expr+";return [d.documentElement.clientWidth,d.documentElement.scrollWidth]})()");
  assert.ok(size[0]>0&&size[1]<=size[0]+1,'Unexpected horizontal overflow: '+size.join(' / '));
 };
 const onScreenControls=async (expr,id)=>{
  const good=await evaluate("(()=>{const d="+expr+";const modal=d.getElementById("+JSON.stringify(id)+");const box=modal.getBoundingClientRect(),w=d.defaultView;return [...modal.querySelectorAll('button')].every(b=>{const r=b.getBoundingClientRect();return r.left>=box.left&&r.right<=box.right+1&&r.top>=box.top&&r.bottom<=Math.min(box.bottom+1,w.innerHeight);})})()");
  assert.ok(good,'Confirmation actions clipped in '+id);
 };
 await noHorizontalOverflow(help);await noHorizontalOverflow(sub);await capture('subtitle');
 const srt='1\n00:00:01,000 --> 00:00:02,000\n旧句\n\n2\n00:00:03,000 --> 00:00:04,000\n第二句\n';
 const put=(doc,id,value)=>evaluate("(()=>{const x="+doc+".getElementById("+JSON.stringify(id)+");x.value="+JSON.stringify(value)+";x.dispatchEvent(new x.ownerDocument.defaultView.Event('input',{bubbles:true}));})()");
 const click=(doc,id)=>evaluate(doc+".getElementById("+JSON.stringify(id)+").click()");
 await evaluate("(()=>{const d="+sub+";const w=d.defaultView;const x=d.getElementById('srt');const t=new w.DataTransfer();t.items.add(new w.File(["+JSON.stringify(srt)+"],'试验.srt',{type:'text/plain'}));x.files=t.files;x.dispatchEvent(new w.Event('change'));})()");
 await seen(sub+"?.querySelectorAll('.cue').length===2");
 await put(sub,'assistant-cue-command','第1条改成 新句');
 await click(sub,'assistant-cue-review');
 assert.match(await evaluate(sub+".getElementById('assistant-cue-result').textContent"),/旧句/);
 assert.equal(await evaluate(sub+".querySelector('.cue textarea').value"),'旧句');
 await click(sub,'assistant-cue-apply');
 assert.deepEqual(await evaluate("[..."+sub+".querySelectorAll('.cue textarea')].map(x=>x.value)"),['新句','','第二句','']);
 await submit('把 00:01 那句的“新句”改成“早会”');
 await seen(sub+".getElementById('assistant-cue-result').textContent.includes('早会')");
 assert.equal(await evaluate(sub+".querySelector('.cue textarea').value"),'新句');
 await click(sub,'assistant-cue-apply');
 assert.equal(await evaluate(sub+".querySelector('.cue textarea').value"),'早会');

 assert.equal(requests.filter(x=>x.path.startsWith('/api/subtitle-')).length,0);
 await click(sub,'translate');
 await seen(sub+"?.getElementById('translation-confirm').open");
 await onScreenControls(sub,'translation-confirm');
 const translated=requests.filter(x=>x.path==='/api/subtitle-translate');
 assert.equal(translated.length,1);assert.deepEqual(translated[0].payload,{target:'en',counts:[[2,3]]});
 await evaluate(sub+".getElementById('translation-confirm').close('cancel')");
 await seen(sub+".getElementById('editor-status').textContent.includes('未上传')");
 await seen("!"+sub+".getElementById('translate').disabled");
 assert.equal(requests.filter(x=>x.op==='run').length,0);
 await click(sub,'translate');
 await seen(sub+"?.getElementById('translation-confirm').open");
 await evaluate(sub+".getElementById('translation-confirm').close('ok')");
 await seen(sub+".querySelector('.cue textarea:nth-of-type(1)')&&"+sub+".getElementById('editor-status').textContent.includes('已补齐')");
 assert.deepEqual(requests.find(x=>x.op==='run').payload,{target:'en',texts:['早会','第二句']});
 await submit('帮我整理会议纪要，重点按负责人和截止时间列待办');
 await seen(help+"?.querySelectorAll('.assistant-choices button:not(:disabled)').length===2");
 await submit('2');
 const min=tool('会议纪要');await seen(min+"?.documentElement.classList.contains('assistant-media')");
 await seen(min+".getElementById('minutes-requirements').value.includes('负责人')");
 const wav=(()=>{const rate=16000,pcm=2*rate*2,x=Buffer.alloc(44+pcm);x.write('RIFF',0);x.writeUInt32LE(36+pcm,4);x.write('WAVEfmt ',8);x.writeUInt32LE(16,16);x.writeUInt16LE(1,20);x.writeUInt16LE(1,22);x.writeUInt32LE(rate,24);x.writeUInt32LE(2*rate,28);x.writeUInt16LE(2,32);x.writeUInt16LE(16,34);x.write('data',36);x.writeUInt32LE(pcm,40);return x.toString('base64');})();
 await evaluate("(()=>{const d="+min+";const w=d.defaultView;const input=d.getElementById('choose');const dT=new w.DataTransfer();dT.items.add(new w.File([Uint8Array.from(atob("+JSON.stringify(wav)+"),x=>x.charCodeAt(0))],'fixture.wav',{type:'audio/wav'}));input.files=dT.files;input.dispatchEvent(new w.Event('change'));})()");
 await click(min,'quote-audio');
 await seen(min+"?.getElementById('payment').open");
 await noHorizontalOverflow(min);await onScreenControls(min,'payment');await capture('confirm');
 const audio=requests.find(x=>x.path==='/api/subtitle-baidu'&&x.op==='quote');
 assert.deepEqual(audio.payload,{counts:[64000]});
 assert.equal(requests.filter(x=>x.path==='/api/subtitle-baidu'&&x.op==='run').length,0);
 await evaluate(min+".getElementById('payment').close('cancel')");
 await seen(min+".getElementById('audio-status').textContent.includes('未上传音频')");

 await put(min,'transcript','测试逐字稿：准备通知同事。');
 assert.equal(await evaluate(min+".getElementById('quote-minutes').disabled"),true);
 await click(min,'transcript-reviewed');await click(min,'quote-minutes');
 await seen(min+"?.getElementById('payment').open");
 const quote=requests.find(x=>x.kind==='minutes'&&x.op==='quote');
 assert.equal(typeof quote.payload.counts[0],'number');assert.deepEqual(Object.keys(quote.payload),['counts']);
 assert.equal(requests.filter(x=>x.kind==='minutes'&&x.op==='run').length,0);
 await evaluate(min+".getElementById('payment').close('cancel')");
 await seen(min+".getElementById('minutes-status').textContent.includes('未上传')");
 await seen("!"+min+".getElementById('quote-minutes').disabled");
 await put(min,'transcript','已校对逐字稿：准备通知同事。');
 assert.equal(await evaluate(min+".getElementById('quote-minutes').disabled"),true);
 await click(min,'transcript-reviewed');await click(min,'quote-minutes');await seen(min+"?.getElementById('payment').open");
 await evaluate(min+".getElementById('payment').close('pay')");
 await seen("!"+min+".getElementById('result-step').hidden");
 await noHorizontalOverflow(min);await capture('minutes');
 assert.match(await evaluate(min+".getElementById('result-preview').textContent"),/负责人：未明确｜截止：未明确/);
 assert.equal(requests.filter(x=>x.path==='/api/subtitle-baidu'&&x.op==='run').length,0);
 await call('Browser.setDownloadBehavior',{behavior:'allow',downloadPath:profile});
 await click(min,'download-md');
 let markdown='';for(let i=0;i<40&&!markdown;i++){try{markdown=await readFile(join(profile,'会议纪要.md'),'utf8');}catch{await delay(100);}}
 assert.match(markdown,/负责人：未明确｜截止：未明确/);
 await click(sub,'export-srt');
 let exported='';for(let i=0;i<40&&!exported;i++){try{exported=await readFile(join(profile,'视频-字幕.srt'),'utf8');}catch{await delay(100);}}
 assert.match(exported,/早会/);assert.match(exported,/00:00:03,000 --> 00:00:04,000/);
 const run=requests.find(x=>x.kind==='minutes'&&x.op==='run');
 assert.match(run.payload.transcript,/已校对/);assert.ok(run.quote);
 assert.equal(requests.filter(x=>x.path==='/api/site-help').length,0);
 console.log('Verified real mobile-size Discover widget: typed source/output choices, nested upload/review, exact cue edit, signed quotes before paid translation and minutes, cancellation without send, editable minutes and unspecified fields.');
}finally{ws?.close();browser.kill();server.close();await delay(200);await rm(profile,{recursive:true,force:true}).catch(()=>{});}
