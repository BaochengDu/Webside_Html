import {walletCoins,walletStatus} from './wallet-balance.mjs?v=1';
const $=id=>document.getElementById(id);
const search=new URLSearchParams(location.search);
const assistantMode=parent!==window&&search.get('from')==='assistant'&&search.get('widget')==='1';
if(assistantMode){
 document.documentElement.classList.add('assistant-media');
 $('assistant-reviewed').hidden=false;
 if(search.get('mode')==='text')requestAnimationFrame(()=>$('text-step').scrollIntoView());
 let received=false;
 addEventListener('message',event=>{
  if(event.origin!==location.origin||event.source!==parent||received||event.data?.type!=='tongchat-meeting-brief'||typeof event.data?.value!=='string')return;
  received=true;
  if(!$('minutes-requirements').value){$('minutes-requirements').value=event.data.value.slice(0,180);$('minutes-requirements').dispatchEvent(new Event('input'));}
 });
}
const RATE=16000, MIN_BYTES=RATE*2, MAX_SECONDS=600, MAX_BYTES=35*1024*1024;
const webPrice='site_fixed_v1', signed='X-Bowen-Quote', reqHeader='X-Bowen-Request';
let account=false,busy=false,audioFile=null,audioJob=null,minutesJob=null,transcribing=false;
let resultStructure=null, originalDraft='';
const clearStatus=id=>{$(id).textContent='';};
const say=(id,t)=>{$(id).textContent=t;};
function total(quanta,units){
 if(!/^\d+$/.test(String(quanta))||!/^\d+$/.test(String(units))||BigInt(units)<=0n)return '未知';
 const a=BigInt(quanta), b=BigInt(units), dec=(a%b*10000n+b-1n)/b;
 const whole=(a/b)+(dec/10000n), rest=dec%10000n;
 return whole.toString()+(rest?'.'+rest.toString().padStart(4,'0').replace(/0+$/,''):'');
}
function reportBalance(d){
 const value=walletCoins(d?.balance_quanta,d?.units_per_coin);
 if(value!==null)say('current-balance','剩余 '+value);
}
async function session(){
 const r=await fetch('/api/cloud-session',{method:'PUT',cache:'no-store',signal:AbortSignal.timeout(12000),
  headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'bowen_account',args:{}})});
 if(!r.ok){
  account=false;say('current-balance',r.status===401?'请登录后使用':'暂时无法读取钱包');render();
  throw new Error(r.status===401?'请先登录，在登录页返回后再选录音。':'钱包暂时不可用，请重试。');
 }
 account=true;const data=await r.json(), a=Array.isArray(data)?data[0]:data;
 say('current-balance',walletStatus(a));
 render();
}
async function api(segment,op,body){
 const q=new URLSearchParams({billing:'precise',price:webPrice,op});
 if(segment.kind==='minutes')q.set('tool','minutes');
 const headers={[reqHeader]:segment.id,'Content-Type':body instanceof ArrayBuffer?'application/octet-stream':'application/json'};
 if(segment.quote)headers[signed]=segment.quote.quote_token;
 let r;
 try{
  r=await fetch('/api/subtitle-'+(segment.kind==='minutes'?'translate':'baidu')+'?'+q,{
   method:'POST',headers,body:body instanceof ArrayBuffer?body:JSON.stringify(body),cache:'no-store',redirect:'error',
   signal:AbortSignal.timeout(op==='run'?85000:15000)
  });
 }catch{throw new Error(op==='run'?'网络未返回任务结果。请查原任务，不要重复开始。':'网络暂不可用，请重试。');}
 const d=await r.json().catch(()=>null);
 if(!r.ok||!d){const e=new Error(d?.error||'暂时没有结果，请稍后重试。');e.status=r.status;throw e;}
 return d;
}
async function price(segment){return api(segment,'quote',{counts:segment.counts??[segment.size]});}
function confirm(cap,units,title,details){
 const d=$('payment');d.returnValue='cancel';say('payment-title',title);
 say('payment-text','本次最多扣除 '+total(cap,units)+' 潼币。');
 say('payment-extra',details);
 return new Promise(resolve=>{
  d.addEventListener('close',()=>resolve(d.returnValue==='pay'),{once:true});
  d.showModal();
 });
}
function render(){
 $('choose').disabled=busy||Boolean(audioJob&&!audioJob.complete&&audioJob.started);
 $('quote-audio').disabled=busy||!audioFile||Boolean(audioJob&&!audioJob.complete&&audioJob.started);
 $('quote-minutes').disabled=busy||(assistantMode&&!$('transcript-reviewed').checked)||!$('transcript').value.trim()||Boolean(minutesJob?.attempted&&!minutesJob.done);
 $('download-text').disabled=!$('transcript').value.trim();
 $('transcript').readOnly=transcribing;
 $('minutes-requirements').readOnly=busy||Boolean(minutesJob?.attempted&&!minutesJob.done);
 $('continue-audio').hidden=!audioJob?.started||Boolean(audioJob?.complete);$('continue-audio').disabled=busy;
 $('recover-minutes').hidden=!minutesJob?.attempted||Boolean(minutesJob?.done);$('recover-minutes').disabled=busy;
}
async function wrapped(status,task){
 if(busy)return;
 busy=true;render();
 try{await task();}catch(e){say(status,e instanceof Error?e.message:'操作未完成，请稍后再试。');}
 finally{busy=false;transcribing=false;render();}
}
function audioDuration(file){
 return new Promise((resolve,reject)=>{
  const player=document.createElement('audio'), url=URL.createObjectURL(file);
  function finish(x){
   clearTimeout(timer);player.onloadedmetadata=null;player.onerror=null;
   player.removeAttribute('src');player.load();URL.revokeObjectURL(url);resolve(x);
  }
  const timer=setTimeout(()=>finish(null),7000);
  player.preload='metadata';player.onload=null;player.onloadedmetadata=()=>finish(Number.isFinite(player.duration)?player.duration:null);
  player.onerror=()=>finish(null);player.src=url;
 });
}
async function decode(file){
 if(!file.size||file.size>MAX_BYTES)throw new Error('请选择 35 MB 内的音频文件。');
 const estimate=await audioDuration(file);
 if(estimate!=null&&estimate>MAX_SECONDS+.05)throw new Error('录音超过 10 分钟，请先分段。');
 const Audio=window.OfflineAudioContext||window.webkitOfflineAudioContext;
 if(!Audio)throw new Error('当前浏览器无法处理音频，请换 Chrome、Edge 或 Safari。');
 let b;
 try{b=await new Audio(1,1,RATE).decodeAudioData(await file.arrayBuffer());}
 catch{throw new Error('无法解码这份录音。请尝试 MP3、M4A 或 WAV。');}
 if(!b.length||b.duration<1||b.duration>MAX_SECONDS+.05)throw new Error('请选择 1 秒到 10 分钟的录音。');
 if(b.sampleRate!==RATE)throw new Error('当前浏览器返回了不兼容的采样率，请换浏览器。');
 const mono=new Float32Array(b.length);
 for(let ch=0;ch<b.numberOfChannels;ch++){
  const samples=b.getChannelData(ch);
  for(let k=0;k<mono.length;k++)mono[k]+=samples[k]/b.numberOfChannels;
 }
 const pieces=[];
 for(let i=0;i<mono.length;){
  let end=Math.min(mono.length,i+82*RATE);
  if(end<mono.length){
   const upper=Math.min(mono.length-1,i+89*RATE), low=i+72*RATE; let score=Infinity;
   for(let at=low;at<=upper;at+=1600){
    let energy=0;for(let j=at-800;j<at;j+=8)energy+=mono[j]**2;
    if(energy<score){score=energy;end=at;}
   }
  }
  const bytes=new ArrayBuffer((end-i)*2),v=new DataView(bytes);
  for(let k=i;k<end;k++){
   const x=Math.max(-1,Math.min(1,mono[k]));
   v.setInt16((k-i)*2,Math.round(x*(x<0?32768:32767)),true);
  }
  pieces.push({kind:'audio',data:bytes,size:bytes.byteLength,id:crypto.randomUUID(),offset:i/RATE});
  i=end;
 }
 return {duration:b.duration,pieces,started:false,complete:false,introTranscript:$('transcript').value};
}
async function quoteAll(job){
 // Quote requests contain only byte counts. No audio, filename, or text.
 for(const segment of job.pieces)segment.quote=await price(segment);
 return job.pieces.reduce((n,x)=>n+BigInt(x.quote.max_quanta),0n);
}
function stamp(s){
 s=Math.max(0,Math.floor(Number(s)||0));return String(Math.floor(s/60)).padStart(2,'0')+':'+String(s%60).padStart(2,'0');
}
function updateTranscript(job){
 const saved=job.pieces.filter(x=>x.receipt?.cues).flatMap(x=>x.receipt.cues.map(c=>'['+stamp(x.offset+c.start)+'] '+String(c.text).trim()));
 if(saved.length){$('transcript-reviewed').checked=false;$('transcript').value=[job.introTranscript.trim(),saved.join('\n')].filter(Boolean).join('\n\n').slice(0,12000);}
}
function receipts(job){
 const used=job.pieces.filter(s=>s.receipt?.charge_quanta);
 if(!used.length)return '已确认扣除 0 潼币。';
 const latest=used.at(-1).receipt;
 const amount=used.reduce((a,s)=>a+BigInt(s.receipt.charge_quanta),0n);
 return '已确认扣除 '+total(amount,latest.units_per_coin)+' 潼币。'+(walletCoins(latest.balance_quanta,latest.units_per_coin)===null?'':' 剩余 '+walletCoins(latest.balance_quanta,latest.units_per_coin)+'。');
}
async function settle(segment){
 if(segment.receipt)return segment.receipt;
 if(segment.attempted){
  const d=await api(segment,'status',{});
  if(d.cues||d.minutes){segment.receipt=d;reportBalance(d);return d;}
  if(d.settlement_state==='paid_result_expired')throw new Error('此任务已结算，但原结果已过可恢复期限。不会重复扣除。');
  if(d.settlement_state==='in_progress')throw new Error('原任务仍在运行，请稍后查询。');
  if(d.settlement_state==='released')throw new Error('原任务已结束且未扣币。请确认后重试本段。');
  if(!['not_found','not_launched'].includes(d.settlement_state))throw new Error('任务状态还不能确认。请稍后查询。');
 }
 if(Date.parse(segment.quote.expires_at)<Date.now()+1500){
  const old=BigInt(segment.quote.max_quanta),q=await price(segment);
  if(q.units_per_coin!==segment.quote.units_per_coin||BigInt(q.max_quanta)>old)throw new Error('单价已变化，不能用旧确认发起任务。');
  segment.quote=q;
 }
 segment.attempted=true;
 try{
  const d=await api(segment,'run',segment.data);segment.receipt=d;reportBalance(d);return d;
 }catch(e){
  if(e.status===401||e.status===402||e.status===429){segment.attempted=false;}
  throw e;
 }
}
async function runAudio(job){
 transcribing=true;render();
 for(const [i,s] of job.pieces.entries()){
  if(s.receipt||s.skipped)continue;
  say('audio-status','转写第 '+(i+1)+' / '+job.pieces.length+' 段…\n'+receipts(job));
  try{await settle(s);}
  catch(e){
   updateTranscript(job);
   if(String(e.message).includes('原任务已结束且未扣币')){
    // Never replace an unresolved job. A server-confirmed release can get a new ID.
    const retry={kind:s.kind,size:s.size,id:crypto.randomUUID(),data:s.data,offset:s.offset};
    retry.quote=await price(retry);
    if(BigInt(retry.quote.max_quanta)<=BigInt(s.quote.max_quanta)&&retry.quote.units_per_coin===s.quote.units_per_coin){
     if(await confirm(retry.quote.max_quanta,retry.quote.units_per_coin,'重试这一段','上一笔已释放且没有扣币。是否重新识别这一段？'))job.pieces[i]=retry;
     else s.skipped=true;
    }
   }
   throw new Error(e.message+'\n'+receipts(job)+' 已完成的段落不会再次扣除。');
  }
  s.data=null;updateTranscript(job);
 }
 job.complete=true;job.skipped=job.pieces.some(x=>x.skipped);
 say('audio-status',(job.skipped?'已保存成功识别的段落；有段落被跳过。':'转写完成，请先核对逐字稿。')+'\n'+receipts(job));
 $('text-step').scrollIntoView({block:'start'});
}
$('choose').addEventListener('change',event=>{
 const f=event.target.files?.[0];if(!f)return;
 audioFile=f;audioJob=null;say('file-info',f.name+' · '+(f.size/(1024**2)).toFixed(1)+' MB');clearStatus('audio-status');render();
});
$('quote-audio').onclick=()=>wrapped('audio-status',async()=>{
 if(!audioFile)return;
 say('audio-status','正在本机读取音频…');await session();
 const job=await decode(audioFile);const cap=await quoteAll(job);const units=job.pieces[0].quote.units_per_coin;
 say('file-info',audioFile.name+' · '+stamp(job.duration)+' · '+job.pieces.length+' 段');
 const ok=await confirm(cap,units,'确认转写录音','音频会按段发送给百度。只对成功返回的段落扣币。已有逐字稿会保留，新内容追加在后面。整理纪要需单独确认费用。');
 if(!ok){say('audio-status','已取消，未上传音频，未扣潼币。');return;}
 job.started=true;audioJob=job;await runAudio(job);
});
$('continue-audio').onclick=()=>wrapped('audio-status',async()=>{await session();await runAudio(audioJob);});
function groups(m){
 return [['讨论要点',m.topics],['会议决议',m.decisions],
 ['行动事项',m.actions.map(a=>a.task+'｜负责人：'+(a.owner||'未明确')+'｜截止：'+(a.due||'未明确'))],
 ['待确认问题',m.open]];
}
function makeDraft(m){
 return '# '+m.title+'\n\n## 摘要\n'+m.summary+'\n\n'+groups(m).map(([k,v])=>'## '+k+'\n'+(v.length?v.map(x=>'- '+x).join('\n'):'- 未明确提及')).join('\n\n')+'\n';
}
function element(tag,text){
 const node=document.createElement(tag);node.textContent=text;return node;
}
function renderMinutes(m){
 resultStructure=m;originalDraft=makeDraft(m);$('result-edit').value=originalDraft;
 paintResult();$('result-step').hidden=false;$('result-step').scrollIntoView({block:'start'});
}
function paintResult(){
 const div=$('result-preview'), m=resultStructure;
 if(!m)return;
 if($('result-edit').value!==originalDraft){div.replaceChildren(document.createTextNode($('result-edit').value));return;}
 div.replaceChildren(element('h3',m.title),element('p',m.summary));
 for(const [title,items] of groups(m)){
  div.append(element('h4',title));const list=document.createElement('ul');
  for(const it of items.length?items:['未明确提及'])list.append(element('li',it));div.append(list);
 }
}
async function minutesResult(job){
 try{
  const d=await settle(job);job.done=true;job.data=null;renderMinutes(d.minutes);
  say('minutes-status','纪要已生成，实扣 '+total(d.charge_quanta,d.units_per_coin)+' 潼币。'+
    (walletCoins(d.balance_quanta,d.units_per_coin)===null?'':' 剩余 '+walletCoins(d.balance_quanta,d.units_per_coin)+'。'));
 }catch(e){
  if(e.status===402||e.status===401||e.status===429||/已结束且未扣币|已结算，但原结果/.test(e.message))job.done=true;
  throw e;
 }
}
$('quote-minutes').onclick=()=>wrapped('minutes-status',async()=>{
 if(assistantMode&&!$('transcript-reviewed').checked)throw new Error('请先核对逐字稿。');
 const text=$('transcript').value.trim(),requirements=$('minutes-requirements').value.trim();
 if(!text||text.length>12000)throw new Error('请输入不超过 12000 字的逐字稿。');
 if(requirements.length>600)throw new Error('编写要求最多 600 字。');
 await session();
 const job={kind:'minutes',counts:requirements?[text.length,requirements.length]:[text.length],id:crypto.randomUUID(),
  data:requirements?{transcript:text,requirements}:{transcript:text}};
 job.quote=await price(job);
 const note=requirements?'本次价格已包含逐字稿和编写要求。确认后会把两者发给 DeepSeek，不发送录音；成功生成才扣币。':
  '只把当前逐字稿发给 DeepSeek，不发送录音；未填编写要求，将按默认格式整理。成功生成才扣币。';
 if(!await confirm(job.quote.max_quanta,job.quote.units_per_coin,'确认生成会议纪要',note)){
  say('minutes-status','已取消，未上传逐字稿或编写要求，未扣潼币。');return;
 }
 minutesJob=job;await minutesResult(job);
});
$('recover-minutes').onclick=()=>wrapped('minutes-status',async()=>{await session();await minutesResult(minutesJob);});
function download(name,body){
 const url=URL.createObjectURL(new Blob([body],{type:'text/plain;charset=utf-8'})),a=document.createElement('a');
 a.href=url;a.download=name;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),10000);
}
$('download-text').onclick=()=>download('会议逐字稿.txt','\uFEFF'+$('transcript').value.trim());
$('download-md').onclick=()=>download('会议纪要.md',$('result-edit').value.trim());
$('download-txt').onclick=()=>download('会议纪要.txt','\uFEFF'+$('result-edit').value.trim().replace(/^#{1,4}\s+/gm,''));
$('copy-result').onclick=async()=>{
 try{await navigator.clipboard.writeText($('result-edit').value.trim());say('download-status','已复制。');}
 catch{say('download-status','无法访问剪贴板，请下载文件。');}
};
$('transcript').addEventListener('input',()=>{$('transcript-reviewed').checked=false;render();});
$('transcript-reviewed').addEventListener('change',render);
$('minutes-requirements').addEventListener('input',e=>{
 say('requirements-count',e.target.value.length+' / 600');
});
$('result-edit').addEventListener('input',paintResult);
window.addEventListener('beforeunload',e=>{
 if((audioJob?.started&&!audioJob.complete)||(minutesJob?.attempted&&!minutesJob.done)||$('result-edit').value){
  e.preventDefault();e.returnValue='';
 }
});
session().catch(()=>{});
