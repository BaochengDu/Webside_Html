import {matchChoice} from '/site-help-actions.js?v=5';
import {mediaIntent} from '/assistant-media-intent.mjs';
import {workbenchPlan,workbenchTarget,cueCorrection,looksLikeCueCorrection} from '/assistant-media-workbench.js?v=1';
import {installAiMessageActions} from '/chat-ai-message-actions.js?v=1';
import {enterSubmits,submitForm} from '/form-enter.js?v=1';
import {installLocalChatVoice} from '/chat-local-voice.js?v=4';
let localKnowledge;
void import('./site-help-knowledge.js?v=7').then(x=>{localKnowledge=x}).catch(()=>{});
const containsPrivateData=text=>/(?:^|[^\d])(?:\d{17}[\dXx]|(?:\d[ -]?){14,19})(?!\d)|(?:^|\W)sk-[A-Za-z0-9_-]{12,}|(?:密码|验证码|密钥|身份证号|银行卡号|token)\s*(?:是|为|=|:|：|\s)\s*[\w.+/-]{4,}|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/iu.test(text);

const $=id=>document.getElementById(id);
const args=new URLSearchParams(location.search);
const embedded=args.get('widget')==='1' && parent!==window;
const app=args.get('app')==='1' && !embedded;
const nativeChat=args.get('nativechat')==='1'&&/Android|Bowen/i.test(navigator.userAgent);
const page=args.get('page')||location.pathname;
const log=$('messages'), input=$('question'), send=$('send'), examples=$('examples');
let busy=false, choice=null;
const voice=installLocalChatVoice({button:$('help-voice'),input,status:$('help-voice-status'),canRecord:()=>!busy});
const history=[];
const msgActions=installAiMessageActions({peer:'help',root:log,input,composer:$('ask'),render:row=>append(row.body,row.mine?'user':'helper'),busy:()=>busy,assistant:'AI 小助手',note:m=>{$('help-voice-status').textContent=m;}});
void msgActions.ready();
const actionRegistry=!nativeChat?import('./site-help-actions.js?v=5').then(async m=>({m,tools:await m.loadActionRegistry()})).catch(()=>null):Promise.resolve(null);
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
  while(log.children.length>50){const old=[...log.children].find(node=>!node.querySelector('.assistant-workbench iframe'));if(!old)break;old.remove();}
  log.scrollTop=log.scrollHeight;return wrap;
}
function refreshExamples(){
  const samples=['查我的潼币流水','明天我的旅行行程','怎么获取潼币？',app?'帮我做黑白扫描':'PDF 页序怎么调？'];
  for(const str of samples){const b=document.createElement('button');b.type='button';b.textContent=str;b.addEventListener('click',()=>void ask(str));examples.append(b);}
}
function actions(wrap,action){
  if(!action)return;
  const note=document.createElement('small');note.textContent=action.text;
  const target=workbenchTarget(action.workbench);
  if(target){
    const card=document.createElement('details');card.className='assistant-workbench';card.open=true;
    const summary=document.createElement('summary');summary.textContent=action.name+'工作台';
    const frame=document.createElement('iframe');frame.title=action.name+'工作台';frame.dataset.workbenchKind=action.workbench.kind;frame.referrerPolicy='same-origin';
    frame.setAttribute('sandbox','allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox allow-downloads allow-modals');
    if(target.requirements)frame.addEventListener('load',()=>{
      frame.contentWindow?.postMessage({type:'tongchat-meeting-brief',value:target.requirements},location.origin);
    },{once:true});
    frame.src=target.url;card.append(summary,frame);wrap.append(note,card);log.scrollTop=log.scrollHeight;return;
  }
  const a=document.createElement('a');a.className='assistant-action';a.textContent=action.name+' ↗';a.href=action.url;a.target='_blank';a.rel='noopener';
  wrap.append(note,a);log.scrollTop=log.scrollHeight;
}
function clearChoice(){
  if(!choice)return;
  choice.buttons.forEach(b=>{b.disabled=true;b.tabIndex=-1;});choice=null;
}
function finishChoice(option,typed=false){
  if(!choice)return;
  clearChoice();
  if(typed){append(option==='cancel'?'取消':option.label,'user');input.value='';}
  if(option==='cancel'){append('已取消，未打开工具。');return;}
  if(option.next){presentChoices(option.next,matchChoice);return;}
  const wrap=append('已选择：'+option.label);
  actions(wrap,option.action);
  if(!typed)wrap.querySelector('a,summary')?.focus();
}
function presentChoices(plan,match){
  const card=append(plan.prompt);
  const hint=document.createElement('small');hint.textContent='点击选项，或在聊天框输入序号或名称；输入「取消」可退出。';
  const group=document.createElement('div');group.className='assistant-choices';
  group.setAttribute('role','group');group.setAttribute('aria-label',plan.prompt);
  const buttons=plan.options.map((option,i)=>{
    const b=document.createElement('button');b.type='button';b.textContent=(i+1)+' · '+option.label;b.tabIndex=i?-1:0;
    b.onclick=()=>finishChoice(option);
    b.onkeydown=event=>{
      const jumps={ArrowRight:1,ArrowDown:1,ArrowLeft:-1,ArrowUp:-1,Home:-i,End:plan.options.length-1-i};
      if(!Object.hasOwn(jumps,event.key))return;
      event.preventDefault();
      const next=(i+jumps[event.key]+buttons.length)%buttons.length;
      buttons.forEach((button,index)=>{button.tabIndex=index===next?0:-1;});buttons[next].focus();
    };
    group.append(b);return b;
  });
  if(plan.hint){const intro=document.createElement('small');intro.textContent=plan.hint;card.append(intro);}
  card.append(hint,group);choice={buttons,options:plan.options,match};log.scrollTop=log.scrollHeight;
}
function modelHistory(){return history.slice(-6).map(x=>({role:x.role,content:x.content.slice(0,360)}))}
async function ask(text){
  const question=text.trim();
  if(busy||!question||question.length>180)return;
  voice.cancel();
  if(choice){
    const answer=choice.match(question,choice.options);
    if(answer){finishChoice(answer,true);return;}
    if(/^(?:选(?:择|第)?|第)?\s*[\d一二三四五六七八九十]+\s*(?:[号项个]?)$/.test(question)){
      append('这不在当前选项里，请输入按钮上的序号，或输入「取消」。');input.value='';return;
    }
    clearChoice();
  }
  if(containsPrivateData(question)||localKnowledge?.asksSensitive(question)){append('请不要在客服里填写密码、验证码、证件号码或其他敏感信息。');input.value='';return;}
  if(looksLikeCueCorrection(question)){
    const edit=cueCorrection(question),frames=[...log.querySelectorAll('iframe[data-workbench-kind="subtitles"]')];
    input.value='';
    if(!edit){append('请用明确的时间和原词，例如：把 01:23 那句的“旧名”改成“新名”。这样不会改错字幕。');return;}
    if(frames.length!==1){append(frames.length?'当前有多个字幕工作台，请在要修改的卡片里用「快捷改一条字幕」。':'请先打开一个字幕工作台，导入或生成字幕后再发送这个修改。');return;}
    const card=frames[0].closest('details');card.open=true;
    frames[0].contentWindow?.postMessage({type:'tongchat-subtitle-cue-preview',edit},location.origin);
    append('已把这处修改交给字幕卡片匹配。先看预览，点「应用这一处」才会修改。');
    card.scrollIntoView({block:'nearest'});return;
  }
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
  const registry=await actionRegistry;
  const plan=(!nativeChat&&await workbenchPlan(mediaIntent(question),question))||registry?.m.suggestChoices(registry.tools,question,local?.tool);
  if(plan){
    if(plan.options)presentChoices(plan,matchChoice);
    else actions(append('已准备对应工具。'),plan.action);
    busy=false;voice.update();send.disabled=false;examples.querySelectorAll('button').forEach(b=>{b.disabled=false});
    return;
  }
  const wait=append('正在想…');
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

