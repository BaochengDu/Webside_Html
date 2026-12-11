'use strict';
const $=x=>document.getElementById(x);
const gate='/api/bowen-voice-test', headers={'X-Bowen-Voice-Test':'1'};
const chat=$('messages'), mode=$('mode');
let sample=null, allowed=false, sessionTurn=0, pending=false, epoch=0, voices=0, last=0;
const urls=new Set(),history=[];
function releaseAudio(){
 for(const audio of chat.querySelectorAll('audio')){audio.pause();audio.removeAttribute('src');audio.remove();}
 for(const url of urls)URL.revokeObjectURL(url);
 urls.clear();
}
function lock(){allowed=false;sample=null;epoch++;releaseAudio();chat.replaceChildren();history.length=0;$('sample').value='';$('test').hidden=true;}
async function access(recheck=false){
 try{
  const r=await fetch(gate,{headers,cache:'no-store',credentials:'same-origin'});
  if(!r.ok){
   lock();$('login').hidden=r.status!==401;
   $('access').textContent=r.status===401?'请先登录你的潼Chat账号。':r.status===403?'这项试听仅对 @bowen 开放。':'暂时无法连接内测服务。';
   return;
  }
  allowed=true;$('login').hidden=true;$('test').hidden=false;
  $('access').textContent='仅 @bowen 可用 · AI 合成语音';
 }catch{if(!recheck)$('access').textContent='无法连接，请刷新重试。';else lock();}
}
function msg(text,mine=false){
 const b=document.createElement('div');b.className='msg '+(mine?'mine':'ai');
 const t=document.createElement('div');t.textContent=text;b.append(t);chat.append(b);chat.scrollTop=chat.scrollHeight;return [b,t];
}
$('sample').addEventListener('change',async e=>{
 const f=e.target.files?.[0];sample=null;epoch++;releaseAudio();if(!f)return;
 if(f.size!==698480){$('sample-state').textContent='请选我发给你的「Bowen 私人内测音色.wav」。';return;}
 try{
  const en=epoch,x=new Uint8Array(await f.arrayBuffer());if(en!==epoch||!allowed)return;
  const sig=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',x)),b=>b.toString(16).padStart(2,'0')).join('');
  if(en!==epoch||!allowed)return;
  if(sig!=='1df8aaa069e61772f3d6dad13e3b067dad0c4ee32c9b0fff27a68e9945148e46')throw Error();
  let raw='';for(let i=0;i<x.length;i+=16384)raw+=String.fromCharCode(...x.subarray(i,i+16384));
  sample=btoa(raw);$('sample-state').textContent='音色就绪。生成的语音仅在当前页面播放。';
 }catch{$('sample-state').textContent='这不是本次试用文件，请选择收到的 WAV。';}
});
function speechText(text){
 const z=text.replace(/https?:\/\/\S+/g,'').replace(/[*_`#>]/g,'').replace(/\s+/g,' ').trim();
 const chars=Array.from(z), cap=52;if(chars.length<=cap)return z;
 const lead=chars.slice(0,cap).join('');
 const a=[...lead.matchAll(/[。！？!?；;]/g)].at(-1);
 return a&&a.index>18?lead.slice(0,a.index+1):chars.slice(0,cap-1).join('')+'。';
}
async function voice(text,b,t,selected){
 if(!allowed||!sample)return;
 if(pending||voices>=10||Date.now()-last<10000){
  if(selected!=='voice')return;
  const hint=document.createElement('small');hint.className='status';
  hint.textContent=voices>=10?'本页已达到 10 条试听上限，先保留文字。':'上一条语音还在处理，这条先保留文字。';
  b.append(hint);return;
 }
 const spoken=speechText(text);if(!spoken)return;
 const token=epoch;
 const s=document.createElement('small');s.className='status';s.textContent='语音生成中，文字可以先看…';b.append(s);
 pending=true;last=Date.now();voices++;
 try{
  const r=await fetch(gate,{method:'POST',credentials:'same-origin',cache:'no-store',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify({text:spoken,reference:sample}),signal:AbortSignal.timeout(65000)});
  if(token!==epoch||!allowed){s.remove();return;}
  if(r.status===401||r.status===403){lock();void access();return;}
  if(r.status===504)throw Error('timeout');
  if(!r.ok||!r.headers.get('content-type')?.startsWith('audio/wav'))throw Error('unavailable');
  const blob=await r.blob();if(token!==epoch||!allowed){s.remove();return;}
  const url=URL.createObjectURL(blob);urls.add(url);
  const l=document.createElement('div');l.className='audio-line';
  const a=document.createElement('audio');a.controls=true;a.preload='none';a.src=url;a.setAttribute('aria-label','AI 合成语音');
  const tag=document.createElement('small');tag.textContent=spoken===text?'AI 合成':'AI 合成 · 朗读前段';
  l.append(a,tag);b.replaceChild(l,s);
  if(selected==='voice'){
   const show=document.createElement('button');show.type='button';show.textContent='看文字';t.hidden=true;
   show.addEventListener('click',()=>{t.hidden=!t.hidden;show.textContent=t.hidden?'看文字':'收起文字';});l.append(show);
  }
  chat.scrollTop=chat.scrollHeight;
 }catch(e){if(token===epoch)s.textContent=e?.message==='timeout'||e?.name==='TimeoutError'?'这条语音超时，文字还在。':'这条语音没生成，文字还在。';else s.remove();}
 finally{pending=false;}
}
$('compose').addEventListener('submit',async e=>{
 e.preventDefault();if(!allowed||$('send').disabled)return;
 const p=$('prompt'),question=p.value.trim();if(!question)return;
 p.value='';msg(question,true);
 const command=question.replace(/[。！!?？\s]/g,'');
 if(/^(请|以后|接下来|你)?(用语音回我|发语音给我|语音回复|用语音回复我)$/.test(command)){mode.value='voice';msg('好，接下来用语音回你。');return;}
 if(/^(请|还是|以后)?(换回文字|用文字回我|文字回复|只发文字)$/.test(command)){mode.value='text';msg('好，换回文字。');return;}
 const selected=mode.value, key=epoch;
 const [b,t]=msg('分身正在想…');$('send').disabled=true;
 try{
  const r=await fetch('/api/deepseek-avatar',{method:'POST',headers:{'Content-Type':'application/json'},credentials:'same-origin',body:JSON.stringify({messages:[...history.slice(-8),{role:'user',content:question}]}),signal:AbortSignal.timeout(28000)});
  const j=await r.json();if(!r.ok||typeof j.reply!=='string'||!j.reply.trim())throw Error();
  if(!allowed||key!==epoch){b.remove();return;}
  t.textContent=j.reply;
  history.push({role:'user',content:question},{role:'assistant',content:j.reply});
  if(history.length>12)history.splice(0,history.length-12);
  sessionTurn++;
  if(selected==='voice'&&!sample){const hint=document.createElement('small');hint.className='status';hint.textContent='先选择音色文件，当前回复保留文字。';b.append(hint);}
  else if(selected==='voice'||(selected==='auto'&&sessionTurn>1&&Math.random()<0.25&&
    Array.from(j.reply).length<=52&&!/[0-9０-９]|https?:|^\s*[-*]/m.test(j.reply)))void voice(j.reply,b,t,selected);
 }catch{t.textContent='这条回复没发出来，可以再试一次。';}
 finally{$('send').disabled=false;p.focus();}
});
window.addEventListener('pageshow',()=>void access());
window.addEventListener('pagehide',()=>{lock();});
window.addEventListener('focus',()=>{if(allowed)void access(true);});
