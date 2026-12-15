import test from 'node:test';
import assert from 'node:assert/strict';
import {createHmac} from 'node:crypto';
import {createPreciseSubtitle} from '../api/_private/precise-subtitle.mjs';

const ACTOR='aaaaaaaa-0000-4000-8000-000000000000';
const id=n=>'10101010-0000-4000-8000-'+String(n).padStart(12,'0');
const secret=Buffer.alloc(32,17);
const hmac=(key,data)=>createHmac('sha256',key).update(data);
const env={BOWEN_SITE_SUBTITLE_PRICING:'1',BOWEN_PRECISE_BILLING_SECRET:secret.toString('base64url'),
 BOWEN_SUPABASE_URL:'https://fixture1.supabase.co',BOWEN_SUPABASE_SERVICE_KEY:'fake-svc',BOWEN_SUPABASE_ANON_KEY:'fake-anon',
 SUBTITLE_BAIDU_ENABLED:'1',SUBTITLE_BAIDU_QIANFAN_KEY:'fake-asr',
 SUBTITLE_DEEPSEEK_ENABLED:'1',SUBTITLE_DEEPSEEK_KEY:'fake-llm'};
const basis='site_fixed_v1';
// Exact legacy signed-quote wire shape so rollout compatibility stays covered.
function oldQuote(tool,requestId,dims,exact,expires,rate='site-fixed-v1'){
 const qkey=hmac(secret,'bowen/subtitle/v2/quote').digest();
 const boundRate=hmac(qkey,JSON.stringify([rate,basis])).digest('hex');
 const header=Buffer.from(JSON.stringify({v:1,basis,actor:ACTOR,requestId,tool,dims,rate,boundRate,max:exact,expires})).toString('base64url');
 return header+'.'+hmac(qkey,header).digest('base64url');
}
async function send(handler,op,request,body,bound,style){
 const req={method:'POST',query:{op,billing:'precise',price:basis,style},body,
  headers:{host:'dubaocheng.com',origin:'https://dubaocheng.com',cookie:'__Host-bowen-cloud=fixture.token',
   'content-type':Buffer.isBuffer(body)?'application/octet-stream':'application/json','x-bowen-request':request,
   'x-bowen-quote':bound}};
 const res={setHeader(){},status(code){this.code=code;return this},json(value){this.value=value;return this}};
 await handler(req,res);
 return [res.code,res.value];
}

test('new quotes use rounded ledger debits; valid already-signed quotes and paid replays retain their agreed charge',async()=>{
 let now=Date.parse('2026-12-11T03:00:00Z'),providers=0,balance=36_000_000_000_000n;
 const jobs=new Map();
 const net=async(url,options)=>{
  if(url.endsWith('/auth/v1/user'))return Response.json({id:ACTOR,email_confirmed_at:'yes'});
  if(url.includes('/rest/v1/rpc/')){
   const payload=JSON.parse(options.body),job=jobs.get(payload.p_request);
   assert.equal(payload.p_user,ACTOR);
   if(url.endsWith('/bowen_status_precise_tool'))return Response.json(job?.paid??{status:'not_found'});
   if(url.endsWith('/bowen_begin_precise_tool')){
    if(job?.paid)return Response.json(job.paid);
    if(!payload.p_allow_launch)return Response.json({status:'expired'});
    jobs.set(payload.p_request,{max:payload.p_max_quanta,rate:payload.p_rate_version});
    return Response.json({status:'launch_once'});
   }
   assert.ok(url.endsWith('/bowen_finish_precise_tool'));assert.equal(payload.p_outcome,'success');
   assert.equal(payload.p_cost_quanta,job.max);
   balance-=BigInt(payload.p_cost_quanta);
   job.paid={status:'paid',cost_quanta:payload.p_cost_quanta,balance_quanta:String(balance),result_envelope:payload.p_result_envelope};
   return Response.json(job.paid);
  }
  providers++;
  if(url==='https://api.deepseek.com/chat/completions')
   return Response.json({id:'stub-deepseek-id',model:'deepseek-flash',
    choices:[{finish_reason:'stop',message:{content:'{"translations":["Hello"]}'}}]});
  assert.ok(url.startsWith('https://aip.baidubce.com/'));
  return Response.json({error_code:0,detailed_result:[{begin_time:0,end_time:800,res:['你好'],corpus_no:'fixture-audio'}]});
 };
 const factory=tool=>createPreciseSubtitle(tool,{env,net,now:()=>now});
 const speech=factory('baidu'), translate=factory('translate');
 const pcm=Buffer.alloc(32000);
 const meta={target:'en',counts:[[1]]}, body={target:'en',texts:['好']};
 for(const [i,handler,payload,quoteMeta,expected,rate,style] of [
  [1,speech,pcm,{counts:[pcm.length]},'14400000000','site-fixed-v2'],
  [2,translate,body,meta,'7200000000','site-fixed-v3'],
  [3,translate,body,meta,'720000000000','site-workbench-translation-v3','workbench'],
 ]){
  const [quoteStatus,quote]=await send(handler,'quote',id(i),quoteMeta,undefined,style);
  assert.equal(quoteStatus,200);assert.equal(quote.rate_version,rate);assert.equal(quote.basis,basis);
  assert.equal(quote.estimate_quanta,expected);assert.equal(quote.max_quanta,expected);
  assert.equal(providers,i-1);assert.equal(jobs.size,i-1);
  const [paid,receipt]=await send(handler,'run',id(i),payload,quote.quote_token,style);
  assert.equal(paid,200);assert.equal(receipt.charge_quanta,expected);
  assert.equal(jobs.get(id(i)).rate,rate);
  const [replayed,replay]=await send(handler,'run',id(i),payload,quote.quote_token,style);
  assert.equal(replayed,200);assert.deepEqual(replay,receipt);assert.equal(providers,i);
 }
 const signed=oldQuote('translate',id(4),['en',[1]],'360000000',now+1000);
 const [legacyPaid,legacyReceipt]=await send(translate,'run',id(4),body,signed);
 assert.equal(legacyPaid,200);assert.equal(legacyReceipt.charge_quanta,'360000000');
 assert.equal(jobs.get(id(4)).rate,'site-fixed-v1');
 const rounded=oldQuote('translate',id(5),['en',[1]],'3600000000',now+1000,'site-fixed-v2');
 const [roundedPaid,roundedReceipt]=await send(translate,'run',id(5),body,rounded);
 assert.equal(roundedPaid,200);assert.equal(roundedReceipt.charge_quanta,'3600000000');
 now+=6000;
 const [recover,oldReceipt]=await send(translate,'status',id(4),{},signed);
 assert.equal(recover,200);assert.deepEqual(oldReceipt,legacyReceipt);
 const expired=oldQuote('translate',id(6),['en',[1]],'360000000',now-1000);
 assert.equal((await send(translate,'run',id(6),body,expired))[0],409);
 assert.equal(providers,5);
 assert.equal(balance,36_000_000_000_000n-14_400_000_000n-7_200_000_000n-720_000_000_000n-360_000_000n-3_600_000_000n);
});

test('cached standalone pages cannot charge without a fresh signed quote',async()=>{
 const {default:route}=await import('../api/subtitle-baidu.mjs');
 const res={setHeader(){},status(code){this.code=code;return this},json(value){this.value=value;return this}};
 await route({method:'POST',query:{__bowen_subtitle_translate:'1'},body:{target:'en',texts:['好']}},res);
 assert.equal(res.code,409);assert.match(res.value.error,/确认新价格/);
});
