import {installAiMessageActions} from '/chat-ai-message-actions.js?v=1';
import {enterSubmits,submitForm} from '/form-enter.js?v=1';
import {installLocalChatVoice} from '/chat-local-voice.js?v=3';
let localKnowledge;
void import('./site-help-knowledge.js?v=6').then(x=>{localKnowledge=x}).catch(()=>{});
const containsPrivateData=text=>/(?:^|[^\d])(?:\d{17}[\dXx]|(?:\d[ -]?){14,19})(?!\d)|(?:^|\W)sk-[A-Za-z0-9_-]{12,}|(?:密码|验证码|密钥|身份证号|银行卡号|token)\s*(?:是|为|=|:|：|\s)\s*[\w.+/-]{4,}|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/iu.test(text);

const $=id=>document.getElementById(id);
const args=new URLSearchParams(location.search);
const embedded=args.get('widget')==='1' && parent!==window;
const app=args.get('app')==='1' && !embedded;
const nativeChat=args.get('nativechat')==='1'&&/Android|Bowen/i.test(navigator.userAgent);
const page=args.get('page')||location.pathname;
const log=$('messages'), input=$('question'), send=$('send'), examples=$('examples');
let busy=false;
const voice=installLocalChatVoice({button:$('help-voice'),input,status:$('help-voice-status'),canRecord:()=>!busy});
const history=[];
const msgActions=installAiMessageActions({peer:'help',root:log,input,composer:$('ask'),render:row=>append(row.body,row.mine?'user':'helper'),busy:()=>busy,assistant:'网站 AI 客服',note:m=>{$('help-voice-status').textContent=m;}});
void msgActions.ready();
const actionRegistry=app?import('./site-help-actions.js').then(async m=>({m,tools:await m.loadActionRegistry()})).catch(()=>null):Promise.resolve(null);
if(nativeChat)document.documentElement.classList.add('embedded');
if(embedded){
  document.documentElement.classList.add('embedded');
  document.addEventListener('keydown',e=>{if(e.key==='Escape')parent.postMessage('bowen-help-close',location.origin)});
}
if(app){
  document.documentElement.classList.add('in-app');
  $('mode').textContent='APP / AI 代办';
  $('mode-description').textContent='能回答，也能把操作交给对应工具。选文件前不会读取或处理它们。';
}
function append(text,kind='helper'){
  const wrap=document.createElement('div'), content=document.createElement('p');
  wrap.className='bubble '+kind;content.textContent=text;wrap.append(content);log.append(wrap);
  while(log.children.length>50)log.firstElementChild.remove();
  log.scrollTop=log.scrollHeight;return wrap;
}
function refreshExamples(){
  const samples=app?['帮我做黑白扫描','帮我压缩图片']:['PDF 页序怎么调？','怎么做双语字幕？'];
  for(const str of samples){const b=document.createElement('button');b.type='button';b.textContent=str;b.addEventListener('click',()=>void ask(str));examples.append(b);}
}
function actions(wrap,action){
  if(!action)return;
  const note=document.createElement('small');note.textContent=action.text;
  const a=document.createElement('a');a.className='assistant-action';a.textContent=action.name+' ↗';a.href=action.url;
  wrap.append(note,a);log.scrollTop=log.scrollHeight;
}
function modelHistory(){return history.slice(-6).map(x=>({role:x.role,content:x.content.slice(0,360)}))}
async function ask(text){
  const question=text.trim();
  if(busy||!question||question.length>180)return;
  voice.cancel();
  if(containsPrivateData(question)||localKnowledge?.asksSensitive(question)){append('请不要在客服里填写密码、验证码、证件号码或其他敏感信息。');input.value='';return;}
  busy=true;
  let draft;
  try{draft=await msgActions.submit(question);}catch(e){$('help-voice-status').textContent=e.message;busy=false;return;}
  if(draft.handled){busy=false;input.focus();return;}
  const saved=msgActions.context();
  const previous=(saved.length?saved:modelHistory()).slice(-6).map(x=>({role:x.role,content:x.content.slice(0,360)}));
  if(draft.quote)previous.push({role:'assistant',content:('用户正在引用这条消息：'+draft.quote).slice(0,360)});
  const current=append(question,'user');msgActions.add(question,true,current);input.value='';
  const local=localKnowledge?.answerLocal(question);
  busy=true;voice.update();send.disabled=true;examples.querySelectorAll('button').forEach(b=>{b.disabled=true});
  const wait=append('正在想…');
  if(app)void actionRegistry.then(registry=>{
    const action=registry?.m.suggest(registry.tools,question,local?.tool);
    if(action){const entry=append('可以现在开始。');actions(entry,action);}
  });
  let answer;
  try{
    const r=await fetch('/api/site-help',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({question,history:previous.slice(-6),page}),signal:AbortSignal.timeout(17000)});
    const json=await r.json();
    if(!r.ok||typeof json.answer!=='string'||!json.answer.trim())throw new Error(r.status===429?'频率':'暂不可用');
    answer=json.answer.trim();
  }catch(e){
    answer=local?.answer || (e?.message==='频率'?'问题发得有点快，稍等一下再试。':'暂时联系不上客服。请稍后试试，或者告诉我你在用哪个工具。');
    if(local?.answer)answer+='（AI 暂不可用，以上是本地使用说明。）';
  }
  wait.firstElementChild.textContent=answer;
  msgActions.add(answer,false,wait);
  history.push({role:'user',content:question},{role:'assistant',content:answer});if(history.length>6)history.splice(0,history.length-6);
  busy=false;voice.update();send.disabled=false;examples.querySelectorAll('button').forEach(b=>{b.disabled=false});log.scrollTop=log.scrollHeight;
}
enterSubmits(input,()=>{if(!busy)submitForm($('ask'));});
$('ask').addEventListener('submit',e=>{e.preventDefault();void ask(input.value)});
refreshExamples();
send.disabled=false;

