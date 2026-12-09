const RATE=16000;
function writeMono(dst, buffer, t) {
 const base=Math.round(t*RATE), sourceRate=buffer.sampleRate;
 const channels=Array.from({length:Math.min(16,buffer.numberOfChannels)},(_,i)=>buffer.getChannelData(i));
 for(let j=Math.max(0,-base),n=Math.min(dst.length-base,Math.round(buffer.length*RATE/sourceRate));j<n;j++){
  const i=Math.min(buffer.length-1,Math.floor(j*sourceRate/RATE));
  const e=Math.min(buffer.length,Math.max(i+1,Math.floor((j+1)*sourceRate/RATE)));
  let sum=0;for(const c of channels)for(let k=i;k<e;k++)sum+=c[k];
  dst[base+j]=sum/(channels.length*(e-i));
 }
}
async function browserFallback(file,duration,signal) {
 if(file.size>135e6||duration>750)throw new Error('浏览器不支持这个长片的音轨格式。请转成 H.264 + AAC 的 MP4，或导入 SRT。');
 const AC=globalThis.AudioContext||globalThis.webkitAudioContext;
 if(!AC)throw new Error('浏览器不支持读取音轨，请换用最新版浏览器。');
 const ctx=new AC();
 try {
  const b=await ctx.decodeAudioData(await file.arrayBuffer());signal.throwIfAborted();
  const length=Math.min(Math.round(b.duration*RATE),Math.ceil(duration*RATE));
  const out=new Float32Array(length);writeMono(out,b,0);
  return out;
 }catch(e){if(signal.aborted)signal.throwIfAborted();throw new Error('没有读到可识别的音轨。建议使用带 AAC 音频的 MP4。')}
 finally{await ctx.close().catch(()=>{})}
}
export async function decodeForSubtitles(file,duration,signal,notify=()=>{}) {
 if(!Number.isFinite(duration)||duration<=0||duration>3600)throw new Error('只支持不超过 60 分钟的视频。');
 const outLen=Math.ceil(duration*RATE);
 let input;
 try{
  const {Input,BlobSource,ALL_FORMATS,AudioBufferSink}=await import('https://cdn.jsdelivr.net/npm/mediabunny@1.66.5/dist/bundles/mediabunny.min.mjs');
  signal.throwIfAborted();input=new Input({source:new BlobSource(file),formats:ALL_FORMATS});
  const track=await input.getPrimaryAudioTrack();if(!track||!await track.canDecode())throw new Error('Audio decoder unavailable');
  const end=await track.computeDuration();
  const starts=await Promise.all([track.getFirstTimestamp(),input.getPrimaryVideoTrack().then(t=>t?.getFirstTimestamp())]);
  const start=Math.min(...starts.filter(Number.isFinite));
  if(!Number.isFinite(start)||!Number.isFinite(end))throw new Error('Audio timestamps unavailable');
  const out=new Float32Array(Math.min(outLen,Math.ceil(Math.max(0,end-Math.min(0,start))*RATE)));
  let last=-1,frames=0;
  for await (const item of new AudioBufferSink(track).buffers(start,start+duration+1)){
   signal.throwIfAborted();
   const t=item.timestamp-Math.min(0,start);
   writeMono(out,item.buffer,t);frames++;
   const percent=Math.max(0,Math.min(1,t/duration));if(percent-last>.012){last=percent;notify(percent)}
  }
  if(!frames||!out.length)throw new Error('No audio');
  notify(1);return out;
 }catch(e){if(signal.aborted)signal.throwIfAborted();return browserFallback(file,duration,signal)}
 finally{try{input?.dispose()}catch{}}
}
