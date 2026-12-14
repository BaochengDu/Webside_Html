const rate='site_fixed_v1';
const tools={audio:'/api/subtitle-baidu',translation:'/api/subtitle-translate'};
function path(kind,op,style){
 if(!Object.hasOwn(tools,kind))throw new Error('不支持的字幕操作。');
 return tools[kind]+'?'+new URLSearchParams({billing:'precise',price:rate,op,...(style?{style}:{})});
}
async function message(kind,op,id,body,token,signal,style){
 const binary=body instanceof ArrayBuffer;
 const headers={'Content-Type':binary?'application/octet-stream':'application/json','X-Bowen-Request':id};
 if(token)headers['X-Bowen-Quote']=token;
 const timeout=AbortSignal.timeout(op==='run'?85000:15000);
 const result=await fetch(path(kind,op,style),{method:'POST',headers,body:binary?body:JSON.stringify(body),
  credentials:'same-origin',cache:'no-store',redirect:'error',signal:signal?AbortSignal.any([signal,timeout]):timeout});
 const data=await result.json().catch(()=>null);
 if(!result.ok||!data){
  const error=Error(data?.error||(result.status===401?'请先登录后获取价格。':'暂时无法确认云端任务状态。'));
  error.status=result.status;throw error;
 }
 return data;
}
export async function getSubtitleQuotes(kind,counts,signal,style){
 const quotes=[];let maximum=0n,units=null;
 for(const dims of counts){
  signal?.throwIfAborted();
  const id=crypto.randomUUID(),q=await message(kind,'quote',id,dims,'',signal,style);
  if(typeof q.quote_token!=='string'||!/^\d+$/.test(String(q.max_quanta))||!/^\d+$/.test(String(q.units_per_coin))||
    BigInt(q.units_per_coin)<1n||!Number.isFinite(Date.parse(q.expires_at))||Date.parse(q.expires_at)<=Date.now())
   throw Error('无法确认云端价格，未上传。');
  if(units!==null&&units!==BigInt(q.units_per_coin))throw Error('计费单位发生变化，未上传。');
  units=BigInt(q.units_per_coin);maximum+=BigInt(q.max_quanta);quotes.push({id,token:q.quote_token,expires:Date.parse(q.expires_at)});
 }
 if(!quotes.length)throw Error('没有可以获取价格的内容。');
 const display=quanta=>{
  const round=(quanta*10000n+units-1n)/units;
  const fraction=(round%10000n).toString().padStart(4,'0').replace(/0+$/,'');
  return (round/10000n).toString()+(fraction?'.'+fraction:'')+' 潼币';
 };
 // The caller is responsible for explicit confirmation. Each quote may run at
 // most once in this UI; never synthesize a new job ID following an uncertain result.
 const sent=new Set();
 return {maximum:display(maximum),async run(index,payload){
  if(!Number.isInteger(index)||!quotes[index]||sent.has(index))throw Error('无法重复提交这段任务。');
  signal?.throwIfAborted();
  const {id,token,expires}=quotes[index];
  if(expires<=Date.now())throw Error('有一项价格已失效；后续内容没有发送。');
  sent.add(index);
  try{return await message(kind,'run',id,payload,token,signal,style);}
  catch(error){
   if([400,401,403,402,413,429].includes(error.status))throw error;
   let receipt;
   try{receipt=await message(kind,'status',id,{},token,undefined,style);}catch{}
   if(Array.isArray(receipt?.[kind==='audio'?'cues':'translations']))return receipt;
   if(['released','not_launched'].includes(receipt?.settlement_state))throw error;
   const uncertain=Error(receipt?.settlement_state==='paid_result_expired'?
    '这段任务已结算，结果超出可重取期限。未重复提交。':'原任务状态还未确认。为避免重复扣费，请不要重新提交。');
   uncertain.unresolved=true;throw uncertain;
  }
 }};
}
export async function assistantAudioAvailable(){
 try{
  const r=await fetch(path('audio','quote'),{cache:'no-store',signal:AbortSignal.timeout(6000)});
  return r.ok&&(await r.json()).available===true;
 }catch{return false;}
}
