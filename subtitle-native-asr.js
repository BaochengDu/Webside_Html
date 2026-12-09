const RATE=16000, FEED=RATE*3;
export const expectsNativeSubtitleASR=typeof navigator!=='undefined'&&/(?:^|\s)BowenToolkitNativeASR\/1(?:\s|$)/.test(navigator.userAgent);
let channel=null, seq=0, awaiting=null, active=false;
const abortError=()=>new DOMException('已取消','AbortError');
const unavailable=()=>new Error('未连接到工具箱内置模型。请返回工具导航后重新打开视频字幕，或更新工具箱。');

if(expectsNativeSubtitleASR){
  addEventListener('message',e=>{
    if(e.data!=='bowen-subtitle-asr-v1'||!e.ports?.[0])return;
    if(e.origin&&e.origin!=='null'&&e.origin!==location.origin)return;
    if(e.source&&e.source!==window)return;
    channel?.close();
    channel=e.ports[0];
    channel.onmessage=({data})=>{
      let d;try{d=JSON.parse(data)}catch{return}
      if(awaiting&&d.id===awaiting.id)awaiting.done(d.ok?null:new Error('内置模型没有完成这段识别，请重试。'),d.result);
    };
    channel.start();
  });
  window.__bowenNativeSubtitleReady=1;
  addEventListener('pagehide',()=>{
    awaiting?.done(abortError());channel?.close();channel=null;
  });
}

async function waitForConnection(signal){
  const end=Date.now()+18000;
  while(!channel&&Date.now()<end){
    signal.throwIfAborted();
    await new Promise(r=>setTimeout(r,120));
  }
  signal.throwIfAborted();
  if(!channel)throw unavailable();
}
function request(op,signal,pcm){
  return new Promise((resolve,reject)=>{
    if(signal.aborted){reject(abortError());return}
    if(!channel||awaiting){reject(unavailable());return}
    const id=++seq;
    let timer;
    const done=(error,out)=>{
      clearTimeout(timer);
      signal.removeEventListener('abort',onAbort);
      if(awaiting?.id===id)awaiting=null;
      if(error)reject(error);else resolve(out);
    };
    const cancel=()=>{try{channel?.postMessage(JSON.stringify({id,op:'cancel'}))}catch{}};
    const onAbort=()=>{cancel();done(abortError())};
    awaiting={id,done};signal.addEventListener('abort',onAbort,{once:true});
    timer=setTimeout(()=>{cancel();done(new Error('内置识别等待超时，请重试。'))},45000);
    try{channel.postMessage(JSON.stringify(pcm===undefined?{id,op}:{id,op,pcm}))}
    catch(e){done(unavailable())}
  });
}
function enc(samples){
  const data=new Uint8Array(samples.length*2);
  const view=new DataView(data.buffer);
  for(let i=0;i<samples.length;i++)view.setInt16(i*2,Math.max(-32768,Math.min(32767,Math.round(samples[i]*32768))),true);
  let s='';
  for(let j=0;j<data.length;j+=4096)s+=String.fromCharCode(...data.subarray(j,j+4096));
  return btoa(s);
}

export function sectionEnd(samples,start){
  const left=samples.length-start;
  if(left<=RATE*18)return samples.length;
  // Favor the quietest 160 ms around a cut, 12–17 seconds into the section.
  const target=start+RATE*15;let at=target,best=Infinity;
  for(let candidate=start+RATE*12;candidate<=start+RATE*17;candidate+=RATE/5){
    let sum=0;
    for(let i=candidate-1280;i<candidate+1280;i+=16){const x=samples[i];sum+=x*x}
    sum+=Math.abs(candidate-target)*1e-11;
    if(sum<best){best=sum;at=candidate}
  }
  return at;
}
export function nativeCues(result,shift,duration){
  const text=typeof result?.text==='string'?result.text.trim():'';
  if(!text||duration<=0)return [];
  const times=Array.isArray(result.times)?result.times.filter(x=>Number.isFinite(x)&&x>=0&&x<duration):[];
  const low=Math.min(duration-.01,Math.max(0,times[0]??0));
  const high=Math.min(duration,Math.max(low+.09,times.length?times.at(-1)+.30:duration));
  if(high<=low||low<0)return [];
  const glyphs=Array.from(text);
  const tokens=Array.isArray(result.tokens)?result.tokens:[];
  const aligned=times.length===tokens.length?times.filter((_,i)=>String(tokens[i]||'').startsWith('▁')):[];
  const reliable=aligned.length===glyphs.filter(g=>!/\s/.test(g)).length;
  let consumed=0,from=0,cursor=low;const cues=[];
  const marks=glyphs.map((g,i)=>reliable?(aligned[Math.min(aligned.length-1,(consumed+=/\s/.test(g)?0:1)-1)]??low):low+(high-low)*i/glyphs.length);
  for(let i=0;i<glyphs.length;i++){
    const next=marks[i+1]??high,last=i===glyphs.length-1;
    if(!last&&i-from<19&&next-cursor<5.8&&!(i-from>4&&/[。！？；.!?;]/.test(glyphs[i])))continue;
    const cut=Math.min(high,Math.max(cursor+.13,last?high:next-.035));
    if(!last&&(cut>=high||glyphs.length-i<=3))continue;
    const phrase=glyphs.slice(from,i+1).join('').trim();
    if(phrase&&cut>cursor)cues.push({start:shift+cursor,end:shift+cut,text:phrase});
    cursor=Math.max(cut,Math.min(high,next));from=i+1;
  }
  return cues.length?cues:[{start:shift+low,end:shift+high,text}];
}
export async function nativeSubtitleTranscribe(pcm,signal,notify){
  if(active)throw unavailable();
  if(!(pcm instanceof Float32Array)||pcm.length<4000)throw new Error('没有可识别的音频，或音频太短。');
  if(pcm.length>RATE*3600+RATE)throw new Error('视频不能超过 60 分钟。');
  active=true;
  try{
    notify({phase:'initialize',progress:0});
    await waitForConnection(signal);
    const all=[];
    for(let start=0;start<pcm.length;){
      signal.throwIfAborted();
      let end=sectionEnd(pcm,start);
      if(pcm.length-end<4000)end=pcm.length;
      await request('begin',signal);
      for(let p=start;p<end;p+=FEED){
        signal.throwIfAborted();
        const q=Math.min(end,p+FEED);
        await request('feed',signal,enc(pcm.subarray(p,q)));
        notify({phase:'recognize',progress:q/pcm.length});
      }
      const result=await request('finish',signal);
      all.push(...nativeCues(result,start/RATE,(end-start)/RATE));
      start=end;
    }
    return all;
  }finally{active=false}
}
