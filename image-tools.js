'use strict';
(() => {
const $ = id => document.getElementById(id);
const allowed = /\.(jpe?g|png|webp|heic|heif)$/i, photoType = /^image\/(jpeg|png|webp|heic|heif)$/i;
const assistQuery=new URLSearchParams(location.search);
const assistMode=assistQuery.get('assist');
const assistCompress=assistMode==='compress';
let autoAssist=['compress','format','resize'].includes(assistMode);
const assistFormat=({'jpg':'image/jpeg','png':'image/png','webp':'image/webp'})[assistQuery.get('format')]||'image/webp';
const palette = [...document.querySelectorAll('[data-color]')];
const fmt = {'image/jpeg':'jpg','image/png':'png','image/webp':'webp'};
const photoSizes = {
 passport:{mm:[33,48],px:[390,567],dpi:300, suggested:'#ffffff',note:'中国护照纸质照参考：33 × 48 mm，白底；头顶距上边约 3–5 mm。电子申报像素或文件大小请以办理入口为准。'},
 identity:{mm:[26,32],px:[358,441],dpi:350,suggested:'#ffffff',note:'居民身份证参考：26 × 32 mm，358 × 441 px，白底。可能要求指定采集渠道、校验或回执。'},
 one:{mm:[25,35],px:[295,413],dpi:300,suggested:'#ffffff',note:'标准一寸：25 × 35 mm，295 × 413 px。底色和大小上限按报名要求选择。'},
 two:{mm:[35,49],px:[413,579],dpi:300,note:'常用二寸：35 × 49 mm，413 × 579 px。和护照用的小二寸不同。'}
};
const portraitPalette={blue:'#438edb',red:'#db2735',white:'#ffffff',original:'original'};
const requestedColor=assistMode==='portrait'&&Object.hasOwn(portraitPalette,assistQuery.get('color'))?portraitPalette[assistQuery.get('color')]:'original';
const state = {mode:'batch',batch:[],batchOutputs:[],batchBusy:false,photo:null,photoBusy:false,masking:false,background:requestedColor,crop:{x:.5,y:.5,zoom:1},pointer:null,result:null};
const pCanvas = $('portraitPreview');
const tick = () => new Promise(r => setTimeout(r,0));
const between = (n,lo,hi)=>Math.max(lo,Math.min(hi,n));
const bytes = n=>n<1e6 ? (n/1000).toFixed(n<100_000 ? 1 : 0)+' KB' : (n/1e6).toFixed(2)+' MB';
function note(where,msg,error=false){const p=$(where+'Status');p.textContent=msg;p.dataset.error=String(error);}
function intInput(id,min,max,nickname){
 const input=$(id); if(input.validity.badInput) throw Error(nickname+'请输入数字。');
 if(!input.value.trim())return null;
 const v=Number(input.value);if(!Number.isSafeInteger(v)||v<min||v>max)throw Error(nickname+'请输入 '+min+'–'+max+' 之间的整数。');
 return v;
}
function pickMode(mode){
 if(mode===state.mode)return;
 state.mode=mode;$('batch').hidden=mode!=='batch';$('portrait').hidden=mode!=='portrait';
 $('modeBatch').setAttribute('aria-pressed',String(mode==='batch'));$('modePortrait').setAttribute('aria-pressed',String(mode==='portrait'));
 if(mode==='portrait') drawPreview();
}
function imageValid(f){return f.size>0&&(allowed.test(f.name)||photoType.test(f.type));}
function makeCanvas(w,h){const c=document.createElement('canvas');c.width=w;c.height=h;return c;}
function disposeCanvas(c){if(c){c.width=1;c.height=1;}}
async function loadImage(file){
 const url=URL.createObjectURL(file);const img=new Image();
 try{
  await new Promise((ok,no)=>{img.onload=ok;img.onerror=no;img.src=url;});
  if(!img.naturalWidth||!img.naturalHeight)throw Error('decode');
  if(img.naturalWidth*img.naturalHeight>80_000_000)throw Error('pixels');
  return {img,w:img.naturalWidth,h:img.naturalHeight,close(){URL.revokeObjectURL(url);img.removeAttribute('src');}};
 }catch(err){
  URL.revokeObjectURL(url);img.removeAttribute('src');
  throw Error(err?.message==='pixels'?'图片像素太大（上限 8000 万），请先缩小原图。':'无法打开图片。如果是 HEIC，请先转 JPG 或 PNG 后再试。');
 }
}
function encode(c,type,quality){
 return new Promise((ok,no)=>c.toBlob(blob=>{
  if(!blob||blob.type!==type)no(Error('这个浏览器不支持导出 '+fmt[type].toUpperCase()+'。可尝试 JPG 或 PNG。'));
  else ok(blob);
 },type,quality));
}
function resize(w,h,maxW,maxH){
 const limit=Math.min(1,(maxW||8192)/w,(maxH||8192)/h,Math.sqrt(16_000_000/(w*h)),8192/w,8192/h);
 return [Math.max(1,Math.floor(w*limit)),Math.max(1,Math.floor(h*limit))];
}
function raster(src,w,h,type){
 const c=makeCanvas(w,h), ctx=c.getContext('2d',{alpha:type!=='image/jpeg'});
 if(type==='image/jpeg'){ctx.fillStyle='#fff';ctx.fillRect(0,0,w,h);}
 ctx.imageSmoothingQuality='high';ctx.drawImage(src,0,0,w,h);return c;
}
async function fitEncoded(create,dims,type,cap,allowResize){
 let [w,h]=dims;
 for(let pass=0;pass<13;pass++){
  const c=create(w,h);
  try{
   const normal=await encode(c,type,type==='image/png'?undefined:.94);
   if(!cap||normal.size<=cap)return {blob:normal,w,h};
   let smallest=normal;
   if(type!=='image/png'){
    let low=.32,high=.94;
    smallest=await encode(c,type,low);
    if(smallest.size<=cap){
     let best=smallest;
     for(let j=0;j<8;j++){
      const q=(low+high)/2,b=await encode(c,type,q);
      if(b.size<=cap){best=b;low=q;}else high=q;
     }
     return {blob:best,w,h};
    }
   }
   if(!allowResize)throw Error('这个大小上限无法在保持证件照像素的同时达到。请调高上限；不会自动缩小证件照。');
   const ratio=between(Math.sqrt(cap/smallest.size)*.92,.24,.86);
   const next=[Math.max(1,Math.floor(w*ratio)),Math.max(1,Math.floor(h*ratio))];
   if(next[0]===w&&next[1]===h)break;
   [w,h]=next;
  }finally{disposeCanvas(c);}
 }
 throw Error('无法压到这个上限，请提高上限或改用 JPG。');
}
function trimName(name){return name.replace(/\.[^.]+$/,'').replace(/[\\/:*?"<>|\u0000-\u001f]/g,'_').slice(0,90)||'图片';}
function clearBatchResults(){
 for(const o of state.batchOutputs) {URL.revokeObjectURL(o.url);URL.revokeObjectURL(o.preview);}
 state.batchOutputs=[];$('batchResults').replaceChildren();$('zipBatch').hidden=true;
 if($('zipFile').hasAttribute('href')){URL.revokeObjectURL($('zipFile').href);$('zipFile').removeAttribute('href');}
}
function batchControls(){
 const ids=['batchPick','batchPicker','clearBatch','format','limit','widthMax','heightMax'];
 for(const id of ids)$(id).disabled=state.batchBusy;
 for(const b of document.querySelectorAll('[data-kb]'))b.disabled=state.batchBusy;
 $('runBatch').disabled=state.batchBusy||!state.batch.length;
 $('runBatch').textContent=state.batchBusy?'正在处理…':'处理图片';
 $('batchSelection').hidden=!state.batch.length;
 $('batchCount').textContent=state.batch.length+' 张图片';
}
function renderSelected(){
 $('batchFiles').replaceChildren();
 state.batch.forEach((f,i)=>{
  const li=document.createElement('li'), line=document.createElement('div'), name=document.createElement('span'), rm=document.createElement('button');
  line.className='between';name.textContent=f.name+' · '+bytes(f.size);
  rm.type='button';rm.className='plain';rm.textContent='移除';rm.setAttribute('aria-label','移除 '+f.name);rm.disabled=state.batchBusy;
  rm.onclick=()=>{state.batch.splice(i,1);clearBatchResults();note('batch','');renderSelected();};
  line.append(name,rm);li.append(line);$('batchFiles').append(li);
 });
 batchControls();
}
function addBatch(files){
 if(state.batchBusy||!files.length)return;
 const skipped=[];let size=state.batch.reduce((n,f)=>n+f.size,0);
 for(const f of files){
  if(!imageValid(f)){skipped.push('“'+f.name+'”格式不支持或文件为空');continue;}
  if(state.batch.length>=16||size+f.size>60_000_000){skipped.push('已到 16 张或 60 MB 上限');break;}
  state.batch.push(f);size+=f.size;
 }
 clearBatchResults();renderSelected();note('batch',skipped.slice(0,2).join('；'),!!skipped.length);
 if(autoAssist&&state.batch.length&&!skipped.length)void runBatch();
}
function batchRow(o){
 const card=document.createElement('article');card.className='output-card';
 const title=document.createElement('p');title.textContent=o.filename;card.append(title);
 const pair=document.createElement('div');pair.className='pair';
 for(const [src,label] of [[o.preview,'原图 '+o.before], [o.url,'输出 '+o.after]]){
  const fig=document.createElement('figure'), img=document.createElement('img'), cap=document.createElement('figcaption');
  img.src=src;img.alt=label;img.decoding='async';cap.textContent=label;fig.append(img,cap);pair.append(fig);
 }
 const a=document.createElement('a');a.className='btn';a.href=o.url;a.download=o.filename;a.textContent='下载 '+o.ext.toUpperCase();
 card.append(pair,a);$('batchResults').append(card);
}
function uniqueName(name,ext,used){
 let s=name+'.'+ext,i=2;while(used.has(s))s=name+'-'+(i++)+'.'+ext;used.add(s);return s;
}
async function runBatch(){
 if(state.batchBusy||!state.batch.length)return;
 let type=$('format').value,cap,maxW,maxH;
 try{cap=intInput('limit',5,20000,'大小上限');maxW=intInput('widthMax',1,8000,'最大宽度');maxH=intInput('heightMax',1,8000,'最大高度');}catch(e){note('batch',e.message,true);return;}
 clearBatchResults();state.batchBusy=true;renderSelected();
 const failures=[],used=new Set();
 try{
  for(const [i,f] of state.batch.entries()){
   note('batch','正在处理 '+(i+1)+' / '+state.batch.length+' …');await tick();let source,thumb;
   try{
    source=await loadImage(f);
    const dims=resize(source.w,source.h,maxW,maxH);
    const result=await fitEncoded((w,h)=>raster(source.img,w,h,type),dims,type,cap?cap*1000:autoAssist&&assistCompress?Math.max(1000,Math.min(20000000,Math.floor(f.size*.70))):null,true);
    const [tw,th]=resize(source.w,source.h,360,360);thumb=raster(source.img,tw,th,'image/png');
    const prev=await encode(thumb,'image/png');
    const filename=uniqueName(trimName(f.name)+'-处理后',fmt[type],used);
    const o={filename,ext:fmt[type],blob:result.blob,preview:URL.createObjectURL(prev),url:URL.createObjectURL(result.blob),before:source.w+'×'+source.h+' · '+bytes(f.size),after:result.w+'×'+result.h+' · '+bytes(result.blob.size)};
    state.batchOutputs.push(o);batchRow(o);
   }catch(e){failures.push(f.name+'：'+e.message);}
   finally{source?.close();disposeCanvas(thumb);}
  }
  const done=state.batchOutputs.length;
  note('batch',(done?'已完成 '+done+' 张。':'没有生成图片。')+(failures.length?' '+failures.slice(0,3).join('；')+(failures.length>3?' 等 '+failures.length+' 张失败。':''):''),!!failures.length);
  $('zipBatch').hidden=done<2;
  if(autoAssist&&done)$('batchStatus').scrollIntoView({block:'nearest'});
 }finally{state.batchBusy=false;renderSelected();}
}
function crc32(data){
 let crc=0xffffffff;for(const b of data){crc^=b;for(let i=0;i<8;i++)crc=(crc>>>1) ^ (0xedb88320&-(crc&1));}return(crc^0xffffffff)>>>0;
}
async function zipOutputs(){
 const list=state.batchOutputs.slice();if(list.length<2)return;
 $('zipBatch').disabled=true;
 try{
  const segments=[],index=[];let position=0,indexLength=0;
  for(const o of list){
   const file=new Uint8Array(await o.blob.arrayBuffer()), name=new TextEncoder().encode(o.filename), crc=crc32(file);
   function record(n){const a=new Uint8Array(n+name.length);a.set(name,n);return [a,new DataView(a.buffer)];}
   const [local,l]=record(30),[central,c]=record(46);
   l.setUint32(0,0x04034b50,true);l.setUint16(4,20,true);l.setUint16(6,2048,true);l.setUint16(12,33,true);l.setUint32(14,crc,true);l.setUint32(18,file.length,true);l.setUint32(22,file.length,true);l.setUint16(26,name.length,true);
   c.setUint32(0,0x02014b50,true);c.setUint16(4,20,true);c.setUint16(6,20,true);c.setUint16(8,2048,true);c.setUint16(14,33,true);c.setUint32(16,crc,true);c.setUint32(20,file.length,true);c.setUint32(24,file.length,true);c.setUint16(28,name.length,true);c.setUint32(42,position,true);
   segments.push(local,o.blob);index.push(central);position+=local.length+file.length;indexLength+=central.length;
  }
  const end=new DataView(new ArrayBuffer(22));end.setUint32(0,0x06054b50,true);end.setUint16(8,list.length,true);end.setUint16(10,list.length,true);end.setUint32(12,indexLength,true);end.setUint32(16,position,true);
  const file=$('zipFile');if(file.hasAttribute('href'))URL.revokeObjectURL(file.href);
  file.href=URL.createObjectURL(new Blob([...segments,...index,end.buffer],{type:'application/zip'}));file.click();
 }catch(_){note('batch','打包未完成，可以逐张下载。',true);}
 finally{$('zipBatch').disabled=false;}
}
let modelPromise, wasmUrl, maskJob;
const modelFiles = new Map();
const asset = name => new URL('vendor/photo/'+name,location.href).href;
const scriptCache=new Map();
function script(path){
 if(scriptCache.has(path))return scriptCache.get(path);
 const p=new Promise((ok,no)=>{
  const s=document.createElement('script');s.src=path;
  const failed=()=>{clearTimeout(timer);s.remove();no(Error('组件没有加载完成，请重试。'));};
  const timer=setTimeout(failed,12000);
  s.onload=()=>{clearTimeout(timer);ok();};s.onerror=failed;document.head.append(s);
 }).catch(e=>{scriptCache.delete(path);throw e;});
 scriptCache.set(path,p);return p;
}
function loadModel(){
 if(modelPromise)return modelPromise;
 modelPromise=(async()=>{
  if(typeof DecompressionStream!=='function'||typeof WebAssembly!=='object')throw Error('浏览器不支持自动抠图组件。');
  if(!wasmUrl){
   const controller=new AbortController();
   const timer=setTimeout(()=>controller.abort(),12000);
   let files;
   try{
    const response=await fetch(asset('model-assets.json')+'?v=8d06f44',{cache:'force-cache',credentials:'same-origin',signal:controller.signal});
    if(!response.ok)throw Error('模型下载失败');
    files=await response.json();
   }finally{clearTimeout(timer);}
   const unpack=text=>Uint8Array.from(atob(text),c=>c.charCodeAt(0));
   const compressed=unpack(files['engine.gz']);
   const decompressed=await new Response(new Blob([compressed]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
   for(const name of ['selfie_segmentation.tflite','selfie_segmentation_landscape.tflite','selfie_segmentation.binarypb']){
    modelFiles.set(name,URL.createObjectURL(new Blob([unpack(files[name])],{type:'application/octet-stream'})));
   }
   wasmUrl=URL.createObjectURL(new Blob([decompressed],{type:'application/wasm'}));
  }
  await script(asset('selfie_segmentation.js'));
  const model=new window.SelfieSegmentation({locateFile:name=>{
   if(/wasm_bin\.wasm$/.test(name))return wasmUrl;
   if(/wasm_bin\.js$/.test(name))return asset('selfie_segmentation_solution_wasm_bin.js');
   const leaf=name.split('/').pop();
   return modelFiles.get(leaf)||asset(leaf);
  }});
  model.setOptions({modelSelection:0,selfieMode:false});
  return model;
 })().catch(err=>{modelPromise=null;throw err;});
 return modelPromise;
}
function waitForMask(promise,ms,signal,onTimeout){
 return new Promise((resolve,reject)=>{
  const clear=()=>{clearTimeout(timer);signal.removeEventListener('abort',abort);};
  const abort=()=>{clear();reject(new DOMException('取消换底色','AbortError'));};
  const timer=setTimeout(()=>{clear();onTimeout?.();reject(Error('换底色超时'));},ms);
  signal.addEventListener('abort',abort,{once:true});
  promise.then(value=>{clear();resolve(value);},err=>{clear();reject(err);});
  if(signal.aborted)abort();
 });
}
async function learnedMask(source,signal){
 const model=await waitForMask(loadModel(),14000,signal);
 if(signal.aborted)throw new DOMException('取消换底色','AbortError');
 note('portrait','组件已就绪，正在本地识别人像…');
 await tick();
 if(signal.aborted)throw new DOMException('取消换底色','AbortError');
 const [w,h]=resize(source.width,source.height,640,640),input=raster(source,w,h,'image/png'),mask=makeCanvas(w,h);
 let received=false,complete=false;
 model.onResults(frame=>{
  if(signal.aborted||complete)return;
  mask.getContext('2d').drawImage(frame.segmentationMask,0,0,w,h);
  received=true;
 });
 const send=Promise.resolve().then(()=>model.send({image:input}));
 // Keep the temporary canvas alive until MediaPipe finishes using it.
 send.then(()=>disposeCanvas(input),()=>disposeCanvas(input));
 const retire=()=>{
  modelPromise=null;
  send.then(()=>Promise.resolve(model.close()).catch(()=>{}),()=>Promise.resolve(model.close()).catch(()=>{})).catch(()=>{});
 };
 try{
  await waitForMask(send,6000,signal,retire);
  if(!received)throw Error('未识别到人像。');
  const d=mask.getContext('2d').getImageData(0,0,w,h).data;
  let count=0;for(let i=3;i<d.length;i+=4)if(d[i]>160)count++;
  if(count/(w*h)<.035||count/(w*h)>.97)throw Error('未找到清晰的人像轮廓。');
  return mask;
 }catch(err){
  if(signal.aborted)retire();
  disposeCanvas(mask);
  throw err;
 }finally{complete=true;}
}
// Local fallback for even studio backgrounds. It only removes border-connected
// areas matching a consistent edge colour and declines complex scenes.
function plainMask(source){
 const [w,h]=resize(source.width,source.height,470,470),mini=raster(source,w,h,'image/png'),ctx=mini.getContext('2d');
 const data=ctx.getImageData(0,0,w,h).data;
 const samples=[];for(let x=0;x<w;x+=Math.max(1,Math.floor(w/36))){samples.push(x);samples.push((h-1)*w+x);}
 for(let y=1;y<h-1;y+=Math.max(1,Math.floor(h/36))){samples.push(y*w);samples.push(y*w+w-1);}
 const channels=[0,1,2].map(c=>{const a=samples.map(i=>data[i*4+c]).sort((x,y)=>x-y);return a[a.length>>1];});
 const diff=i=>Math.hypot(data[i*4]-channels[0],data[i*4+1]-channels[1],data[i*4+2]-channels[2]);
 if(samples.filter(i=>diff(i)<38||data[i*4+3]<18).length < samples.length*.73){disposeCanvas(mini);return null;}
 const marked=new Uint8Array(w*h),queue=new Uint32Array(w*h);let tail=0;
 function add(i){if(marked[i]===0&&(diff(i)<48||data[i*4+3]<18)){marked[i]=1;queue[tail++]=i;}}
 for(let x=0;x<w;x++){add(x);add((h-1)*w+x);}
 for(let y=0;y<h;y++){add(y*w);add(y*w+w-1);}
 for(let q=0;q<tail;q++){
  const i=queue[q],x=i%w,y=(i/w)|0;
  if(x>0)add(i-1);if(x<w-1)add(i+1);if(y>0)add(i-w);if(y<h-1)add(i+w);
 }
 if(tail<w*h*.04||tail>w*h*.97){disposeCanvas(mini);return null;}
 const im=ctx.createImageData(w,h);
 for(let i=0;i<w*h;i++){im.data[i*4+3]=marked[i]?0:255;}
 ctx.putImageData(im,0,0);
 const scaled=raster(mini,source.width,source.height,'image/png');disposeCanvas(mini);return scaled;
}
const loadPhoto = async file=>{
 if(!file||state.masking||state.photoBusy)return;
 if(!imageValid(file)||file.size>25_000_000){note('portrait','请选择一张 25 MB 以内的 JPG、PNG、WebP 或兼容的 HEIC。',true);return;}
 state.photoBusy=true;syncPhoto();note('portrait','正在读取照片…');
 try{
  const img=await loadImage(file);
  let source;
  try{const d=resize(img.w,img.h,2200,2200);source=raster(img.img,...d,'image/png');}finally{img.close();}
  if(state.photo){disposeCanvas(state.photo.source);disposeCanvas(state.photo.cutout);}
  state.photo={source,cutout:null,name:file.name,method:null};
  resetCrop();clearPhotoResult();
  if(state.background!=='original')await makeCutout();
  else note('portrait','已载入 '+file.name+'。可以先调整构图，再导出。');
 }catch(e){note('portrait',e.message,true);}
 finally{state.photoBusy=false;syncPhoto();drawPreview();}
};
function spec(strict=false){
 const name=$('preset').value;
 if(photoSizes[name])return photoSizes[name];
 if(name==='custom'){
  const w=Number($('customW').value),h=Number($('customH').value);
  if(!Number.isFinite(w)||!Number.isFinite(h)||w<10||w>150||h<10||h>220){
   if(strict)throw Error('自定义宽度为 10–150 mm，高度为 10–220 mm。');
   return null;
  }
  return {mm:[w,h],px:[Math.round(w*300/25.4),Math.round(h*300/25.4)],dpi:300,note:'自定义宽高，按 300 dpi 导出电子照。'};
 }
 return null;
}
function resetCrop(){state.crop={x:.5,y:.5,zoom:1};$('zoom').value='100';$('vertical').value='50';}
const correctBackground=()=>state.background==='original'||Boolean(state.photo?.cutout);
function syncPhoto(){
 const size=spec(), busy=state.photoBusy||state.masking;
 $('spec').textContent=size?.note||($('preset').value==='custom'?'填好毫米宽、高后即可排版。':'保留照片宽高比例；要生成 A4 排版，请选择证件照规格。');
 $('customDimensions').hidden=$('preset').value!=='custom';
 $('printField').hidden=$('preset').value==='original';
 $('exportA4').disabled=busy||!state.photo||!size||!correctBackground();
 $('cancelMask').hidden=!state.masking;
 pCanvas.setAttribute('aria-busy',String(busy));
 $('exportPhoto').disabled=busy||!state.photo||!correctBackground()||($('preset').value==='custom'&&!size);
 for(const id of ['portraitPick','preset','customW','customH','zoom','vertical','resetCrop','portraitLimit','copies'])$(id).disabled=busy;
 for(const b of palette){b.disabled=busy;b.setAttribute('aria-pressed',String(b.dataset.color===state.background));}
}
function clearPhotoResult(){
 if(state.result)URL.revokeObjectURL(state.result.url);
 state.result=null;$('portraitResult').hidden=true;$('portraitDownload').removeAttribute('href');$('portraitShare').hidden=true;
}
async function makeCutout(){
 const p=state.photo;
 if(!p||state.background==='original'||p.cutout)return;
 const job=new AbortController();maskJob=job;const {signal}=job;
 state.masking=true;syncPhoto();
 note('portrait',wasmUrl?'正在准备本地人像识别…':'首次换底正在下载模型组件，照片不会上传…');
 try{
  let mask;
  try{mask=await learnedMask(p.source,signal);p.method='model';}
  catch(_){
   if(signal.aborted)throw _;
   await tick();
   if(signal.aborted)throw new DOMException('取消换底色','AbortError');
   mask=plainMask(p.source);p.method='plain';
  }
  if(!mask){note('portrait','未能识别人像，无法导出所选底色。可重试、换张照片，或明确选择「原背景」再导出。',true);return;}
  const c=raster(p.source,p.source.width,p.source.height,'image/png'),ctx=c.getContext('2d');
  ctx.globalCompositeOperation='destination-in';ctx.imageSmoothingQuality='high';ctx.drawImage(mask,0,0,c.width,c.height);ctx.globalCompositeOperation='source-over';
  disposeCanvas(mask);p.cutout=c;
  note('portrait',p.method==='model'?'已换底色，请检查发丝和肩膀边缘。':'已用纯色背景模式处理，请仔细检查边缘。');
 }catch(e){
  note('portrait',signal.aborted?'已取消换底。请重试或明确选择原背景再导出。':'换底未完成，请重试或明确选择原背景再导出。',!signal.aborted);
 }finally{maskJob=null;state.masking=false;syncPhoto();drawPreview();}
}
function dimensions(){
 const s=spec(true);return s?s.px:[state.photo.source.width,state.photo.source.height];
}
function cropGeometry(w,h){
 const src=state.photo.source;
 const scale=Math.max(w/src.width,h/src.height)*state.crop.zoom,sw=src.width*scale,sh=src.height*scale;
 return {sw,sh,dx:-(sw-w)*state.crop.x,dy:-(sh-h)*state.crop.y};
}
function paint(c,w,h){
 if(c.width!==w)c.width=w;if(c.height!==h)c.height=h;
 const ctx=c.getContext('2d',{alpha:false}), {sw,sh,dx,dy}=cropGeometry(w,h);
 ctx.fillStyle=state.photo.cutout&&state.background!=='original'?state.background:'#fff';ctx.fillRect(0,0,w,h);
 ctx.imageSmoothingQuality='high';ctx.drawImage(state.background==='original'?state.photo.source:(state.photo.cutout||state.photo.source),dx,dy,sw,sh);
 return c;
}
function updateGuide(){
 const size=spec(), mask=$('guide');
 mask.hidden=!state.photo||!size||!$('showGuide').checked||$('portrait').hidden;
 if(mask.hidden)return;
 const box=pCanvas.getBoundingClientRect(), par=pCanvas.parentNode.getBoundingClientRect();
 const [wid,hig]=size.mm;
 const g=size===photoSizes.passport?[19/wid,30/hig,4/hig]:size===photoSizes.identity?[15/wid,.66,.10]:[.57,.65,.10];
 mask.style.width=(g[0]*box.width)+'px';mask.style.height=(g[1]*box.height)+'px';
 mask.style.left=(box.left-par.left+(1-g[0])*box.width/2)+'px';mask.style.top=(box.top-par.top+g[2]*box.height)+'px';
}
function drawPreview(){
 $('emptyPreview').hidden=!!state.photo;
 pCanvas.hidden=!state.photo;
 if(!state.photo)return;
 const s=spec(), [w,h]=s?s.px:[state.photo.source.width,state.photo.source.height];
 const [cw,ch]=resize(w,h,530,580);paint(pCanvas,cw,ch);
 updateGuide();
}
function photoOptionsChanged(){clearPhotoResult();syncPhoto();drawPreview();}
function jpegDensity(blob,dpi){
 if(!dpi)return Promise.resolve(blob);
 return blob.arrayBuffer().then(ab=>{
  const b=new Uint8Array(ab);
  // JFIF density is stored in big-endian; insert APP0 only when the encoder omitted it.
  if(b[2]===255&&b[3]===224&&b.length>18&&b[6]===74&&b[7]===70&&b[8]===73&&b[9]===70&&b[10]===0){
   b[13]=1;b[14]=dpi>>8;b[15]=dpi&255;b[16]=dpi>>8;b[17]=dpi&255;return new Blob([b],{type:'image/jpeg'});
  }
  const app0=Uint8Array.of(255,224,0,16,74,70,73,70,0,1,1,1,dpi>>8,dpi&255,dpi>>8,dpi&255,0,0);
  return new Blob([b.subarray(0,2),app0,b.subarray(2)],{type:'image/jpeg'});
 });
}
function result(blob,name,description){
 clearPhotoResult();const url=URL.createObjectURL(blob);
 state.result={url,blob,name};
 $('portraitDownload').href=url;$('portraitDownload').download=name;
 $('portraitDownload').textContent=blob.type==='application/pdf'?'下载 A4 PDF':'下载 JPG';
 $('resultInfo').textContent=description;$('portraitResult').hidden=false;
 try{$('portraitShare').hidden=!navigator.canShare?.({files:[new File([blob],name,{type:blob.type})]});}catch(_){}
}
async function exportPhoto(){
 if(state.masking||state.photoBusy||!state.photo||!correctBackground())return;
 state.photoBusy=true;syncPhoto();clearPhotoResult();note('portrait','正在生成电子照…');
 try{
  const size=spec(true), dims=dimensions(), limit=intInput('portraitLimit',5,20000,'大小上限');
  // Some browsers emit JPEG without JFIF. Reserve 18 bytes for the density segment.
  const adjusted=limit?limit*1000-18:null;
  const o=await fitEncoded((w,h)=>paint(makeCanvas(w,h),w,h),dims,'image/jpeg',adjusted,!size);
  const blob=await jpegDensity(o.blob,size?.dpi);
  if(limit&&blob.size>limit*1000)throw Error('无法达到指定大小。');
  result(blob,trimName(state.photo.name)+'-电子照.jpg',o.w+'×'+o.h+' px · '+bytes(blob.size)+(size?' · '+size.dpi+' dpi':''));
  note('portrait','电子照已生成。');
 }catch(e){note('portrait',e.message,true);}
 finally{state.photoBusy=false;syncPhoto();}
}
async function exportA4(){
 if(!state.photo||state.masking||state.photoBusy||!correctBackground())return;
 state.photoBusy=true;syncPhoto();clearPhotoResult();note('portrait','正在生成 A4 排版…');
 let surface;
 try{
  const size=spec(true);if(!size)throw Error('请先选择有毫米尺寸的证件照规格。');
  const [w,h]=size.mm,[pw,ph]=size.px,gap=5,margin=12;
  const cols=Math.floor((210-2*margin+gap)/(w+gap)),rows=Math.floor((297-2*margin+gap)/(h+gap)),capacity=cols*rows;
  if(capacity<1)throw Error('尺寸过大，放不进 A4 的打印范围。');
  const choice=$('copies').value, count=choice==='max'?capacity:Math.min(capacity,Number(choice));
  if(!window.PDFLib)await script('vendor/pdf-lib-1.17.1.min.js');
  const {PDFDocument,rgb,StandardFonts}=window.PDFLib,D=72/25.4;
  const pdf=await PDFDocument.create(), page=pdf.addPage([210*D,297*D]);
  surface=paint(makeCanvas(pw,ph),pw,ph);
  const jpg=await encode(surface,'image/jpeg',.96),image=await pdf.embedJpg(await jpg.arrayBuffer());
  const lineColor=rgb(.39,.36,.43);
  const line=(x1,y1,x2,y2)=>page.drawLine({start:{x:x1*D,y:y1*D},end:{x:x2*D,y:y2*D},thickness:.38,color:lineColor});
  const usedCols=Math.min(count,cols),usedRows=Math.ceil(count/cols);
  const spanW=usedCols*w+(usedCols-1)*gap,spanH=usedRows*h+(usedRows-1)*gap;
  const left=(210-spanW)/2, top=(297+spanH)/2;
  for(let i=0;i<count;i++){
   const x=left+(i%cols)*(w+gap),y=top-h-Math.floor(i/cols)*(h+gap);
   page.drawImage(image,{x:x*D,y:y*D,width:w*D,height:h*D});
   for(const [xx,sx] of [[x,-1],[x+w,1]])for(const [yy,sy] of [[y,-1],[y+h,1]]){
    line(xx+sx*.5,yy,xx+sx*2.1,yy);line(xx,yy+sy*.5,xx,yy+sy*2.1);
   }
  }
  const font=await pdf.embedFont(StandardFonts.Helvetica);
  page.drawText('A4 | '+w+' x '+h+' mm | '+count+' copies | Print at 100% / Actual size',{x:12*D,y:8*D,font,size:8,color:lineColor});
  const output=new Blob([await pdf.save()],{type:'application/pdf'});
  result(output,trimName(state.photo.name)+'-A4打印.pdf','A4 · '+count+' 张 · 每张 '+w+' × '+h+' mm · 已加裁切线');
  note('portrait',choice!=='max'&&Number(choice)>capacity?'此尺寸一页最多 '+capacity+' 张，已按上限排版。':'已排版。打印请选择实际大小 / 100%。');
 }catch(e){note('portrait',e.message,true);}
 finally{disposeCanvas(surface);state.photoBusy=false;syncPhoto();}
}
$('modeBatch').onclick=()=>pickMode('batch');$('modePortrait').onclick=()=>pickMode('portrait');
$('batchPick').onclick=()=>$('batchPicker').click();
$('batchPicker').onchange=e=>{addBatch(e.target.files);e.target.value='';};
$('clearBatch').onclick=()=>{state.batch=[];clearBatchResults();renderSelected();note('batch','');};
$('runBatch').onclick=runBatch;$('zipBatch').onclick=zipOutputs;
if(autoAssist){
 $('format').value=assistFormat;
 const kb=assistQuery.get('kb');
 if(kb&&/^\d{1,5}$/.test(kb)&&Number(kb)>=5&&Number(kb)<=20000)$('limit').value=kb;
 const op=({compress:'压缩',format:'转格式',resize:'改尺寸'})[assistMode];
 for(const [k,id] of [['w','widthMax'],['h','heightMax']]){const v=assistQuery.get(k);if(v&&/^\d{1,4}$/.test(v)&&Number(v)>0&&Number(v)<=8000)$(id).value=v;}
 $('batchTitle').textContent='客服代办：'+op;
 $('batchHint').textContent='选择图片后自动在本机处理。结果可先预览，再自行保存，原图不会被覆盖。';
 $('batchPick').textContent='选择图片并'+op;
}
for(const id of ['format','limit','widthMax','heightMax'])$(id).addEventListener('input',()=>{autoAssist=false;clearBatchResults();note('batch','');});
for(const chip of document.querySelectorAll('[data-kb]'))chip.onclick=()=>{autoAssist=false;$('limit').value=chip.dataset.kb;clearBatchResults();note('batch','');};
const drop=$('batchDrop');
document.addEventListener('dragover',e=>{if([...(e.dataTransfer?.types||[])].includes('Files'))e.preventDefault();});
document.addEventListener('drop',e=>{if(e.dataTransfer?.files.length)e.preventDefault();});
drop.addEventListener('dragover',e=>{if(!state.batchBusy&&[...(e.dataTransfer?.types||[])].includes('Files')){e.preventDefault();drop.classList.add('over');}});
drop.addEventListener('dragleave',e=>{if(!drop.contains(e.relatedTarget))drop.classList.remove('over');});
drop.addEventListener('drop',e=>{e.preventDefault();drop.classList.remove('over');if(e.dataTransfer?.files.length)addBatch(e.dataTransfer.files);});

$('portraitPick').onclick=()=>$('portraitPicker').click();
$('portraitPicker').onchange=e=>{const f=e.target.files[0];e.target.value='';loadPhoto(f);};
$('preset').onchange=()=>{resetCrop();photoOptionsChanged();};
for(const id of ['customW','customH'])$(id).oninput=photoOptionsChanged;
$('showGuide').onchange=updateGuide;$('resetCrop').onclick=()=>{resetCrop();photoOptionsChanged();};
$('zoom').oninput=()=>{state.crop.zoom=Number($('zoom').value)/100;photoOptionsChanged();};
$('vertical').oninput=()=>{state.crop.y=Number($('vertical').value)/100;photoOptionsChanged();};
$('portraitLimit').oninput=clearPhotoResult;$('copies').onchange=clearPhotoResult;
for(const button of palette)button.onclick=async()=>{
 if(state.masking||state.photoBusy)return;
 state.background=button.dataset.color;photoOptionsChanged();
 if(state.background==='original'){note('portrait','已保留原背景。');return;}
 try{await makeCutout();}catch(_){note('portrait','换底色失败，请重试或明确选择原背景再导出。',true);}
 syncPhoto();drawPreview();
};
pCanvas.addEventListener('pointerdown',e=>{
 if(!state.photo||state.masking||state.photoBusy||state.pointer||e.button!==0)return;
 state.pointer={id:e.pointerId,x:e.clientX,y:e.clientY};pCanvas.setPointerCapture(e.pointerId);
});
pCanvas.addEventListener('pointermove',e=>{
 const p=state.pointer;if(!p||p.id!==e.pointerId)return;
 const box=pCanvas.getBoundingClientRect(), g=cropGeometry(pCanvas.width,pCanvas.height);
 if(g.sw-pCanvas.width>1)state.crop.x=between(state.crop.x-(e.clientX-p.x)*pCanvas.width/box.width/(g.sw-pCanvas.width),0,1);
 if(g.sh-pCanvas.height>1)state.crop.y=between(state.crop.y-(e.clientY-p.y)*pCanvas.height/box.height/(g.sh-pCanvas.height),0,1);
 p.x=e.clientX;p.y=e.clientY;$('vertical').value=String(Math.round(state.crop.y*100));
 clearPhotoResult();drawPreview();
});
for(const name of ['pointerup','pointercancel','lostpointercapture'])pCanvas.addEventListener(name,e=>{if(state.pointer?.id===e.pointerId)state.pointer=null;});
window.addEventListener('resize',updateGuide);
$('exportPhoto').onclick=exportPhoto;$('exportA4').onclick=exportA4;$('cancelMask').onclick=()=>maskJob?.abort();
$('portraitShare').onclick=async()=>{
 if(!state.result)return;
 const {blob,name}=state.result;
 try{await navigator.share({files:[new File([blob],name,{type:blob.type})]});}
 catch(e){if(e.name!=='AbortError')note('portrait','分享未打开，可以直接下载。',true);}
};
renderSelected();syncPhoto();
if(assistMode==='portrait'){
 pickMode('portrait');$('portraitTitle').textContent='AI 小助手 · 证件照';
 if(requestedColor!=='original')note('portrait','已预选证件照底色。选择照片后在本机生成预览，不会自动导出。');
}
})();
