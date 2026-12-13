import {loadAssistantPanel} from '/assistant-panels.mjs';
const modes={subtitles:new Set(['local','baidu','srt']),minutes:new Set(['audio','text'])};
const langs=new Set(['en','ja','ko','es','fr']);
function action(kind,mode,intent={}){
 const titles={subtitles:'视频字幕',minutes:'会议纪要'};
 return {name:titles[kind],workbench:{kind,mode,...(kind==='minutes'?{requirements:intent.requirements||''}:{
    target:intent.target,output:intent.output,bilingual:intent.bilingual})},
  text:kind==='minutes'?'在工具卡片中选录音或粘贴逐字稿。任何云端上传、转写或整理，均先显示报价并等你确认。':
   '在工具卡片中选视频或现有字幕。只有确认云端报价后，才会发送音频或待翻译文字。'};
}
export async function workbenchPlan(intent,text){
 if(!intent||!Object.hasOwn(modes,intent.kind))return null;
 const {kind}=intent;
 if(kind==='subtitles'){
  const selected=/导入|已有|现成/.test(text)&&/\bsrt\b|字幕文件/.test(text.toLowerCase())?'srt':
   /(?:本地|免费)(?:识别|转写|生成|模型)/.test(text)?'local':/(?:百度|云端)(?:识别|转写)/.test(text)?'baidu':null;
  const [modePanel,outputPanel]=await Promise.all([
   selected?null:loadAssistantPanel('subtitles.mode'),intent.output?null:loadAssistantPanel('subtitles.output')
  ]);
  const output=mode=>!outputPanel?{action:action(kind,mode,intent)}:{
   prompt:outputPanel.title,hint:outputPanel.message,options:outputPanel.choices.map(({id,label})=>({label,key:id,action:action(kind,mode,{...intent,output:id})}))
  };
  if(selected)return output(selected);
  const next=mode=>{const plan=output(mode);return plan.action?plan:{next:plan};};
  return {prompt:modePanel.title,hint:modePanel.message,options:[
   ...modePanel.choices.map(({id,label})=>({label,key:id,...next(id==='cloud'?'baidu':'local')})),
   {...next('srt'),label:'导入现有 SRT',key:'srt'}
  ]};
 }
 const selected=/粘贴|已有逐字稿|现成逐字稿/.test(text)?'text':/选录音|上传录音|用录音|转写录音/.test(text)?'audio':null;
 if(selected)return {action:action(kind,selected,intent)};
 const panel=await loadAssistantPanel('minutes.source');
 return {prompt:panel.title,hint:panel.message,options:panel.choices.map(({id,label})=>({label,key:id,action:action(kind,id==='recording'?'audio':'text',intent)}))};
}
export function workbenchTarget(value){
 const {kind,mode}=value||{};
 if(!Object.hasOwn(modes,kind)||!modes[kind].has(mode))return null;
 const q=new URLSearchParams({widget:'1',from:'assistant',mode});
 if(kind==='subtitles'){
  if(langs.has(value.target))q.set('target',value.target);
  if(['srt','video'].includes(value.output))q.set('output',value.output);
  if(typeof value.bilingual==='boolean')q.set('dual',value.bilingual?'1':'0');
 }
 const source=kind==='subtitles'?'/video-subtitles.html':'/meeting-minutes.html';
 const hash=kind==='subtitles'&&mode==='srt'?'#editor-title':kind==='minutes'&&mode==='text'?'#text-step':'';
 return {url:source+'?'+q+hash,requirements:kind==='minutes'&&typeof value.requirements==='string'?value.requirements.slice(0,180):''};
}
export const looksLikeCueCorrection=text=>typeof text==='string'&&/^\s*把\s*(?:\d{1,2}:){1,2}\d{2}(?:\.\d{1,3})?\s*(?:那句|的那句|那条)/u.test(text);
export function cueCorrection(text){
 if(!looksLikeCueCorrection(text)||text.length>180)return null;
 const match=/^\s*把\s*((?:\d{1,2}:){1,2}\d{2}(?:\.\d{1,3})?)\s*(?:那句|的那句|那条)\s*(?:的\s*)?[“"]([^“”"\n]{1,50})[”"]\s*改(?:成|为)\s*[“"]([^“”"\n]{1,60})[”"]\s*[。！!]?\s*$/u.exec(text);
 if(!match)return null;
 const parts=match[1].split(':').map(Number),seconds=parts.reduce((a,b)=>a*60+b,0);
 if(parts.slice(1).some(x=>x>=60)||seconds<0||seconds>=3600||!match[2].trim()||!match[3].trim()||match[2]===match[3])return null;
 return {seconds,before:match[2],after:match[3]};
}
