'use strict';
const $=x=>document.getElementById(x);
const gate='/api/bowen-voice-test', headers={'X-Bowen-Voice-Test':'1'};
const chat=$('messages'), eggs=$('easter-eggs');
const urls=new Set(),history=[];
let sample=null, allowed=false, epoch=0, sessionTurn=0, attempts=0, lastRequest=-Infinity;
let activeVoice=null, previousStarter=-1, accessSequence=0;
const delay=ms=>new Promise(resolve=>setTimeout(resolve,ms));
const random=(lo,hi)=>Math.floor(lo+Math.random()*(hi-lo+1));
const starters=[
 [/天[气氣]|下雨|太[阳陽]|晴天|气温|阳光/,'哎差点忘了问，你那边今天的天气怎么样？'],
 [/累|疲[惫憊]|休息|困|睡眠|睡觉/,'哎，突然想起来，我还没问你最近累不累呢。'],
 [/吃|喝|料理|做饭|菜|餐|外卖/,'哎对了，你今天有没有吃到什么好吃的？'],
 [/歌|听|旋律|音乐|乐队|音[樂乐]/,'哎，插句题外话，你最近在单曲循环哪首歌？'],
 [/周末|假[期日]|休假|放假|出门|逛/,'我刚想到个问题，你周末更想出门，还是在家赖着？'],
 [/电影|追剧|电视剧|动漫|[番影]片|动画/,'哎对了，你最近有没有看过什么好看的？'],
 [/游[戏戲]|开黑|组队|双排/,'换个话题啊，你最近有没有玩到什么特别上头的游戏？'],
 [/开[心懷]|高兴|快乐|好事|顺利/,'嗯，问个别的，你今天有没有碰到什么开心的小事？']
];
const sensitive=/自杀|自残|轻生|想死|杀人|急救|救命|报警|住院|去世|丧事|危险|验证码|密码|身份证|银行卡|保密|退款|投诉|[紧緊]急|\b(?:emergency|suicide|self-harm|password|bank account)\b/i;
function releaseAudio(){
 for(const audio of chat.querySelectorAll('audio')){audio.pause();audio.removeAttribute('src');audio.remove();}
 for(const url of urls)URL.revokeObjectURL(url);
 urls.clear();
}
function cancelVoice(eggsOnly=false){
 if(activeVoice&&(!eggsOnly||!activeVoice.direct)){
  activeVoice.controller.abort();
  activeVoice=null;
 }
}
function lock(){
 allowed=false;sample=null;epoch++;accessSequence++;
 cancelVoice();releaseAudio();chat.replaceChildren();history.length=0;
 sessionTurn=0;attempts=0;previousStarter=-1;
 $('sample').value='';$('test').hidden=true;
}
async function access(recheck=false){
 const request=++accessSequence;
 try{
  const r=await fetch(gate,{headers,cache:'no-store',credentials:'same-origin'});
  if(request!==accessSequence)return;
  if(!r.ok){
   lock();$('login').hidden=r.status!==401;
   $('access').textContent=r.status===401?'请先登录你的潼Chat账号。':r.status===403?'这项试听仅对 @bowen 开放。':'暂时无法连接内测服务。';
   return;
  }
  allowed=true;$('login').hidden=true;$('test').hidden=false;
  $('access').textContent='仅 @bowen 可用 · AI 合成语音';
 }catch{
  if(request!==accessSequence)return;
  if(!recheck)$('access').textContent='无法连接，请刷新重试。';else lock();
 }
}
function msg(text,mine=false){
 const b=document.createElement('div');b.className='msg '+(mine?'mine':'ai');
 const t=document.createElement('div');t.textContent=text;b.append(t);chat.append(b);chat.scrollTop=chat.scrollHeight;return [b,t];
}
$('sample').addEventListener('change',async e=>{
 const f=e.target.files?.[0];sample=null;epoch++;cancelVoice();releaseAudio();
 if(!f){$('sample-state').textContent='音色只在当前页面使用，不保存在网站。';return;}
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
eggs.addEventListener('change',()=>{if(!eggs.checked)cancelVoice(true);});
function splitReply(text){
 const z=text.trim();
 if(!z||/\`\`\`|https?:\/\/|^\s*(?:[-*+]\s|\d+[.、)）]\s)/m.test(z))return [z];
 const parts=(z.match(/[^。！？!?]+[。！？!?]*[”’」』）)]*|[。！？!?]+[”’」』）)]*/g)||[z]).map(x=>x.trim()).filter(Boolean);
 if(parts.length<=1||Array.from(z).length<18)return [z];
 // Keep the model's original order; at most three bubbles for a single reply.
 const splitAt=parts.length===2?1:Math.ceil(parts.length/3);
 const join=a=>a.join(' ').replace(/([。！？!?][”’」』）)]*) (?=[\u3400-\u9fff])/g,'$1');
 if(parts.length===2)return parts;
 return [join(parts.slice(0,splitAt)),join(parts.slice(splitAt,splitAt*2)),join(parts.slice(splitAt*2))].filter(Boolean);
}
function speechText(text){
 const z=text.replace(/https?:\/\/\S+/g,'').replace(/[*_\`#>]/g,'').replace(/\s+/g,' ').trim();
 const chars=Array.from(z), cap=52;if(chars.length<=cap)return z;
 const lead=chars.slice(0,cap).join('');
 const a=[...lead.matchAll(/[。！？!?；;]/g)].at(-1);
 return a&&a.index>10?lead.slice(0,a.index+1):chars.slice(0,cap-1).join('')+'。';
}
function parseVoiceRequest(text){
 // Direct natural commands only; quoted phrases, prior explanations, and negations stay ordinary chat.
 const tone='(?:回(?:答|复)?|说|讲)(?:一下|两句|一句|一段|一遍)?(?:给我|我|这个|这句)?';
 const cue='(?:用语音(?:来)?'+tone+'|(?:给我|跟我|请你)?发(?:给我)?(?:一条|一段|个|条)?语音(?:给我)?|语音(?:回复|回答)(?:我|一下)?|语音说(?:一句|一段|一下|给我)?|说(?:一句|一段|一下)?语音)';
 const first=new RegExp('^(?:(?:你能不能|可以不可以|你可以|能不能|能否|能|可以|请你|请|帮我|麻烦你|给我|你)\\s*)?'+cue+'(?:[吧吗么嘛呗呀])?(?:[\\s，,：:。！？!?]+([\\s\\S]*))?$');
 const last=new RegExp('^([\\s\\S]+?)[，,。；;！!？?\\n]\\s*(?:(?:请你|请|能不能|可以|你)\\s*)?'+cue+'[吧吗么嘛呗呀。！？!? ]*$');
 const pre=first.exec(text),end=pre?null:last.exec(text);
 return pre?{asked:true,question:(pre[1]||'').trim()}:end?{asked:true,question:end[1].trim()}:{asked:false,question:text};
}
function showAudio(blob,spoken,direct){
 const url=URL.createObjectURL(blob);urls.add(url);
 const [b,t]=msg('');t.hidden=true;t.textContent=spoken;
 const row=document.createElement('div');row.className='audio-line';
 const a=document.createElement('audio');a.controls=true;a.preload='none';a.src=url;a.setAttribute('aria-label',direct?'AI 合成语音':'AI 合成语音彩蛋');
 const tag=document.createElement('small');tag.textContent=direct?'AI 合成':'AI 合成 · 语音彩蛋';
 const show=document.createElement('button');show.type='button';show.textContent='看文字';
 show.addEventListener('click',()=>{t.hidden=!t.hidden;show.textContent=t.hidden?'看文字':'收起文字';});
 row.append(a,tag,show);b.append(row);chat.scrollTop=chat.scrollHeight;
}
async function voice(text,direct,replyStarted){
 if(!allowed||!sample||!text)return false;
 if(activeVoice){
  if(direct&&!activeVoice.direct){cancelVoice(true);}
  else return false;
 }
 if(attempts>=10)return false;
 const spoken=speechText(text);if(!spoken)return false;
 const en=epoch,controller=new AbortController(),ticket={controller,direct};
 const current=()=>activeVoice===ticket&&en===epoch&&allowed&&!controller.signal.aborted;
 activeVoice=ticket;
 try{
  const readyAt=replyStarted+random(10000,20000);
  // Generate while the delay runs; if our last request is still in its server throttle window, wait.
  const remaining=lastRequest+10200-Date.now();
  if(remaining>0)await delay(remaining);
  if(!current())return false;
  lastRequest=Date.now();attempts++;
  const r=await fetch(gate,{method:'POST',credentials:'same-origin',cache:'no-store',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify({text:spoken,reference:sample}),signal:AbortSignal.any([controller.signal,AbortSignal.timeout(65000)])});
  if(!current())return false;
  if(r.status===401||r.status===403){lock();void access();return false;}
  if(r.status===504)throw Error('timeout');
  if(!r.ok||!r.headers.get('content-type')?.startsWith('audio/wav'))throw Error('unavailable');
  const blob=await r.blob();
  const tail=readyAt-Date.now();if(tail>0)await delay(tail);
  if(!current())return false;
  showAudio(blob,spoken,direct);
  if(!direct){
   history.push({role:'assistant',content:spoken});
   if(history.length>12)history.splice(0,history.length-12);
  }
  return true;
 }catch(e){
  if(direct&&current()){
   const [b]=msg(e?.message==='timeout'||e?.name==='TimeoutError'?'这条语音超时了，先看上面的文字。':'这条语音没发出来，先看上面的文字。');
   b.classList.add('voice-fallback');
  }
  return false;
 }finally{if(activeVoice===ticket)activeVoice=null;}
}
function maybeEgg(question,reply,started){
 if(!eggs.checked||!sample||activeVoice||sessionTurn<2||Date.now()-lastRequest<90000||
    sensitive.test(question+' '+reply)||Math.random()>=0.21)return;
 const existing=question+' '+reply;
 const options=starters.map((x,i)=>[i,x]).filter(([i,[topic]])=>i!==previousStarter&&!topic.test(existing));
 if(!options.length)return;
 const [i,[,line]]=options[random(0,options.length-1)];
 previousStarter=i;
 void voice(line,false,started);
}
$('compose').addEventListener('submit',async e=>{
 e.preventDefault();if(!allowed||$('send').disabled)return;
 const p=$('prompt'),question=p.value.trim();if(!question)return;
 cancelVoice(true);
 p.value='';msg(question,true);
 const requested=parseVoiceRequest(question);
 const ask=requested.question;
 if(/^(?:请|那就|还是)?(?:换回文字|用文字回我|文字回复|只发文字)[吧。！？!?\s]*$/.test(question)){
  eggs.checked=false;msg('好，先只发文字。');return;
 }
 const en=epoch;
 if(requested.asked&&!ask){
  const reply='哎呀，明明能打字，你还真想听啊？行，我待会儿发一条。';
  msg(sample?reply:'想听语音的话，先选一下音色文件。');
  if(sample&&!voidVoice('哎，你还真想听我说话啊？行，那我打个招呼。',Date.now()))msg('上一条语音还在处理，先用文字聊。');
  return;
 }
 const [b,t]=msg('分身正在想…');$('send').disabled=true;
 try{
  const r=await fetch('/api/deepseek-avatar',{method:'POST',headers:{'Content-Type':'application/json'},credentials:'same-origin',body:JSON.stringify({messages:[...history.slice(-8),{role:'user',content:ask}]}),signal:AbortSignal.timeout(28000)});
  const j=await r.json();if(!r.ok||typeof j.reply!=='string'||!j.reply.trim())throw Error();
  if(!allowed||en!==epoch){b.remove();return;}
  const [head,...tail]=splitReply(j.reply);t.textContent=head;
  const started=Date.now();
  // Start an explicitly requested response ASAP; random asides wait until the text is complete.
  if(requested.asked){
   if(!sample)msg('先选音色文件，这条先用文字回你。');
   else if(!voidVoice(j.reply,started))msg('语音暂时发不了，这条先保留文字。');
  }
  for(const part of tail){
   await delay(random(340,670));
   if(!allowed||en!==epoch)return;
   msg(part);
  }
  history.push({role:'user',content:ask},{role:'assistant',content:j.reply});
  if(history.length>12)history.splice(0,history.length-12);
  sessionTurn++;
  if(!requested.asked)maybeEgg(ask,j.reply,started);
 }catch{if(allowed&&en===epoch)t.textContent='这条回复没发出来，可以再试一次。';else b.remove();}
 finally{$('send').disabled=false;p.focus();}
});
function voidVoice(text,started){
 if((activeVoice&&activeVoice.direct)||attempts>=10)return false;
 void voice(text,true,started);
 return true;
}
window.addEventListener('pageshow',()=>void access());
window.addEventListener('pagehide',()=>{lock();});
window.addEventListener('focus',()=>{if(allowed)void access(true);});
