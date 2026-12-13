import {getSubtitleQuotes,assistantAudioAvailable} from './assistant-subtitle-paid.mjs';
import {asrCents,displayCoins} from './credit-prices.mjs';
import {walletStatus} from './wallet-balance.mjs?v=1';
import {quoteTranslation} from './subtitle-cloud-translate.js?v=2';
import {expectsNativeSubtitleASR,nativeSubtitleTranscribe} from './subtitle-native-asr.js?v=1';
import {renderWithSubtitles} from './subtitle-render.js?v=1';
const $=id=>document.getElementById(id);
const walletCard=$('subtitle-wallet');
const canReadWallet=walletCard&&!expectsNativeSubtitleASR&&['http:','https:'].includes(location.protocol);
let walletRefresh=0;
async function refreshWallet(){
 if(!canReadWallet)return;
 walletCard.hidden=false;
 const status=$('subtitle-wallet-status'), run=++walletRefresh;
 try{
  const r=await fetch('/api/cloud-session',{method:'PUT',credentials:'same-origin',cache:'no-store',signal:AbortSignal.timeout(10000),
   headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'bowen_account',args:{}})});
  if(run!==walletRefresh)return;
  if(r.status===401){
   const a=document.createElement('a');a.href='/account.html?return=video-subtitles';a.textContent='登录后查看余额';
   status.replaceChildren(a);return;
  }
  if(!r.ok)throw Error();
  const data=await r.json(), a=Array.isArray(data)?data[0]:data;
  if(run!==walletRefresh)return;
  status.textContent=walletStatus(a);
 }catch{if(run===walletRefresh)status.textContent='暂时无法读取余额';}
}

const video=$('video'), ASR_RATE=16000, MAX_DURATION=3600, CLOUD_CHUNK=100*ASR_RATE, PAGE=40;
if(expectsNativeSubtitleASR){
 $('local-model-label').textContent='免费模型';
 $('local-model-note').textContent='直接在手机上处理，无需额外下载，不上传视频或录音。';
}
const mobile=/Android|iPhone|iPad/i.test(navigator.userAgent)||(navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1);
const FILE_LIMIT=(mobile?260:1200)*1024*1024;
const LANGUAGE_LABELS={en:'英语',ja:'日语',ko:'韩语',es:'西班牙语',fr:'法语'};
const language=()=>$('target-language').value;
const state={language:'en',file:null,url:'',duration:0,cues:[],page:0,style:'outline',job:null,render:null,cloud:false,audioUnresolved:false,translationUnresolved:false,worker:null,fileSeq:0};
const mode=()=>document.querySelector('[name=model]:checked').value;
// The assist route is an opt-in preset, not permission to read files or use cloud tools.
const assistQuery=new URLSearchParams(location.search);
const assistantMode=window.parent!==window&&assistQuery.get('from')==='assistant'&&assistQuery.get('widget')==='1';
const localAssist=assistQuery.get('assist')==='local-subtitles';
if(assistantMode){
 document.documentElement.classList.add('assistant-media');
 const target=assistQuery.get('target');
 if(Object.hasOwn(LANGUAGE_LABELS,target)){$('target-language').value=target;state.language=target;}
 if(assistQuery.get('dual')==='1')$('bilingual').checked=true;
 if(assistQuery.get('mode')==='baidu')document.querySelector('[name=model][value=baidu]').checked=true;
 const next=assistQuery.get('output');
 if(next==='srt'||next==='video')$((next==='srt'?'export-srt':'export-video')).classList.add('assistant-preferred');
 if(assistQuery.get('mode')==='srt')requestAnimationFrame(()=>$('editor-title').scrollIntoView());
}
const assistHint='客服已选好本地模式。选择普通话视频后自动生成中文字幕，视频和录音不上传。';
let autoLocal=localAssist;
if(localAssist)document.querySelector('[name=model][value=local]').checked=true;
const quoteAudio=samples=>{
 let sum=0;for(let i=0;i<samples;i+=CLOUD_CHUNK)sum+=asrCents(2*Math.min(CLOUD_CHUNK,samples-i));
 return displayCoins(sum);
};
const stamp=(t,sep=',',d=3)=>{
 const p=10**d,n=Math.max(0,Math.round(Number(t)*p)||0);
 return [Math.floor(n/(3600*p)),Math.floor(n/(60*p))%60,Math.floor(n/p)%60].map(x=>String(x).padStart(2,'0')).join(':')+sep+String(n%p).padStart(d,'0');
};
const say=(t,ed=false)=>{$(ed?'editor-status':'status').textContent=t};
const enabled=()=>state.duration>0&&state.duration<=MAX_DURATION;
function refresh(){
 const busy=!!(state.job||state.render);
 $('file').disabled=busy;$('target-language').disabled=busy;$('cancel').hidden=!state.job;$('cancel-export').hidden=!state.render;
 $('recognize').disabled=busy||!enabled()||(mode()==='baidu'&&(!state.cloud||state.audioUnresolved));
 const valid=state.cues.some(x=>x.text.trim()&&x.end>x.start);
 for(const id of ['srt','en-srt','add','translate','export-srt','export-ass','export-video'])$(id).disabled=busy||(['translate','export-srt','export-ass','export-video'].includes(id)&&!valid)||(id==='export-video'&&!enabled());
 if(state.translationUnresolved)$('translate').disabled=true;
 $('cues').inert=busy; $('mode').disabled=busy;
 if(assistantMode){
  $('assistant-cue-editor').hidden=!state.cues.length;
  $('assistant-cue-editor').inert=busy;
 }
 $('quote').hidden=mode()!=='baidu';
 $('quote-price').textContent=assistantMode?'确认前按实际音频大小获取报价。':enabled()?('预计 '+quoteAudio(Math.round(state.duration*ASR_RATE))):'选择视频后显示潼币估算。';
 $('cloud-state').textContent=state.cloud?'': '云端试用暂不可用，请先用免费模型。';
}
function renderOverlay(){
 const size=Number($('size').value)/100;
 $('overlay').style.setProperty('--pos',$('position').value+'%');
 $('overlay').style.fontSize=Math.max(9,$('framing').clientWidth*size)+'px';$('overlay').dataset.style=state.style;
 const t=video.currentTime||0;
 const x=state.url?state.cues.find(c=>t>=c.start&&t<c.end):null;
 $('zh-display').textContent=x?.text||(!state.url?'字幕会显示在这里':'');
 $('en-display').textContent=$('bilingual').checked?(x?.en||(!state.url?'Bilingual subtitles appear here.':'')):'';
}
function bounded(x,max){return Math.max(0,Math.min(max,Number(x)||0))}
function cleaned(a){
 return a.map(x=>({start:bounded(x.start,MAX_DURATION),end:bounded(x.end,MAX_DURATION),text:String(x.text||'').trim().slice(0,4000),en:String(x.en||'').trim().slice(0,4000)})).filter(x=>x.end>x.start&&x.text).sort((a,b)=>a.start-b.start||a.end-b.end).slice(0,12000);
}
function rowField(name,input){
 const l=document.createElement('label');l.textContent=name;l.append(input);return l;
}
function sourceName(ext){
 return (state.file?.name||'视频').replace(/\.[^.]{1,8}$/,'').slice(0,100)+'-字幕.'+ext;
}
function download(b,name){
 const link=document.createElement('a'),u=URL.createObjectURL(b);
 link.href=u;link.download=name;document.body.append(link);link.click();link.remove();setTimeout(()=>URL.revokeObjectURL(u),60e3);
}
function rows(){
 const c=$('cues');c.replaceChildren();
 const last=Math.max(0,Math.ceil(state.cues.length/PAGE)-1);state.page=Math.min(last,Math.max(0,state.page));
 $('pager-info').textContent=state.cues.length? `第 ${state.page+1} / ${last+1} 页 · ${state.cues.length} 条`:'暂无字幕';
 $('prev').disabled=state.page===0;$('next').disabled=state.page>=last;
 for(const [offset,x] of state.cues.slice(state.page*PAGE,(state.page+1)*PAGE).entries()){
  const entry=document.createElement('div');entry.className='cue';
  const when=document.createElement('div');when.className='cue-time';
  const seek=document.createElement('button');seek.textContent='跳转 '+stamp(x.start,'.');seek.onclick=()=>{if(enabled())video.currentTime=Math.min(x.start,state.duration);};when.append(seek);
  for(const [key,label] of [['start','开始（秒）'],['end','结束（秒）']]){
   const n=document.createElement('input');n.type='number';n.min='0';n.max=String(MAX_DURATION);n.step='.01';n.value=Number(x[key].toFixed(3));n.onchange=()=>{
    x[key]=bounded(n.value,MAX_DURATION);n.value=x[key];seek.textContent='跳转 '+stamp(x.start,'.');
    if(x.end<=x.start){n.setCustomValidity('结束时间要晚于开始。');n.reportValidity();}else for(const i of when.querySelectorAll('input'))i.setCustomValidity('');
    refresh();renderOverlay();
   };when.append(rowField(label,n));
  }
  const lines=document.createElement('div');
  for(const [key,label] of [['text','中文'],['en',LANGUAGE_LABELS[state.language]+'译文（可留空）']]){
   const input=document.createElement('textarea');input.rows=2;input.maxLength=4000;input.value=x[key]||'';input.oninput=()=>{x[key]=input.value;refresh();renderOverlay()};lines.append(rowField(label,input));
  }
  const drop=document.createElement('button');drop.textContent='×';drop.setAttribute('aria-label','删除字幕');drop.dataset.remove='';drop.onclick=()=>{state.cues.splice(state.page*PAGE+offset,1);rows()};
  entry.append(when,lines,drop);c.append(entry);
 }
 refresh();renderOverlay();
}
let cueDraft=null;
function abandonCueDraft(){
 cueDraft=null;$('assistant-cue-apply').hidden=true;$('assistant-cue-cancel').hidden=true;
}
if(assistantMode){
 addEventListener('message',event=>{
  if(event.origin!==location.origin||event.source!==parent||event.data?.type!=='tongchat-subtitle-cue-preview')return;
  const e=event.data.edit;
  if(!e||!Number.isFinite(e.seconds)||e.seconds<0||e.seconds>=MAX_DURATION||
    typeof e.before!=='string'||e.before.length<1||e.before.length>50||typeof e.after!=='string'||e.after.length<1||e.after.length>60||
    state.job||state.render)return;
  abandonCueDraft();
  const result=$('assistant-cue-result');
  if(!state.cues.length){say('请先导入或生成字幕，再发来时间和原词。',true);return;}
  const matches=state.cues.flatMap((cue,index)=>cue.start<=e.seconds&&e.seconds<cue.end?[{cue,index}]:[]);
  if(matches.length!==1){result.textContent='这个时间没有唯一对应的字幕。请核对时间，或用字幕编号。';$('assistant-cue-editor').scrollIntoView({block:'nearest'});return;}
  const {cue,index}=matches[0],before=cue.text||'';
  const parts=before.split(e.before);
  if(parts.length!==2){result.textContent='这条字幕里的原词不存在或出现不止一次，未做更改。';$('assistant-cue-editor').scrollIntoView({block:'nearest'});return;}
  cueDraft={cue,index,key:'text',before,after:parts.join(e.after),language:state.language};
  result.textContent='第 '+(index+1)+' 条 · '+stamp(cue.start,'.')+'\n原文：'+before+'\n改为：'+cueDraft.after;
  $('assistant-cue-apply').hidden=false;$('assistant-cue-cancel').hidden=false;
  $('assistant-cue-editor').scrollIntoView({block:'nearest'});
 });
 $('assistant-cue-command').oninput=()=>{abandonCueDraft();$('assistant-cue-result').textContent='';};
 $('assistant-cue-review').onclick=()=>{
  abandonCueDraft();
  const result=$('assistant-cue-result'),m=/^第\s*([1-9]\d{0,4})\s*条\s*(?:字幕\s*)?(?:(译文)\s*)?(?:改成|改为|修改为)[：:\s]*(.+)$/u.exec($('assistant-cue-command').value.trim());
  const index=m?Number(m[1])-1:-1,cue=state.cues[index];
  if(!cue||!m[3].trim()||state.job||state.render){result.textContent='请输入有效编号和新文字，例如「第3条改成 明早九点开会」。';return;}
  const key=m[2]?'en':'text';
  cueDraft={cue,index,key,before:cue[key]||'',after:m[3].trim(),language:state.language};
  result.textContent='第 '+(index+1)+' 条 · '+stamp(cue.start,'.')+'\n原文：'+(cueDraft.before||'（空）')+'\n改为：'+cueDraft.after;
  $('assistant-cue-apply').hidden=false;$('assistant-cue-cancel').hidden=false;
 };
 $('assistant-cue-apply').onclick=()=>{
  const d=cueDraft;
  if(!d)return;
  abandonCueDraft();
  if(state.job||state.render||state.cues[d.index]!==d.cue||(d.cue[d.key]||'')!==d.before||state.language!==d.language){
   $('assistant-cue-result').textContent='字幕已变化，请重新预览这处修改。';return;
  }
  d.cue[d.key]=d.after;
  state.page=Math.floor(d.index/PAGE);rows();
  $('assistant-cue-result').textContent='已更新第 '+(d.index+1)+' 条，时间轴和其他字幕没有改变。';
 };
 $('assistant-cue-cancel').onclick=()=>{abandonCueDraft();$('assistant-cue-result').textContent='已取消，字幕未改变。';};
}
function parseSrt(data){
 const ts=s=>{const p=s.replace(',','.').split(':').map(Number);return p[0]*3600+p[1]*60+p[2]};
 return cleaned(data.replace(/^\uFEFF/,'').replace(/\r/g,'').trim().split(/\n(?:[ \t]*\n)+/).map(block=>{
  const lines=block.split('\n'),t=lines.findIndex(x=>x.includes('-->'));
  const m=lines[t]?.match(/^(\d+:[0-5]\d:[0-5]\d[,\.]\d{1,3})\s+-->\s+(\d+:[0-5]\d:[0-5]\d[,\.]\d{1,3})/);
  if(!m)return {};
  return {start:ts(m[1]),end:ts(m[2]),text:lines.slice(t+1).join('\n').replace(/<\/?(?:i|b|u|font)(?:\s[^>]*)?>/gi,'')};
 }));
}
const textLines=x=>$('bilingual').checked&&x.en.trim()?[x.text,x.en.trim()]:[x.text];
const exportRows=()=>cleaned(state.cues);
function exportText(format){
 const a=exportRows();if(!a.length)return;
 if(format==='srt'){
  const output=a.map((x,i)=>[i+1,stamp(x.start)+' --> '+stamp(x.end),...textLines(x).map(t=>t.replace(/\n{2,}/g,'\n'))].join('\r\n')).join('\r\n\r\n');
  download(new Blob(['\uFEFF',output,'\r\n'],{type:'text/plain;charset=utf-8'}),sourceName('srt'));return;
 }
 const safe=s=>s.replaceAll('\\','＼').replace(/[{}]/g,m=>m==='{'?'｛':'｝').replace(/\r?\n/g,'\\N');
 const w=video.videoWidth||1920,h=video.videoHeight||1080,fs=Math.round(w*(+$('size').value/100)),mv=Math.round(h*(+$('position').value/100));
 const fill=state.style==='yellow'?'&H0067E0FF':'&H00FFFFFF';
 const common=(color,n)=>`Arial,${n},${color},&H00FFFFFF,&H00000000,&H55000000,-1,0,0,0,100,100,0,0,${state.style==='box'?3:1},${Math.max(1,Math.round(n/14))},0,2,${Math.round(w*.05)},${Math.round(w*.05)},${mv},1`;
 const style1=common(fill,fs),style2=common('&H00FFFFFF',Math.round(fs*.77));
 const head=`[Script Info]\nScriptType: v4.00+\nPlayResX: ${w}\nPlayResY: ${h}\n[V4+ Styles]\nFormat: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding\nStyle: Main,${style1}\nStyle: English,${style2}\n[Events]\nFormat: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n`;
 const out=a.map(x=>{const t=safe(x.text)+($('bilingual').checked&&x.en.trim()?'\\N{\\rEnglish}'+safe(x.en.trim()):'');return ['Dialogue: 0',stamp(x.start,'.',2).replace(/^0/,''),stamp(x.end,'.',2).replace(/^0/,''),'Main,,0,0,0,',t].join(',')}).join('\n');
 download(new Blob(['\uFEFF',head,out,'\n'],{type:'text/plain;charset=utf-8'}),sourceName('ass'));
}
async function cloudReady(){
 if(assistantMode){state.cloud=await assistantAudioAvailable();refresh();return;}
 try{
  const r=await fetch('/api/subtitle-baidu',{cache:'no-store',signal:AbortSignal.timeout(6000)});
  state.cloud=r.ok&&(await r.json()).available===true;
 }catch{}refresh();
}
function workerTranscribe(pcm,signal,notify){
 return new Promise((resolve,reject)=>{
  const w=state.worker??=new Worker('./subtitle-asr-worker.js?v=4');
  const done=()=>{w.removeEventListener('message',on);w.removeEventListener('error',err);signal.removeEventListener('abort',cancel)};
  const fail=e=>{done();w.terminate();state.worker=null;reject(e)};
  const cancel=()=>fail(new DOMException('已取消','AbortError'));
  const err=()=>fail(new Error('本地模型未能运行，请换浏览器或导入字幕。'));
  const on=({data})=>{
   if(data.type==='progress')notify(data);
   if(data.type==='result'){done();resolve(data.cues)}
   if(data.type==='error')fail(new Error(data.message));
  };
  if(signal.aborted){cancel();return}
  signal.addEventListener('abort',cancel,{once:true});w.addEventListener('message',on);w.addEventListener('error',err);
  w.postMessage({type:'transcribe',pcm},[pcm.buffer]);
 });
}
function toPcm(pcm){
 const bytes=new ArrayBuffer(pcm.length*2),view=new DataView(bytes);
 for(let i=0;i<pcm.length;i++)view.setInt16(i*2,Math.max(-32768,Math.min(32767,Math.round(pcm[i]*32768))),true);
 return bytes;
}
async function sendBaidu(pcm, signal,quotes){
 const n=Math.ceil(pcm.length/CLOUD_CHUNK), cues=[];
 for(let i=0;i<n;i++){
  const start=i*CLOUD_CHUNK, end=Math.min(start+CLOUD_CHUNK,pcm.length);signal.throwIfAborted();
  say(`云端识别音频：第 ${i+1} / ${n} 段。视频画面不上传。`);
  const payload=toPcm(pcm.subarray(start,end));
  let data;
  if(quotes)data=await quotes.run(i,payload);
  else{
   const r=await fetch('/api/subtitle-baidu',{method:'POST',headers:{'Content-Type':'application/octet-stream','X-Bowen-Request':crypto.randomUUID()},body:payload,signal});
   data=await r.json().catch(()=>({}));if(!r.ok)throw Error(data.error||'云端识别暂不可用。');
  }
  if(!Array.isArray(data?.cues))throw Error('云端识别暂不可用，请用免费模型。');
  const shift=start/ASR_RATE;for(const c of data.cues)cues.push({start:shift+c.start,end:Math.min(end/ASR_RATE,shift+c.end),text:c.text});
  $('progress').value=(i+1)/n;
 }
 return cues;
}
function confirmCloud(sampleCount,quotes){
 return new Promise(resolve=>{
  const dlg=$('cloud-confirm');$('dialog-quote').textContent=(quotes?'本次最多扣除 '+quotes.maximum:'预计消耗 '+quoteAudio(sampleCount))+'。仅扣除成功识别的部分。';
  dlg.returnValue='cancel';dlg.addEventListener('close',()=>resolve(dlg.returnValue==='ok'),{once:true});dlg.showModal();
 });
}
async function transcribe(localOnly=false){
 if(!enabled()||state.job||state.render)return;
 const m=localOnly?'local':mode(); if(m==='baidu'&&(!state.cloud||state.audioUnresolved))return;
 if(state.cues.length&&!window.confirm('新识别的字幕会替换当前字幕，继续吗？'))return;
 const controller=new AbortController();state.job=controller;refresh();$('progress').hidden=false;$('progress').removeAttribute('value');
 try{
  say('正在提取音轨，不修改原视频…');
  const {decodeForSubtitles}=await import('./subtitle-audio.js?v=3');
  const pcm=await decodeForSubtitles(state.file,state.duration,controller.signal,(fraction)=>{
    $('progress').value=fraction;say('正在读取音轨 · '+Math.round(fraction*100)+'%');
  });
  controller.signal.throwIfAborted();$('progress').removeAttribute('value');
  let quotes;
  if(m==='baidu'&&assistantMode){
   say('正在获取云端报价，尚未上传音频…');
   const dims=Array.from({length:Math.ceil(pcm.length/CLOUD_CHUNK)},(_,i)=>({counts:[2*Math.min(CLOUD_CHUNK,pcm.length-i*CLOUD_CHUNK)]}));
   quotes=await getSubtitleQuotes('audio',dims,controller.signal);
  }
  if(m==='baidu'&&!await confirmCloud(pcm.length,quotes)){say('已取消，未上传音频。');return;}
  const cues=await (m==='baidu'?sendBaidu(pcm,controller.signal,quotes):(expectsNativeSubtitleASR?nativeSubtitleTranscribe:workerTranscribe)(pcm,controller.signal,({phase,progress})=>{
   if(phase==='recognize'){$('progress').value=progress;say((expectsNativeSubtitleASR?'手机正在识别 · ':'本机识别普通话 · ')+Math.round(progress*100)+'%')}
   else {$('progress').removeAttribute('value');say(expectsNativeSubtitleASR?'正在准备手机识别，无需下载…':phase==='download'?'正在准备本地模型，首次可能需要下载…':'正在启动本地识别…')}
  }));
  const items=cleaned(cues);if(!items.length)throw new Error('没有识别到普通话，可以检查视频音轨或导入 SRT。');
  state.cues=items;state.page=0;rows();say(`生成了 ${items.length} 条中文字幕，请预览校对。`);
 }catch(e){if(e.unresolved)state.audioUnresolved=true;say(e.unresolved?e.message:controller.signal.aborted?'已取消，已有字幕未改变。': e.message||'识别失败。')}
 finally{if(state.job===controller)state.job=null;$('progress').hidden=true;refresh();if(m==='baidu')void refreshWallet()}
}
function askTranslation(pending,target,quotes){
 return new Promise(resolve=>{
  const dlg=$('translation-confirm');
  $('translation-quote').textContent='将 '+pending.length+' 条字幕翻译为'+LANGUAGE_LABELS[target]+'。'+(quotes?'本次最多扣除 '+quotes.maximum:'预计消耗 '+displayCoins(quoteTranslation(pending.map(x=>x.text))))+'。仅扣除翻译成功的部分。';
  dlg.returnValue='cancel';
  dlg.addEventListener('close',()=>resolve(dlg.returnValue==='ok'),{once:true});
  dlg.showModal();
 });
}
async function translate(){
 if(state.job||state.render)return;
 const target=language(), pending=state.cues.filter(c=>c.text.trim()&&!c.en.trim());
 if(!pending.length){if(state.cues.length)say('已有译文，可以直接预览和导出。',true);return}
 if(assistantMode){await translateAssistant(target);return;}
 if(!await askTranslation(pending,target)||state.job||state.render||target!==language())return;
 const controller=new AbortController();state.job=controller;refresh();say('正在翻译为'+LANGUAGE_LABELS[target]+'…',true);
 try{
  const {translateInBatches}=await import('./subtitle-cloud-translate.js?v=2');
  const count=await translateInBatches(state.cues,target,{signal:controller.signal,onBatch:(items,n,total)=>{
   for(const v of items)state.cues[v.i].en=v.en;
   $('bilingual').checked=true;rows();say('已翻译 '+n+' / '+total+' 条…',true);
  }});
  if(!controller.signal.aborted)say('已补齐 '+count+' 条'+LANGUAGE_LABELS[target]+'译文。',true);
 }catch(e){say(controller.signal.aborted?'已取消，翻好的译文仍在。':(e.message||'云端翻译未完成。')+' 也可手填或导入译文 SRT。',true)}
 finally{state.job=null;refresh();void refreshWallet()}
}
async function translateAssistant(target){
 const {translationBatches}=await import('./subtitle-cloud-translate.js?v=2');
 if(state.job||state.render||state.translationUnresolved||target!==language())return;
 const eligible=state.cues.flatMap((cue,i)=>cue.text.trim()&&!cue.en.trim()?[{i,text:cue.text.trim()}]:[]);
 if(eligible.some(x=>x.text.length>600)||eligible.length>1500||eligible.reduce((n,x)=>n+x.text.length,0)>60000){
  say('这次字幕量超限。每条不超过 600 字，每次不超过 1,500 条或 60,000 字。',true);return;
 }
 if(!eligible.length)return;
 const batches=translationBatches(eligible),controller=new AbortController();state.job=controller;refresh();
 try{
  say('正在获取文字翻译报价，尚未上传字幕…',true);
  const quotes=await getSubtitleQuotes('translation',batches.map(batch=>({target,counts:[batch.map(c=>c.text.length)]})),controller.signal);
  if(!await askTranslation(eligible,target,quotes)){say('已取消，未上传字幕。',true);return;}
  let done=0;
  for(const [i,batch] of batches.entries()){
   const reply=await quotes.run(i,{target,texts:batch.map(x=>x.text)});
   if(!Array.isArray(reply?.translations)||reply.translations.length!==batch.length||reply.translations.some(x=>typeof x!=='string'||!x.trim()))throw Error('云端译文格式不正确。');
   batch.forEach((item,j)=>{state.cues[item.i].en=reply.translations[j].trim();});
   $('bilingual').checked=true;done+=batch.length;rows();say('已翻译 '+done+' / '+eligible.length+' 条…',true);
  }
  say('已补齐 '+done+' 条译文，请校对后导出。',true);
 }catch(e){if(e.unresolved)state.translationUnresolved=true;say(e.unresolved?e.message:controller.signal.aborted?'已取消，现有译文保留。':(e.message||'云端翻译未完成。'),true);}
 finally{state.job=null;refresh();void refreshWallet();}
}
$('target-language').onchange=()=>{
 const next=language();
 for(const x of state.cues){x.translations??={};x.translations[state.language]=x.en||'';x.en=x.translations[next]||''}
 state.language=next;rows();
};
$('file').onchange=event=>{
 if(localAssist&&!event.isTrusted)return;
 const file=$('file').files[0];if(!file||state.job||state.render)return;
 const explicitlyChosen=event.isTrusted;
 if(file.size>FILE_LIMIT){say('视频文件太大，请压缩后再选。手机限制约 260 MB，电脑约 1.2 GB。');return}
 if(state.cues.length&&!window.confirm('更换视频会清空当前字幕，继续吗？'))return;
 const seq=++state.fileSeq;if(state.url)URL.revokeObjectURL(state.url);
 state.file=file;state.duration=0;state.url=URL.createObjectURL(file);state.cues=[];state.page=0;rows();
 say('正在读取视频…');$('fileinfo').textContent=file.name;
 video.onloadedmetadata=()=>{
  if(seq!==state.fileSeq)return;
  state.duration=Number.isFinite(video.duration)?video.duration:0;
  if(!video.videoWidth||!video.videoHeight){state.duration=0;say('未检测到可预览的视频画面。');refresh();return}
  $('framing').style.aspectRatio=video.videoWidth+' / '+video.videoHeight;
  $('framing').style.maxWidth=Math.min(680,500*video.videoWidth/video.videoHeight)+'px';
  video.hidden=false;$('placeholder').hidden=true;$('fileinfo').textContent=file.name+' · '+stamp(state.duration,'.',3).split('.')[0];
  say(enabled()?'已选视频。请确认里面说的是中文普通话。':'视频时长无法读取，或超过 60 分钟。');refresh();renderOverlay();
  if(autoLocal&&explicitlyChosen&&enabled()&&mode()==='local'&&!state.cues.length){
   // One automatic attempt per visit; after cancellation or failure, the button remains available.
   autoLocal=false;void transcribe(true);
  }
 };
 video.onerror=()=>{state.duration=0;video.hidden=true;$('placeholder').hidden=false;say('浏览器无法播放该视频。可先转换为常见的 H.264 MP4。');refresh()};
 video.src=state.url;video.load();refresh();
};
$('mode').onchange=()=>{if(mode()!=='local')autoLocal=false;refresh()};
$('recognize').onclick=()=>{autoLocal=false;void transcribe()};$('cancel').onclick=()=>state.job?.abort();
$('bilingual').onchange=()=>{renderOverlay();if($('bilingual').checked&&state.cues.some(x=>x.text.trim()&&!x.en.trim()))translate()};for(const id of ['size','position'])$(id).oninput=renderOverlay;
$('styles').onclick=e=>{const style=e.target.dataset.style;if(!style)return;state.style=style;for(const b of $('styles').querySelectorAll('button'))b.setAttribute('aria-pressed',String(b.dataset.style===style));renderOverlay()};
for(const ev of ['timeupdate','seeking','seeked','play','pause'])video.addEventListener(ev,renderOverlay);
new ResizeObserver(renderOverlay).observe($('framing'));
$('prev').onclick=()=>{state.page--;rows()};
$('next').onclick=()=>{state.page++;rows()};
$('add').onclick=()=>{
 const start=video.currentTime||0;state.cues.push({start,end:Math.min(MAX_DURATION,start+2),text:'',en:''});
 state.page=Math.ceil(state.cues.length/PAGE)-1;rows();
};
$('srt').onchange=async()=>{const f=$('srt').files[0];$('srt').value='';if(!f)return;if(f.size>4e6){say('字幕文件过大。',true);return}
 const a=parseSrt(await f.text());if(!a.length){say('没有读到有效的 SRT 字幕，请使用 UTF-8 文件。',true);return}
 if(state.cues.length&&!window.confirm('这会替换现有字幕，继续吗？'))return;
 state.cues=a;state.page=0;rows();say('已导入 '+a.length+' 条字幕。',true);
};
$('en-srt').onchange=async()=>{const f=$('en-srt').files[0];$('en-srt').value='';if(!f||!state.cues.length)return say('请先生成或导入中文字幕。',true);if(f.size>4e6)return say('字幕文件过大。',true);
 const a=parseSrt(await f.text());let n=0,j=0;
 for(const c of state.cues.slice().sort((x,y)=>x.start-y.start)){
  while(j<a.length&&a[j].start<c.start-.15)j++;
  if(a[j]&&Math.abs(a[j].start-c.start)<=.15&&Math.abs(a[j].end-c.end)<=.25){c.en=a[j++].text;n++}
 }
 if(n)$('bilingual').checked=true;rows();say('按时间轴匹配了 '+n+' 条'+LANGUAGE_LABELS[state.language]+'字幕。',true);
};
$('translate').onclick=translate;$('export-srt').onclick=()=>exportText('srt');$('export-ass').onclick=()=>exportText('ass');
$('export-video').onclick=async()=>{
 if(state.job||state.render||!enabled())return;
 const ctrl=new AbortController();state.render=ctrl;video.pause();refresh();say('正在准备视频导出，请保持页面打开。',true);
 try{
  const result=await renderWithSubtitles({video,rows:exportRows(),style:state.style,ratio:+$('size').value/100,base:+$('position').value/100,bilingual:$('bilingual').checked,
   signal:ctrl.signal,progress:n=>say('正在导出 · '+Math.round(n*100)+'%，请保持页面打开。',true)});
  if(result.blob)download(result.blob,sourceName(result.ext));say(result.saved?'带字幕视频已写入选定文件。':'带字幕视频已生成。',true);
 }catch(e){say(e.message||'无法导出视频，请先导出字幕文件。',true)}
 finally{state.render=null;refresh()}
};
$('cancel-export').onclick=()=>state.render?.abort();
rows();renderOverlay();
if(canReadWallet){void refreshWallet();window.addEventListener('focus',refreshWallet);}
if(localAssist)say(assistHint);
if(mode()==='baidu')cloudReady();
$('mode').addEventListener('change',()=>{if(mode()==='baidu')cloudReady()});
