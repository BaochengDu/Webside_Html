// V1 is display-only. A client binds IDs to local functions and enforces consent.
export const ASSISTANT_PANELS_URL='/assistant-panels.v1.json';
const freezePanel=(title,message,choices)=>Object.freeze({
 title,message,choices:Object.freeze(choices.map(([id,label])=>Object.freeze({id,label})))
});
const local=Object.freeze({
 'subtitles.mode':freezePanel('字幕怎么转写？','本机转写不上传音视频。选云端后，会先说明上传内容，并显示报价。',[['local','本机转写'],['cloud','云端转写']]),
 'subtitles.output':freezePanel('想拿到什么文件？','请选择字幕文件或带字幕的视频。',[['srt','SRT 字幕'],['video','带字幕的视频']]),
 'minutes.source':freezePanel('会议纪要用什么素材？','可选会议录音或直接粘贴逐字稿。',[['recording','选择会议录音'],['transcript','粘贴逐字稿']])
});
const bytesLimit=16384;
const own=(obj,key)=>Object.hasOwn(obj,key);
const isObject=v=>v!==null&&typeof v==='object'&&!Array.isArray(v)&&[Object.prototype,null].includes(Object.getPrototypeOf(v));
const exact=(v,keys)=>isObject(v)&&Object.keys(v).length===keys.length&&keys.every(k=>own(v,k));
const copy=(s,max,{empty=false}={})=>typeof s==='string'&&s.length<=max&&(empty||s.trim().length>0)&&
 !/[<>\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/u.test(s)&&!/(?:https?:\/\/|javascript:|data:)/i.test(s);

export function parseAssistantPanel(catalog,id){
 if(typeof id!=='string'||!own(local,id)||!exact(catalog,['version','panels'])||catalog.version!==1||!isObject(catalog.panels)||!own(catalog.panels,id))return null;
 const d=catalog.panels[id], fallback=local[id];
 if(!exact(d,['title','message','choices'])||!copy(d.title,60)||!copy(d.message,240,{empty:true})||!Array.isArray(d.choices)||d.choices.length!==fallback.choices.length)return null;
 const expected=new Set(fallback.choices.map(choice=>choice.id));
 const labels=new Set();
 for(const choice of d.choices){
  if(!exact(choice,['id','label'])||!expected.delete(choice.id)||!copy(choice.label,32))return null;
  const display=choice.label.normalize('NFKC').trim().toLowerCase();
  if(labels.has(display))return null;
  labels.add(display);
 }
 return freezePanel(d.title.trim(),d.message.trim(),d.choices.map(c=>[c.id,c.label.trim()]));
}
async function readSmallJson(response){
 if(!response.ok||!/^application\/json\b/i.test(response.headers.get('content-type')??'')||Number(response.headers.get('content-length'))>bytesLimit||!response.body)throw Error();
 const reader=response.body.getReader(),decoder=new TextDecoder('utf-8',{fatal:true});
 let count=0,result='';
 try{
  while(true){
   const part=await reader.read();if(part.done)break;
   count+=part.value.byteLength;if(count>bytesLimit)throw Error();
   result+=decoder.decode(part.value,{stream:true});
  }
  return JSON.parse(result+decoder.decode());
 }catch(error){try{await reader.cancel();}catch{}throw error;}
 finally{reader.releaseLock();}
}
export async function loadAssistantPanel(id,{fetcher=globalThis.fetch}={}){
 if(typeof id!=='string'||!own(local,id))return null;
 try{
  const response=await fetcher(ASSISTANT_PANELS_URL,{cache:'no-cache',credentials:'omit',redirect:'error',signal:AbortSignal.timeout(1800)});
  return parseAssistantPanel(await readSmallJson(response),id)??local[id];
 }catch{return local[id];}
}
