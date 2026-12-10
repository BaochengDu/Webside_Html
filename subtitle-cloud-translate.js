import {translationCents} from './credit-prices.mjs';
export function translationBatches(texts){
 const batches=[];let batch=[],len=0;
 for(const x of texts){
  if(batch.length>=25||len+x.text.length>4000){batches.push(batch);batch=[];len=0;}
  batch.push(x);len+=x.text.length;
 }
 if(batch.length)batches.push(batch);
 return batches;
}
export const quoteTranslation=texts=>translationBatches(texts.map(text=>({text:text.trim()}))).reduce((n,b)=>n+translationCents(b.map(x=>x.text)),0);
export async function translateInBatches(cues,target,{signal,onBatch=()=>{}}={}){
 const eligible=cues.flatMap((c,i)=>c.text.trim()&&!c.en.trim()?[{i,text:c.text.trim()}]:[]);
 if(eligible.some(x=>x.text.length>600))throw new Error('有单条字幕超过 600 字。请先拆成较短的字幕，再自动翻译。');
 if(eligible.length>1500||eligible.reduce((n,x)=>n+x.text.length,0)>60000)throw new Error('这次字幕量较大，建议分段导入 SRT 再翻译。每次最多 1,500 条或 60,000 字。');
 let completed=0;
 for(const batch of translationBatches(eligible)){
  signal?.throwIfAborted();
  const response=await fetch('/api/subtitle-translate',{method:'POST',headers:{'Content-Type':'application/json','X-Bowen-Request':crypto.randomUUID()},body:JSON.stringify({target,texts:batch.map(x=>x.text)}),signal});
  const data=await response.json().catch(()=>({}));
  if(!response.ok||!Array.isArray(data.translations)||data.translations.length!==batch.length||data.translations.some(x=>typeof x!=='string'||!x.trim()))throw new Error(data.error||'翻译暂不可用。');
  const results=batch.map((v,i)=>({i:v.i,en:data.translations[i].trim()}));completed+=results.length;
  onBatch(results,completed,eligible.length);
 }
 return completed;
}
