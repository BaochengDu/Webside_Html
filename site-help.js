import {answerLocal,asksSensitive,examples,tools} from './site-help-knowledge.js';

const $=(id)=>document.getElementById(id);
const app=new URLSearchParams(location.search).get('app')==='1';
const log=$('messages'), input=$('question'), dialog=$('action-dialog'), action=$('open-action');
const postAllowed=async()=> {
  try {
    const r=await fetch('api/site-help',{cache:'no-store',signal:AbortSignal.timeout(2500)});
    return r.ok && (await r.json()).available === true;
  }catch{return false}
};
let busy=false;
if(app)$('mode-description').textContent='查工具怎么用，也可以确认后打开工具。客服不接收照片、视频或 PDF。';
function add(text,kind='helper'){
  const wrap=document.createElement('div'), content=document.createElement('p');
  wrap.className='bubble '+kind;
  content.textContent=text;wrap.append(content);
  log.append(wrap);while(log.children.length>24)log.firstElementChild.remove();
  ensureVisible();return wrap;
}
function ensureVisible(){log.scrollTop=log.scrollHeight}
function button(text,onClick,where){const b=document.createElement('button');b.type='button';b.textContent=text;b.addEventListener('click',onClick);where.append(b);return b}
function confirmation(tool,preset){
  action.href=preset?'document-scan.html?filter=bw&preview=1':tool.path;
  $('action-title').textContent=preset?'打开「黑白扫描」？':'打开「'+tool.name+'」？';
  $('action-details').textContent=preset?'只会预设黑白增强。打开后请你自己选一张照片，客服不会访问你的相册。':'只会打开工具，不会读取、上传或处理任何文件。';
  dialog.showModal();
}
$('cancel-action').addEventListener('click',()=>dialog.close());
action.addEventListener('click',()=>dialog.close());
function fromLocal(local,query){
  const preset=local.tool==='scan'&&/黑白|变清晰|扫描增强|黑白增强/u.test(query);
  const el=add(preset?'打开「文档扫描」，导入照片并检查四角，再选择「黑白增强」。证件、印章或浅色细节建议保留原色。扫描和预览均在本机处理。':local.answer);
  if(app && Object.hasOwn(tools,local.tool)){
    const tool=tools[local.tool];
    button(preset?'准备黑白扫描':'打开'+tool.name,()=>confirmation(tool,preset),el);
  }
  ensureVisible();
}
async function cloudAsk(query,b){
  if(busy)return;
  busy=true;b.disabled=true;
  const wait=add('正在请求 AI 补充说明…');
  try{
    const r=await fetch('api/site-help',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({question:query}),signal:AbortSignal.timeout(17000)});
    const payload=await r.json();
    wait.firstElementChild.textContent=r.ok&&typeof payload.answer==='string'?payload.answer:payload.error||'AI 暂时不可用，可继续使用常见问题。';
  }catch{wait.firstElementChild.textContent='AI 暂时不可用，可继续使用常见问题。'}
  finally{busy=false;ensureVisible()}
}
async function ask(q){
  if(!q||q.length>180)return;
  if(asksSensitive(q)){fromLocal(answerLocal(q),q);return}
  add(q,'user');
  const local=answerLocal(q);
  if(local){fromLocal(local,q);return}
  const el=add('本地说明没有匹配到。可以加上工具名和想做的事再问一次。');
  if(await postAllowed()&&el.isConnected){
    const note=document.createElement('p');note.textContent='也可以把这一条问题发送给 DeepSeek 获取补充说明。';el.append(note);
    const b=button('同意发送给 AI',()=>cloudAsk(q,b),el);ensureVisible();
  }
}
$('ask').addEventListener('submit',e=>{e.preventDefault();const q=input.value.trim();if(q){input.value='';void ask(q)}});
for(const q of examples)button(q,()=>void ask(q),$('examples'));
