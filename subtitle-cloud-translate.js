export const DOWNLOAD_NOTICE='只发送字幕文字，到 DeepSeek 翻译；不发送视频、音频或字幕时间轴。翻译会消耗站主的 API 额度。';
export async function translateInBatches(cues,target,{signal,onBatch=()=>{}}={}){
 const eligible=cues.flatMap((c,i)=>c.text.trim()&&!c.en.trim()?[{i,text:c.text.trim()}]:[]);
 if(eligible.some(x=>x.text.length>600))throw new Error('有单条字幕超过 600 字。请先拆成较短的字幕，再自动翻译。');
 if(eligible.length>1500||eligible.reduce((n,x)=>n+x.text.length,0)>60000)throw new Error('这次字幕量较大，建议分段导入 SRT 再翻译。每次最多 1,500 条或 60,000 字。');
 let completed=0, batch=[],len=0;
 async function flush(){
  if(!batch.length)return;
  signal?.throwIfAborted();
  const response=await fetch('/api/subtitle-translate',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({target,texts:batch.map(x=>x.text)}),signal});
  const data=await response.json().catch(()=>({}));
  if(!response.ok||!Array.isArray(data.translations)||data.translations.length!==batch.length||data.translations.some(x=>typeof x!=='string'||!x.trim()))throw new Error(data.error||'翻译暂不可用。');
  const results=batch.map((v,i)=>({i:v.i,en:data.translations[i].trim()}));completed+=results.length;
  onBatch(results,completed,eligible.length);batch=[];len=0;
 }
 for(const v of eligible){
  if(batch.length>=25||len+v.text.length>4000)await flush();
  batch.push(v);len+=v.text.length;
 }
 await flush();
 return completed;
}
