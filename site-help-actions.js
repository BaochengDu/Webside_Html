const safePath=/^\/[a-z0-9][a-z0-9-]{0,47}\.html$/;
function safeMap(obj){
  return obj&&typeof obj==='object'&&Object.keys(obj).length<=8&&Object.entries(obj).every(([k,v])=>/^[a-z][a-z0-9-]{0,20}$/.test(k)&&typeof v==='string'&&v.length<=80);
}
export async function loadActionRegistry(){
  try{
    const response=await fetch('/tool-actions.json',{cache:'no-cache',signal:AbortSignal.timeout(3000)});
    const data=await response.json();if(!response.ok||data.version!==1||!Array.isArray(data.tools))return [];
    return data.tools.slice(0,40).filter(t=>t&&typeof t.title==='string'&&safePath.test(t.path)&&Array.isArray(t.aliases)&&Array.isArray(t.actions));
  }catch{return []}
}
function hit(text,terms){
  return Math.max(0,...terms.slice(0,25).filter(x=>typeof x==='string'&&x.length&&text.includes(x.toLowerCase())).map(x=>x.length));
}
function params(a,q){
  let rule=a.params;
  const out={};
  if(rule==='pdf-pages'&&!/交换|调换|重排|删除|不要/.test(q)){
    const raw=q.match(/(?:页码[：:\s]*)([\d,，、\s\-–]{1,60})/)?.[1]||q.match(/第\s*([\d,，、\s\-–]{1,60})\s*页/)?.[1];
    if(raw)out.pages=raw.trim().replace(/[，、]/g,',').replace(/–/g,'-').replace(/\s/g,'');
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
  if(/不用代办|不压缩|不要处理|只想知道/.test(q))return null;
  const lower=q.toLowerCase().replace(/\s+/g,'');
  const candidates=[];
  for(const t of registry){
    const alias=hit(lower,t.aliases);
    if(!alias&&t.id!==localTool)continue;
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
  const target=registry.find(t=>t.id===localTool)||registry.map(t=>({t,score:hit(lower,t.aliases)})).sort((a,b)=>b.score-a.score).find(x=>x.score>=3)?.t;
  return target?{name:'打开'+target.title,text:'打开对应工具，不读取或上传任何文件。',url:target.path}:null;
}
