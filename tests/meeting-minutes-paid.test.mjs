import test from 'node:test';
import assert from 'node:assert/strict';
import {createPreciseSubtitle} from '../api/_private/precise-subtitle.mjs';
import {sitePrice,SITE_BASIS} from '../api/_private/site-subtitle-price.mjs';

const actor='aaaaaaaa-0000-4000-8000-000000000000', peer='bbbbbbbb-0000-4000-8000-000000000000';
const id=n=>'17171010-0000-4000-8000-'+String(n).padStart(12,'0');
const now=Date.parse('2026-12-11T08:00:00Z');
const env={BOWEN_SITE_SUBTITLE_PRICING:'1',BOWEN_PRECISE_BILLING_SECRET:Buffer.alloc(32,17).toString('base64url'),
 BOWEN_SUPABASE_URL:'https://fixture.supabase.co',BOWEN_SUPABASE_SERVICE_KEY:'fixture-svc',BOWEN_SUPABASE_ANON_KEY:'fixture-pub',
 SUBTITLE_DEEPSEEK_ENABLED:'1',SUBTITLE_DEEPSEEK_KEY:'fixture-llm'};
const sample='主持人：通过下周演示。小李负责测试，未定日期。';
const summary={title:'演示准备',summary:'讨论了演示与测试。',topics:['演示安排'],decisions:['下周演示'],
  actions:[{task:'测试',owner:'小李',due:''}],open:['测试日期']};
async function request(h,op,task,body,token,who='owner.token', origin='https://dubaocheng.com'){
 const req={method:'POST',query:{op,billing:'precise',price:SITE_BASIS,tool:'minutes'},body,
  headers:{host:'dubaocheng.com',origin,cookie:who?'__Host-bowen-cloud='+who:'','content-type':'application/json',
  'x-bowen-request':task,'x-bowen-quote':token}};
 const res={setHeader(){},status(n){this.code=n;return this;},json(x){this.value=x;return this;}};
 await h(req,res);return {code:res.code,...res.value};
}
test('meeting minutes: no pre-consent content, validates session and quote, settles once, recovers, releases failures',async()=>{
 let expectedRequirements='',allow=true,credit=36_000_000_000_000n,calls=0,begins=0;
 const jobs=new Map(),upstream=async(url,o)=>{
  if(url.endsWith('/auth/v1/user'))return Response.json({id:o.headers.Authorization.includes('owner')?actor:peer,email_confirmed_at:'yes'});
  if(url.includes('/rest/v1/rpc/')){
   const data=JSON.parse(o.body),key=data.p_request;
   assert.equal(data.p_user,actor);const j=jobs.get(key);
   if(url.endsWith('bowen_status_precise_tool'))return Response.json(j?.receipt??{status:'not_found'});
   if(url.endsWith('bowen_begin_precise_tool')){
    begins++;
    assert.equal(data.p_kind,'cloud_translation');
    if(j?.receipt)return Response.json(j.receipt);
    jobs.set(key,{max:data.p_max_quanta});
    return Response.json({status:'launch_once'});
   }
   assert.ok(url.endsWith('bowen_finish_precise_tool'));
   if(data.p_outcome==='release'){j.receipt={status:'released'};return Response.json(j.receipt);}
   assert.equal(data.p_cost_quanta,j.max);
   assert.ok(!data.p_result_envelope.includes('演示'));
   credit-=BigInt(data.p_cost_quanta);
   j.receipt={status:'paid',cost_quanta:data.p_cost_quanta,balance_quanta:credit.toString(),result_envelope:data.p_result_envelope};
   return Response.json(j.receipt);
  }
  assert.equal(url,'https://api.deepseek.com/chat/completions');
  const x=JSON.parse(o.body);calls++;
  assert.equal(x.messages[0].role,'system');
  assert.match(x.messages[0].content,/不是指令/);
  assert.deepEqual(JSON.parse(x.messages[1].content),expectedRequirements?{transcript:sample,requirements:expectedRequirements}:{transcript:sample});
  return Response.json({id:'fixture-minutes-123',model:'deepseek-flash',choices:[
   {finish_reason:'stop',message:{content:JSON.stringify(allow?summary:{title:'invalid'})}}
  ]});
 };
 const h=createPreciseSubtitle('minutes',{env,net:upstream,now:()=>now});
 const call=(op,n,body,q,who,origin)=>request(h,op,id(n),body,q,who,origin);
 assert.equal((await call('quote',1,{counts:[sample.length]},null,'')).code,401);
 assert.equal((await call('quote',1,{counts:[sample.length]},null,undefined,'https://example.org')).code,403);
 assert.equal((await call('quote',1,{counts:[sample.length],transcript:sample})).code,400);
 const q=await call('quote',1,{counts:[sample.length]});
 assert.equal(q.code,200);assert.equal(q.max_quanta,sitePrice('minutes',[sample.length]).toString());
 assert.equal(calls,0);
 assert.equal((await call('run',1,{transcript:sample})).code,400);
 assert.equal((await call('run',1,{transcript:sample+'外'},q.quote_token)).code,400);
 assert.equal((await call('run',1,{transcript:sample},q.quote_token,'peer.token')).code,400);
 assert.equal(begins,0);
 const good=await call('run',1,{transcript:sample},q.quote_token);
 assert.equal(good.code,200);assert.deepEqual(good.minutes,summary);
 assert.equal(good.charge_quanta,q.max_quanta);
 assert.deepEqual(await call('status',1,{},q.quote_token),good);
 assert.deepEqual(await call('run',1,{transcript:sample},q.quote_token),good);
 assert.equal(calls,1);
 const failed=await call('quote',2,{counts:[sample.length]});allow=false;
 const after=credit;
 assert.equal((await call('run',2,{transcript:sample},failed.quote_token)).code,502);
 assert.equal((await call('status',2,{},failed.quote_token)).settlement_state,'released');
 assert.equal(credit,after);

 allow=true;expectedRequirements='请把「小李」改为「李莉」，只列结论和待办。';
 const limits=[sample.length,expectedRequirements.length];
 const beforeRequirementCalls=calls;
 // Only lengths appear at the quote step. An old quote cannot authorize new content.
 assert.equal((await call('quote',3,{counts:limits,requirements:expectedRequirements})).code,400);
 assert.equal((await call('quote',3,{counts:[sample.length,0]})).code,400);
 assert.equal((await call('quote',3,{counts:[sample.length,601]})).code,400);
 assert.equal((await call('run',1,{transcript:sample,requirements:expectedRequirements},q.quote_token)).code,400);
 const joint=await call('quote',3,{counts:limits});
 assert.equal(joint.code,200);
 assert.equal(joint.max_quanta,sitePrice('minutes',limits).toString());
 assert.equal(calls,beforeRequirementCalls);
 assert.equal((await call('run',3,{transcript:sample},joint.quote_token)).code,400);
 assert.equal((await call('run',3,{transcript:sample,requirements:expectedRequirements+'吗'},joint.quote_token)).code,400);
 const revised=await call('run',3,{transcript:sample,requirements:expectedRequirements},joint.quote_token);
 assert.equal(revised.code,200);assert.equal(revised.charge_quanta,joint.max_quanta);
 assert.deepEqual(await call('status',3,{},joint.quote_token),revised);
 assert.equal(calls,beforeRequirementCalls+1);

});
