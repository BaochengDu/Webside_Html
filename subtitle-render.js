const codecs=[['video/mp4;codecs=avc1.42001f,mp4a.40.2','mp4'],['video/webm;codecs=vp8,opus','webm'],['video/webm','webm']];
function wrap(ctx,txt,width){
 const lines=[];
 for(const raw of txt.split('\n')){
  let line='';
  for(const word of raw.match(/[\x21-\x7e]+\s*|\s+|[^\x00-\x7f]/gu)||[]){
   if(line&&ctx.measureText(line+word).width>width){lines.push(line.trimEnd());line=''}
   if(ctx.measureText(word).width<=width){line+=word;continue}
   for(const c of word){if(line&&ctx.measureText(line+c).width>width){lines.push(line.trimEnd());line=''}line+=c}
  }
  if(line.trim())lines.push(line.trim());
 }
 return lines;
}
function writeCaption(ctx,w,h,style,ratio,base,rows,time,bilingual,pointer){
 while(pointer.i<rows.length&&rows[pointer.i].end<=time)pointer.i++;
 const c=rows[pointer.i];if(!c||time<c.start||time>=c.end)return;
 const fs=Math.max(9,w*ratio), en=fs*.77;
 const stack=[];
 for(const [text,s,color] of [[c.text,fs,style==='yellow'?'#ffe067':'#fff'],[bilingual?c.en:'',en,'#fff']]){
  if(!text)continue;ctx.font=`760 ${s}px "PingFang SC","Microsoft Yahei",system-ui,sans-serif`;
  for(const line of wrap(ctx,text,w*.88).slice(0,6))stack.push({line,s,color});
 }
 let y=h*(1-base)-stack.reduce((sum,row)=>sum+row.s*1.25,0);
 for(const {line,s,color} of stack){
  ctx.font=`760 ${s}px "PingFang SC","Microsoft Yahei",system-ui,sans-serif`;
  ctx.textAlign='center';ctx.textBaseline='top';ctx.lineJoin='round';
  if(style==='box'){
   const tw=ctx.measureText(line).width;ctx.fillStyle='rgba(0,0,0,.70)';ctx.fillRect((w-tw)/2-s*.24,y,tw+s*.48,s*1.24);
  }else{
   ctx.strokeStyle='#000';ctx.lineWidth=Math.max(2,s*.10);ctx.strokeText(line,w/2,y+s*.08);
  }
  ctx.fillStyle=color;ctx.fillText(line,w/2,y+s*.08);y+=s*1.25;
 }
}
export async function renderWithSubtitles({video,rows,style,ratio,base,bilingual,signal,progress}){
 if(!window.MediaRecorder||!HTMLCanvasElement.prototype.captureStream)throw new Error('此浏览器不能导出带字幕视频；仍可导出 SRT 或 ASS。');
 if(!rows.length)throw new Error('请先生成字幕。');
 const [mime,ext]=codecs.find(x=>MediaRecorder.isTypeSupported(x[0]))||[];
 if(!mime)throw new Error('没有兼容的视频编码器。建议用新版 Chrome 或 Edge。');
 const AC=window.AudioContext||window.webkitAudioContext;
 if(!AC)throw new Error('此浏览器无法保留音轨，请导出 SRT 或 ASS。');
 const ac=new AC();
 const v=document.createElement('video');v.playsInline=true;v.preload='auto';
 v.style.cssText='position:fixed;left:-2000px;top:0;width:180px;height:120px;pointer-events:none';document.body.append(v);
 let canvasStream,destination,rec,ctx,disk,loop,err,cleanupAbort,onHide,written=0,bytes=0;
 const parts=[];let queue=Promise.resolve();
 try{
  const useDisk=video.duration>720&&typeof window.showSaveFilePicker==='function';
  const audioStart=ac.resume();audioStart.catch(()=>{});
  if(useDisk){
   const f=await window.showSaveFilePicker({suggestedName:'带字幕的视频.'+ext,types:[{description:'视频',accept:{['video/'+ext]:['.'+ext]}}]});disk=await f.createWritable();
  }
  await audioStart;signal.throwIfAborted();
  const canvas=document.createElement('canvas'),s=Math.min(1,1920/Math.max(video.videoWidth,video.videoHeight),1080/Math.min(video.videoWidth,video.videoHeight));
  canvas.width=Math.max(2,Math.floor(video.videoWidth*s/2)*2);canvas.height=Math.max(2,Math.floor(video.videoHeight*s/2)*2);
  const w=canvas.width,h=canvas.height;ctx=canvas.getContext('2d',{alpha:false});
  canvasStream=canvas.captureStream(30);destination=ac.createMediaStreamDestination();
  ac.createMediaElementSource(v).connect(destination);
  const stream=new MediaStream([...canvasStream.getVideoTracks(),...destination.stream.getAudioTracks()]);
  rec=new MediaRecorder(stream,{mimeType:mime,videoBitsPerSecond:video.duration>720?1_400_000:3_100_000,audioBitsPerSecond:96000});
  const end=new Promise((resolve,reject)=>{
    const fail=e=>{err=e;reject(e)};
    rec.onstop=resolve;rec.onerror=()=>fail(new Error('浏览器的视频编码失败。'));
    v.onerror=()=>fail(new Error('浏览器无法读取视频。'));
    v.onended=()=>{if(rec.state!=='inactive')rec.stop()};
    cleanupAbort=()=>fail(new DOMException('已取消导出。','AbortError'));
    signal.addEventListener('abort',cleanupAbort,{once:true});
    onHide=()=>{if(document.hidden)fail(new Error('导出时页面被切到后台，已停止以免画面与声音不同步。'))};
    document.addEventListener('visibilitychange',onHide);
  });
  end.catch(()=>{});
  rec.ondataavailable=e=>{
   if(!e.data.size||err)return;
   bytes+=e.data.size;
   if(disk){
    const chunk=e.data;
    queue=queue.then(()=>disk.write(chunk)).then(()=>{written+=chunk.size}).catch(()=>{
     err=new Error('无法写入导出文件。');if(rec.state==='recording')rec.stop()
    });
   }else if(bytes>290*1024*1024){
    err=new Error('视频超出浏览器内存导出上限。可用支持直接保存文件的桌面 Chrome，或导出 SRT/ASS。');if(rec.state==='recording')rec.stop()
   }else parts.push(e.data);
  };
  v.src=video.currentSrc;
  const pointer={i:0};let last=-1,started=false;
  await Promise.race([
   new Promise((resolve,reject)=>{
    function first(){
     if(started||v.readyState<2)return;started=true;
     ctx.drawImage(v,0,0,w,h);writeCaption(ctx,w,h,style,ratio,base,rows,0,bilingual,pointer);
     rec.start(1000);
     v.play().then(resolve,reject);
    }
    v.addEventListener('loadeddata',first,{once:true});v.load();first();
   }),
   end.then(()=>{throw new Error('视频未能开始导出。')}),
  ]);
  const draw=()=>{
   if(!err&&rec.state==='recording'){
    ctx.drawImage(v,0,0,w,h);writeCaption(ctx,w,h,style,ratio,base,rows,v.currentTime,bilingual,pointer);
    const p=v.currentTime/v.duration;if(p-last>.005){last=p;progress(p)}
    loop=requestAnimationFrame(draw);
   }
  };
  draw();await end;await queue;
  if(err)throw err;
  if(disk){await disk.close();disk=null;if(!written)throw new Error('未写入视频数据。');return {saved:true,ext}}
  const blob=new Blob(parts,{type:rec.mimeType||mime});if(blob.size<100)throw new Error('没有生成可下载的视频。');
  return {blob,ext};
 }finally{
  cancelAnimationFrame(loop);if(cleanupAbort)signal.removeEventListener('abort',cleanupAbort);if(onHide)document.removeEventListener('visibilitychange',onHide);
  if(rec?.state==='recording'){try{rec.stop()}catch{}}
  v.pause();v.removeAttribute('src');v.load();v.remove();canvasStream?.getTracks().forEach(x=>x.stop());destination?.stream.getTracks().forEach(x=>x.stop());
  if(disk){await queue.catch(()=>{});await disk.abort().catch(()=>{})}
  ac.close().catch(()=>{});
 }
}
