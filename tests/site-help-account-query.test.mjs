import test from 'node:test';
import assert from 'node:assert/strict';
import {createHelp} from '../api/site-help.mjs';
import {parseAccountQuery} from '../api/_private/help-account-query.mjs';

const utc=Date.parse('2026-12-15T18:30:00Z'); // 12/16 in Beijing
const actor='aaaaaaaa-1111-1111-1111-111111111111',id='bbbbbbbb-2222-2222-2222-222222222222';
const env={BOWEN_SUPABASE_URL:'https://example.supabase.co',BOWEN_SUPABASE_ANON_KEY:'public-test-token'};
const post=(question,history=[])=>({method:'POST',headers:{'content-type':'application/json',host:'duyuetong.com',origin:'https://duyuetong.com',cookie:'__Host-bowen-cloud=own.test.jwt'},body:{question,history}});
const simulated=(pairs)=>{
 const seen=[];
 const net=async(url,info)=>{
  seen.push([url,info.body]);const pathname=new URL(url).pathname;
  if(pathname.startsWith('/auth/')||pathname.startsWith('/rest/'))
   assert.equal(info.headers.Authorization,'Bearer own.test.jwt');
  assert.ok(pairs.length,'unexpected request '+pathname);
  const [expected,value,check]=pairs.shift();
  assert.equal(pathname,expected);check?.(info);
  return new Response(JSON.stringify(value),{status:200});
 };
 const run=async(req)=>{
  const out={headers:{},setHeader(k,v){this.headers[k]=v;},status(n){this.code=n;return this;},json(d){this.raw=d;return this;}};
  await createHelp({env,upstream:net,now:()=>utc})(req,out);
  return out;
 };
 return {run,seen};
};
const auth=['/auth/v1/user',{id:actor,email_confirmed_at:'2026-01-01'}];

test('wallet uses own token, exact units, valid labels, time/date, and no model',async()=>{
 const {run,seen}=simulated([auth,['/rest/v1/rpc/bowen_account',{balance_quanta:'36180000000000',wallet_history:[
  {created_at:'2026-12-15T16:02:00Z',delta_quanta:'-7200000000000',kind:'travel_share_save'},
  {created_at:'2026-12-14T16:02:00Z',delta_quanta:'36000000000000',kind:'referral_share_proof'}
 ]},info=>assert.deepEqual(JSON.parse(info.body),{})]]);
 const out=await run(post('查今天的潼币流水'));
 assert.equal(out.code,200);assert.equal(out.headers['Cache-Control'],'private, no-store');
 assert.match(out.raw.answer,/2026-12-16.*北京时间/);
 assert.match(out.raw.answer,/余额：1.005/);
 assert.match(out.raw.answer,/00:02 好友保存分享行程 -0.2/);
 assert.doesNotMatch(out.raw.answer,/截图/);
 assert.equal(seen.length,2);
});

test('travel lists my trips then gets only matching accessible trip; time sorted',async()=>{
 const rpcs='/rest/v1/rpc/bowen_travel_op';
 const {run,seen}=simulated([auth,[rpcs,{status:'ok',items:[
 {id,title:'北京',start:'2026-12-15',end:'2026-12-17'},
 {id:actor,title:'旧行程',start:'2026-12-12',end:'2026-12-13'}
 ]},info=>assert.deepEqual(JSON.parse(info.body),{op:'list',p:{}})],[rpcs,{status:'ok',id,title:'北京行程',events:[
  {day:'2026-12-17',at:'17:00',place:'公园',note:'带水'},
  {day:'2026-12-16',at:'07:30',place:'不可显示'},
  {day:'2026-12-17',at:'08:30:00',place:'博物馆'}
 ]},info=>assert.deepEqual(JSON.parse(info.body),{op:'get',p:{id}})]]);
 const out=await run(post('帮我看看明天的行程'));
 assert.match(out.raw.answer,/2026-12-17/);
 assert.match(out.raw.answer,/08:30 博物馆.*\n17:00 公园.*带水/);
 assert.doesNotMatch(out.raw.answer,/不可显示/);
 assert.equal(seen.length,3);
});

test('logged out, third party and unlisted origin do not call upstream',async()=>{
 const {run,seen}=simulated([]);
 assert.match((await run({...post('查我的潼币流水'),headers:{...post('').headers,cookie:''}})).raw.answer,/请先登录/);
 assert.match((await run(post('帮我查一下对方的潼币流水'))).raw.answer,/只能查询/);
 const wrong=post('我明天有什么旅行行程');
 wrong.headers.host='evil.example';wrong.headers.origin='https://evil.example';
 assert.match((await run(wrong)).raw.answer,/请先登录/);
 assert.equal(seen.length,0);
});

test('handles specific days, asks for missing date, avoids editing, and distinguishes no trips from failure',async()=>{
 assert.equal(parseAccountQuery({question:'查我 2026-02-30 的行程'},utc).reply.includes('哪一天'),true);
 assert.equal(parseAccountQuery({question:'查我 2026-12-30 的行程'},utc).day,'2026-12-30');
 assert.equal(parseAccountQuery({question:'明日行程'},utc).day,'2026-12-17');
 assert.equal(parseAccountQuery({question:'把明天的行程改成休息'},utc),null);
 assert.equal(parseAccountQuery({question:'看我的行程'},utc).reply.includes('哪一天'),true);
 const {run}=simulated([auth,['/rest/v1/rpc/bowen_travel_op',{status:'ok',items:[]}]]);
 assert.match((await run(post('明天',[{role:'assistant',content:parseAccountQuery({question:'看我的行程'},utc).reply}]))).raw.answer,/没找到/);
});

test('returns all reward paths without model or wallet reads',async()=>{
 const {run,seen}=simulated([]);
 let a=(await run(post('怎么获取潼币？'))).raw.answer;
 for(const phrase of ['每日签到','截图','有效访问','主动','新人奖励','充值'])assert.match(a,new RegExp(phrase));
 a=(await run(post('分享行程怎么领潼币奖励？'))).raw.answer;
 assert.match(a,/首次保存成功/);assert.match(a,/0.2/);
 assert.equal(seen.length,0);
});

test('does not forward prior private results to the language model',async()=>{
 const prevEnv=env.SITE_HELP_DEEPSEEK_ENABLED;
 try{
 env.SITE_HELP_DEEPSEEK_ENABLED='1';env.SITE_HELP_DEEPSEEK_KEY='fixture-model-key';
 const req=post('网页版 PDF工具有什么？',[{role:'assistant',content:'用户正在引用这条消息：【本人查询】PRIVATE_FIXTURE'}]);
 const out={setHeader(){},status(n){this.code=n;return this;},json(x){this.raw=x;}};
 await createHelp({env,now:()=>utc,upstream:async(url,info)=>{
  assert.equal(url,'https://api.deepseek.com/chat/completions');
  assert.doesNotMatch(info.body,/PRIVATE_FIXTURE/);
  return Response.json({choices:[{finish_reason:'stop',message:{content:'这里可以做本地预览。'}}]});
 }})(req,out);
 assert.equal(out.code,200);assert.equal(out.raw.answer,'这里可以做本地预览。');
 }finally{if(prevEnv===undefined)delete env.SITE_HELP_DEEPSEEK_ENABLED;else env.SITE_HELP_DEEPSEEK_ENABLED=prevEnv;delete env.SITE_HELP_DEEPSEEK_KEY;}
});

test('web transit sends natural-language lookups to authenticated endpoint instead of generic buttons',async()=>{
 const {readFileSync}=await import('node:fs');
 const {suggestChoices}=await import('../site-help-actions.js');
 const registry=JSON.parse(readFileSync('tool-actions.json','utf8')).tools;
 assert.equal(suggestChoices(registry,'帮我看看明天的行程'),null);
 assert.equal(suggestChoices(registry,'查看我的旅行行程'),null);
 assert.equal(suggestChoices(registry,'打开旅行行程').action.url,'/travel.html');
 assert.match(suggestChoices(registry,'帮我修改明天的旅行行程').action.url,/assist=edit/);
});
