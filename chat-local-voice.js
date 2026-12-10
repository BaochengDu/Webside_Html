const TARGET_RATE=16000;
const LIMIT_MS=20000;
const finishTimeout=90000;
const abortError=()=>new DOMException('录音已取消','AbortError');
export const usesDesktopCloudVoice=(nav=navigator)=>!nav.userAgentData?.mobile
 &&!/Android|iPhone|iPod|iPad|Mobile|BowenToolkit|BowenAvatar/i.test(nav.userAgent||'')
 &&!(nav.platform==='MacIntel'&&nav.maxTouchPoints>1);
const valid=cloud=>{
 const Audio=globalThis.AudioContext||globalThis.webkitAudioContext;
 return typeof Audio==='function'&&typeof globalThis.MediaRecorder==='function'&&(cloud||typeof globalThis.Worker==='function')&&!!navigator.mediaDevices?.getUserMedia;
};

export function monoPcm(sound){
 const channels=Array.from({length:Math.min(8,sound.numberOfChannels)},(_,i)=>sound.getChannelData(i));
 if(!channels.length||!sound.length||!sound.sampleRate)return new Float32Array();
 const ratio=sound.sampleRate/TARGET_RATE;
 const length=Math.min(TARGET_RATE*22,Math.floor(sound.length/ratio));
 const pcm=new Float32Array(length);
 for(let j=0;j<length;j++){
  const begin=Math.min(sound.length-1,Math.floor(j*ratio));
  const end=Math.min(sound.length,Math.max(begin+1,Math.floor((j+1)*ratio)));
  let value=0;
  for(const samples of channels)for(let k=begin;k<end;k++) value+=samples[k];
  pcm[j]=value/((end-begin)*channels.length);
 }
 return pcm;
}
export function insertDraft(input,text){
 const max=input.maxLength>0?input.maxLength:Infinity;
 const existing=input.value;
 const spacer=existing&&!/\s$/.test(existing)?' ':'';
 const room=Math.max(0,max-existing.length-spacer.length);
 if(!room)return false;
 const take=String(text).trim().slice(0,room).replace(/[\uD800-\uDBFF]$/,'');
 if(!take)return false;
 input.value=existing+spacer+take;
 input.dispatchEvent(new Event('input',{bubbles:true}));
 return true;
}

export function installLocalChatVoice({button,input,status,canRecord=()=>true,target=()=>null}){
 const cloud=usesDesktopCloudVoice();
 const androidWebView=/Android/i.test(navigator.userAgent)&&/;\s*wv\)|BowenToolkit|BowenAvatar/i.test(navigator.userAgent);
 function waitForForeground(job){
  if(!androidWebView||!document.hidden)return Promise.resolve(!document.hidden);
  return new Promise(resolve=>{
   const stop=ok=>{clearTimeout(timer);document.removeEventListener('visibilitychange',visible);job.controller.signal.removeEventListener('abort',cancelled);resolve(ok);};
   const visible=()=>{if(!document.hidden)stop(true);},cancelled=()=>stop(false);
   const timer=setTimeout(()=>stop(false),1800);
   document.addEventListener('visibilitychange',visible);job.controller.signal.addEventListener('abort',cancelled,{once:true});
  });
 }
 const native=/Android.*BowenNativeChat\/2(?:\s|$)/i.test(navigator.userAgent)&&window.parent===window;
 const nativeCommand=(command,j)=>window.prompt('bowen-local-mic:'+command,j.nativeId)==='ok';
 const processing=cloud?'正在用百度转成文字…':'正在设备上转成文字…';
 button.title=cloud?'普通话语音输入：录音会发给百度转写，不会自动发送文字。':'普通话语音输入：在设备上转写，录音不上传。';
 if(cloud&&status.dataset.discloseCloud==='true')status.textContent='语音由百度转写，不会自动发送文字。';
 const icon=button.querySelector('svg');
 async function cloudRecognize(pcm,job){
  const bytes=new ArrayBuffer(pcm.length*2),view=new DataView(bytes);
  for(let i=0;i<pcm.length;i++){const x=Math.max(-1,Math.min(1,pcm[i]));view.setInt16(i*2,Math.round(x<0?x*32768:x*32767),true);}
  const timer=setTimeout(()=>job.controller.abort(),18000);
  try{
   const r=await fetch('/api/deepseek-avatar-voice',{method:'POST',headers:{'Content-Type':'application/octet-stream'},body:bytes,cache:'no-store',signal:job.controller.signal});
   const x=await r.json().catch(()=>null);
   if(!r.ok)throw Error(typeof x?.error==='string'?x.error:'百度语音暂未响应，请稍后再试。');
   return typeof x?.text==='string'?x.text.trim():'';
  }catch(err){
   if(err.name==='AbortError'&&job===activeJob())say('语音转写已超时，可以先用键盘。');
   throw err;
  }finally{clearTimeout(timer);}
 }
 const activeJob=()=>job;
 let job=null,engine=null;
 const say=message=>{status.textContent=message;};
 const stopTracks=stream=>{for(const a of stream?.getTracks?.()||[])a.stop();};
 const closeAudio=j=>{if(j.audio&&j.audio.state!=='closed')void j.audio.close().catch(()=>{});};
 const clear=j=>{clearTimeout(j.end);clearTimeout(j.nativeTimer);stopTracks(j.stream);closeAudio(j);};
 function update(){
  const label=job?.phase==='recording'?'停止录音':'语音输入';
  button.setAttribute('aria-label',label);
  if(!icon)button.textContent=label;
  button.setAttribute('aria-pressed',String(job?.phase==='recording'));
  button.disabled=!canRecord()||!!job&&job.phase!=='recording';
 }
 function cancel(){
  if(!job)return;
  const expired=job;job=null;
  expired.controller.abort();
  if(expired.nativeId&&document.visibilityState!=='hidden')nativeCommand('cancel',expired);
  if(expired.recorder&&expired.recorder.state!=='inactive'){try{expired.recorder.stop();}catch{}}
  clear(expired);say('');update();
 }
 function allowed(j){return job===j&&!j.controller.signal.aborted&&canRecord()&&target()===j.target;}
 function recognize(pcm,j){
  return new Promise((resolve,reject)=>{
   const signal=j.controller.signal;
   if(signal.aborted){reject(abortError());return;}
   try{engine??=new Worker(new URL('/subtitle-asr-worker.js?v=3',location.origin));}catch(e){reject(e);return;}
   const w=engine;
   const dispose=()=>{
    clearTimeout(timer);signal.removeEventListener('abort',onAbort);w.removeEventListener('message',onMessage);w.removeEventListener('error',onFault);
   };
   const fail=e=>{dispose();w.terminate();if(engine===w)engine=null;reject(e);};
   const onFault=()=>fail(Error('本地模型暂时没能启动，请重试。'));
   const onAbort=()=>fail(abortError());
   const onMessage=e=>{
    if(e.data?.type==='result'){
     dispose();
     const cues=Array.isArray(e.data.cues)?e.data.cues:[];
     resolve(cues.map(x=>typeof x?.text==='string'?x.text.trim():'').filter(Boolean).join(''));
    }else if(e.data?.type==='error'){fail(Error(e.data.message||'本地语音识别失败。'));}
    else if(e.data?.type==='progress'&&allowed(j)){
     if(e.data.phase==='download')say('正在加载本地普通话模型，首次可能较慢。录音不会上传。');
     else say('正在设备上转成文字…');
    }
   };
   const timer=setTimeout(()=>fail(Error('本地模型加载或识别超时，请检查网络再试。录音没有上传。')),finishTimeout);
   signal.addEventListener('abort',onAbort,{once:true});w.addEventListener('message',onMessage);w.addEventListener('error',onFault);
   try{w.postMessage({type:'transcribe',pcm},[pcm.buffer]);}catch(e){fail(e);}
  });
 }
 function stop(j){
  if(!allowed(j))return cancel();
  clearTimeout(j.end);
  if(j.nativeId){
   j.phase='processing';say(processing);update();
   if(!nativeCommand('stop',j)){clear(j);job=null;say('录音已结束，请再试一次。');update();}
   return;
  }
  if(j.recorder?.state==='recording'){
   j.phase='processing';say(processing);update();
   j.recorder.stop();stopTracks(j.stream);
  }
 }
 async function transcribe(j){
  if(!allowed(j)){if(job===j)cancel();return;}
  try{
   const recording=new Blob(j.chunks,{type:j.recorder?.mimeType||j.chunks[0]?.type});
   j.chunks.length=0;
   if(recording.size===0)throw Error('这次没有录到声音，请再试一次。');
   const wave=await j.audio.decodeAudioData(await recording.arrayBuffer());
   if(!allowed(j))return;
   const pcm=monoPcm(wave);
   if(pcm.length<4000)throw Error('录音太短，请说完后再停止。');
   const words=cloud?await cloudRecognize(pcm,j):await recognize(pcm,j);
   if(!allowed(j))return;
   if(!words){say('没有听清，请再试一次。');return;}
   say(insertDraft(input,words)?'已写入输入框，可以修改后再发送。':'输入框已满，请先删掉部分文字。');
  }catch(e){if(allowed(j)&&e.name!=='AbortError')say(e.message||'转写失败，仍可用键盘输入。');}
  finally{clear(j);if(job===j){job=null;update();}}
 }
 async function begin(){
  if(job||!canRecord())return;
  if(native){
   const nativeId=Array.from(crypto.getRandomValues(new Uint8Array(16)),b=>b.toString(16).padStart(2,'0')).join('');
   const j={target:target(),controller:new AbortController(),nativeId,phase:'starting'};
   job=j;say('正在打开麦克风…');update();
   if(!nativeCommand('start',j)){job=null;say('暂时无法开启麦克风，请回到聊天后重试。');update();return;}
   j.nativeTimer=setTimeout(()=>{if(job===j){cancel();say('录音或转写超时，请再试一次。');}},finishTimeout);
   return;
  }
  if(!valid(cloud)){say('当前浏览器不支持语音输入，请用键盘或换最新版浏览器。');return;}
  const Audio=globalThis.AudioContext||globalThis.webkitAudioContext;
  const j={target:target(),controller:new AbortController(),chunks:[],phase:'starting'};
  job=j;say('正在请求麦克风权限…');update();
  try{
   j.audio=new Audio();
   const stream=await navigator.mediaDevices.getUserMedia({audio:{channelCount:1,echoCancellation:true,noiseSuppression:true},video:false});
   j.stream=stream;
   const foreground=await waitForForeground(j);
   if(!foreground&&job===j){cancel();say('请回到聊天页面，再点一次语音输入。');return;}
   if(!allowed(j)){clear(j);if(job===j){job=null;update();}return;}
   j.recorder=new MediaRecorder(stream);
   j.recorder.ondataavailable=e=>{if(allowed(j)&&e.data?.size)j.chunks.push(e.data);};
   j.recorder.onstop=()=>{stopTracks(j.stream);void transcribe(j);};
   j.recorder.onerror=()=>{if(allowed(j)){cancel();say('无法录音，请检查麦克风。');}};
   j.recorder.start();j.phase='recording';say(cloud?'正在录音，停止后由百度转写，最长 20 秒。':'正在录音，最长 20 秒。点「停止录音」开始转写。');
   j.end=setTimeout(()=>stop(j),LIMIT_MS);update();
  }catch(e){
   clear(j);
   if(job!==j)return;
   job=null;update();
   if(e.name==='NotAllowedError'||e.name==='SecurityError')say('请允许麦克风权限，再试一次。');
   else if(e.name==='NotReadableError'||e.name==='AbortError')say('麦克风暂时无法使用，请检查系统麦克风开关或其他应用是否正在录音。');
   else if(e.name==='NotFoundError')say('没有找到麦克风，请检查设备。');
   else say('无法开始录音，请确认麦克风可用。');
  }
 }
 if(native)window.addEventListener('bowen-native-voice',e=>{
  const j=job,d=e.detail;
  if(!j?.nativeId||d?.id!==j.nativeId||!allowed(j))return;
  if(d.type==='recording'&&j.phase==='starting'){
   j.phase='recording';say('正在录音，最长 20 秒。点麦克风停止。');update();
  }else if(d.type==='processing'){
   j.phase='processing';say(processing);update();
  }else if(d.type==='error'||d.type==='result'){
   clear(j);job=null;
   if(d.type==='result')say(insertDraft(input,d.value||'')?'已写入输入框，可以修改后再发送。':'未能写入输入框，请检查字数。');
   else say(d.value||'无法录音，请再试一次。');
   update();
  }
 });
 button.addEventListener('click',()=>{if(job?.phase==='recording')stop(job);else void begin();});
 window.addEventListener('pagehide',()=>{cancel();engine?.terminate();engine=null;});
 document.addEventListener('visibilitychange',()=>{if(document.hidden&&!(androidWebView&&job?.phase==='starting'))cancel();});
 window.addEventListener('message',e=>{
  if(window.parent!==window&&e.source===window.parent&&e.origin===location.origin&&e.data==='bowen-voice-stop')cancel();
 });
 update();
 return {cancel,update:()=>{if(job&&!allowed(job))cancel();else update();}};
}
