const paths={scan:'/document-scan.html',pdf:'/pdf-tools.html',image:'/image-tools.html',meeting:'/meeting-minutes.html',video:'/video-subtitles.html',album:'/album.html',avatar:'/ai-avatar.html',travel:'/travel.html',calendar:'/calendar.html'};
const allowed=t=>t&&Object.hasOwn(paths,t.id)&&t.path===paths[t.id];
const taskWords=/(?:帮我|我想|我要|请帮|给我|替我|代办|带我|换成|怎么(?:做|打开|用)|如何(?:做|打开|用)|(?:证件照|人像).*(?:红底|白底|蓝底|底色)|^(?:请)?(?:打开|查看|进入|制作|生成|选|新建|合并|压缩|扫描|导入))/;
const excluded=/小游戏|数独|朋友圈|贪吃蛇|雷霆战机|价格|收费|多少钱|原理|是什么|为什么|只想知道|不要(?:处理|打开)|不用(?:代办|打开)/;
function safeMap(obj){
  return obj&&typeof obj==='object'&&Object.keys(obj).length<=8&&Object.entries(obj).every(([k,v])=>/^[a-z][a-z0-9-]{0,20}$/.test(k)&&typeof v==='string'&&v.length<=80);
}
export async function loadActionRegistry(){
  try{
    const response=await fetch('/tool-actions.json',{cache:'no-cache',signal:AbortSignal.timeout(3000)});
    const data=await response.json();if(!response.ok||data.version!==1||!Array.isArray(data.tools))return [];
    return data.tools.slice(0,40).filter(t=>t&&typeof t.title==='string'&&allowed(t)&&Array.isArray(t.aliases)&&Array.isArray(t.actions));
  }catch{return []}
}
function hit(text,terms){
  return Math.max(0,...terms.slice(0,25).filter(x=>typeof x==='string'&&x.length&&text.includes(x.toLowerCase())).map(x=>x.length));
}
function params(a,q){
  let rule=a.params;
  const out={};
  if(rule==='pdf-pages'&&!/交换|调换|重排|删除|不要/.test(q)){
    const raw=q.match(/(?:页码[：:\s]*)([\d,，、\s\-–到至]{1,60})/)?.[1]||q.match(/第\s*([\d,，、\s\-–到至]{1,60})\s*页/)?.[1];
    if(raw)out.pages=raw.trim().replace(/[，、]/g,',').replace(/[–到至]/g,'-').replace(/\s/g,'');
  }
  if(rule==='image-compression'||rule==='image-format'){
    const f=q.match(/jpe?g|png|webp/i)?.[0]?.toLowerCase();
    if(f)out.format=f.startsWith('jp')?'jpg':f;
    const kb=q.match(/\b(\d{1,5})\s*(?:kb|k\b)/i)?.[1];
    if(kb&&rule==='image-compression')out.kb=String(Math.max(5,Math.min(20000,Number(kb))));
    if(!f&&rule==='image-format')return null;
  }
  if(rule==='image-resize'){
    const box=q.match(/(\d{2,4})\s*[x×*]\s*(\d{2,4})/i);
    const w=box?.[1]||q.match(/宽(?:度)?(?:为|到|改成|限制)?[：:\s]*(\d{2,4})/)?.[1];
    const h=box?.[2]||q.match(/高(?:度)?(?:为|到|改成|限制)?[：:\s]*(\d{2,4})/)?.[1];
    if(w&&Number(w)<=8000)out.w=w;if(h&&Number(h)<=8000)out.h=h;
    if(!out.w&&!out.h)return null;
  }
  return out;
}
export function suggest(registry,q,localTool){
  if(typeof q!=='string'||q.length>180||excluded.test(q)||!taskWords.test(q.trim()))return null;
  registry=registry.filter(allowed);
  const lower=q.toLowerCase().replace(/\s+/g,'');
  const candidates=[];
  for(const t of registry){
    const alias=hit(lower,t.aliases);
    if(!alias)continue;
    for(const a of t.actions.slice(0,20)){
      if(!a||!Array.isArray(a.terms)||!safeMap(a.query)||typeof a.label!=='string'||typeof a.hint!=='string')continue;
      const match=hit(lower,a.terms);
      if(!match)continue;
      const more=params(a,q);
      if(more===null)continue;
      const qs=new URLSearchParams({...a.query,...more}).toString();
      const bonus=(t.id==='pdf'&&/pdf/.test(lower)?8:0)+(t.id==='album'&&/相册/.test(lower)?10:0)+(t.id==='image'&&a.id==='photo-compress'&&/压缩|kb/i.test(lower)?6:0);
      candidates.push({id:a.id,name:a.label,text:a.hint,url:t.path+(qs?'?'+qs:''),score:alias*2+match*3+bonus});
    }
  }
  if(candidates.length)return candidates.sort((a,b)=>b.score-a.score)[0];
  const target=registry.map(t=>({t,score:hit(lower,t.aliases)})).sort((a,b)=>b.score-a.score).find(x=>x.score>=2)?.t;
  return target?{name:'打开'+target.title,text:'打开对应工具，不读取或上传任何文件。',url:target.path}:null;
}

const colorOptions=[['蓝底','blue'],['白底','white'],['红底','red'],['原背景','original']];
export function suggestChoices(registry,q,localTool){
 // An account lookup must reach the authenticated assistant, not open a generic tool card.
 if(typeof q==='string' && /(?:旅行|行程)/u.test(q) &&
    !/(?:打开|进入|新建|创建|编辑|修改|更改|调整|改成|新增|删除|分享|取消|生成|规划|制作)/u.test(q) &&
    /(?:查|看|列|显示|告诉我|我的|有什么|有哪些|去哪|[昨今明]天|[前后]天|\d{1,2}月\d{1,2}|\d{4}[-/.]\d{1,2}[-/.]\d{1,2})/u.test(q))return null;
 if(typeof q==='string' && q.length<=180 && registry.some(t=>t?.id==='travel'&&allowed(t)) && !excluded.test(q)){
   const request=q.trim();
   // Existing-trip editing has its own flow. No title, note, URL, or identifiers
   // are inferred from chat or put in the handoff URL.
   const travelScope=/(?:行程|旅行|景点|旅途|旅行安排)/;
   const edit=/(?:编辑|修改|更改|调整|改一下|改成|改到|换成|改时间|改地点|改日期|改备注)/;
   if(travelScope.test(request)&&edit.test(request)&&!/(?:不(?:要|用|想)(?:再)?(?:编辑|修改|更改|调整|改)|删除|移除|分享|邀请码|取消|算了)/.test(request)){
     return {action:{name:'选择要编辑的旅行安排',text:'只列出你能编辑的行程。选好一项安排后，可核对原内容并修改，点「保存安排」才会更新。',url:'/travel.html?assist=edit'}};
   }
   const draft=/^(?:帮我)?(?:新建|创建)行程[：:\s]+([^\n。]{1,60}?)\s+(\d{4}-\d{2}-\d{2})\s*(?:至|到|~|–)\s*(\d{4}-\d{2}-\d{2})[。！!]?$/u.exec(q.trim());
   if(draft){
     const delta=Date.parse(draft[3])-Date.parse(draft[2]);
     if(Number.isFinite(delta)&&delta>=0&&delta<90*86400000){
       const query=new URLSearchParams({assist:'create',title:draft[1],start:draft[2],end:draft[3]});
       return {action:{name:'打开已填好的行程草稿',text:'核对地点和日期后可点击创建，不会自动写入。',url:'/travel.html?'+query}};
     }
   }
 }
 const base=suggest(registry.filter(t=>t.id!=='video'&&t.id!=='meeting'),q,localTool);if(!base)return null;
 if(/证件照|人像换底|人像换背景/.test(q)&&registry.some(t=>t?.id==='image'&&allowed(t))){
   const options=colorOptions.map(([label,key])=>({label,key,action:{name:'选照片并预览'+label,text:'选好照片后只在设备上生成预览，不上传、不扣币、不自动下载。',url:'/image-tools.html?assist=portrait&color='+key+'#portraitPick'}}));
   const preferred=options.filter(option=>q.includes(option.label));
   return preferred.length===1?{action:preferred[0].action}:{prompt:'证件照要用什么底色？',options};
 }
 if(/pdf/i.test(q)&&!base.id&&registry.some(t=>t?.id==='pdf'&&allowed(t))){
  return {prompt:'要对 PDF 做什么？',options:[
   ...[['合并 PDF','merge'],['提取页码','extract'],['照片转 PDF','images']].map(([label,key])=>({label,key,action:{name:'去选择文件',text:'按所选模式打开 PDF 工具；文件只在本机处理。',url:'/pdf-tools.html?assist='+key+'#pick'}}))
  ]};
 }
 return {action:base};
}
export function matchChoice(text,options){
 const value=text.trim().toLowerCase().replace(/[。！？!?]$/,'');
 if(/^(?:取消|算了|不用了|退出)$/.test(value))return 'cancel';
 const number=/^(?:选(?:第|择)?|第)?\s*([1-9一二三四五六七八九])\s*(?:[号项个]?)$/.exec(value)?.[1];
 if(number){const index=Number(number)||'一二三四五六七八九'.indexOf(number)+1;return options[index-1]||null;}
 const name=value.replace(/^(?:选择|我选|选|用|要)\s*/,'');
 return options.find(option=>option.label.toLowerCase()===name||option.key.toLowerCase()===name)||null;
}
