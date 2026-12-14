import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import {createCloudSession} from '../api/cloud-session.mjs';
import {cookieName} from '../api/_private/credits.mjs';
const {PGlite}=await import(process.env.PGLITE_MODULE||'@electric-sql/pglite');
const db=await PGlite.create();
const ds=await fs.readFile(process.env.TRAVEL_GEN_SQL||'supabase/migrations/20261214144000_travel_generation_wallet.sql','utf8');
const uuid=(i)=>String(i).padStart(8,'0')+'-1111-4111-8111-111111111111';
const users=Object.fromEntries(Array.from({length:10},(_,i)=>['test'+i+'.jwt',uuid(i+1)]));
const env={BOWEN_SUPABASE_URL:'https://test.supabase.co',BOWEN_SUPABASE_ANON_KEY:'anon-key',BOWEN_SUPABASE_SERVICE_KEY:'fake-service-key',
 BOWEN_TRAVEL_GENERATION_ENABLED:'1',SITE_HELP_DEEPSEEK_ENABLED:'1',SITE_HELP_DEEPSEEK_KEY:'mock-key',
 BOWEN_TRAVEL_GENERATION_SECRET:'0123456789abcdef'.repeat(4)};
const q=async(sql,args=[])=>db.query(sql,args);
const scalar=async(sql,args=[])=>Object.values((await q(sql,args)).rows[0]||{})[0];
const balance=async(id)=>Number(await scalar('select balance from bowen_private.credit_accounts where user_id=$1',[id]));
const deductions=async(id)=>Number(await scalar("select count(*) from bowen_private.credit_events where user_id=$1 and kind='travel_generation'",[id]));
const jobs=async(id)=>Number(await scalar("select count(*) from bowen_private.travel_generation_jobs where user_id=$1",[id]));
let nNet=0,nGen=0,now=Date.now(),badReply=false,losingFinish=false,drainActor='',expireActor='',pause=null,started=null;
const sample={title:'深圳两日建议',events:[
 {day:'2026-12-15',at:'09:00',place:'南头古城',note:'建议先核对开放安排',destination_index:0},
 {day:'2026-12-16',at:'10:00',place:'市区 & 步行路线',note:'预留休息时间',destination_index:0}
]};
const net=async(url,opt)=>{
 nNet++;
 if(url==='https://test.supabase.co/auth/v1/user'){
  const key=opt.headers.Authorization.slice('Bearer '.length),id=users[key];
  return id?Response.json({id,email_confirmed_at:'2026-12-12T00:00:00Z'}):new Response(null,{status:401});
 }
 if(url==='https://api.deepseek.com/chat/completions'){
  nGen++;assert.equal(opt.headers.Authorization,'Bearer mock-key');assert.equal(opt.redirect,'error');
  const envelope=JSON.parse(opt.body),input=JSON.parse(envelope.messages[1].content);
  assert.deepEqual(Object.keys(input).sort(),['destinations','end','preferences','start']);
  assert(!('tools' in envelope));assert(!('user' in envelope));
  if(paused()){started();await pause;pause=null;started=null;}
  if(drainActor){await q('update bowen_private.credit_accounts set balance=0 where user_id=$1',[drainActor]);drainActor='';}
  if(expireActor){await q("update bowen_private.travel_generation_jobs set deadline=clock_timestamp()-interval '1 second' where user_id=$1",[expireActor]);expireActor='';}
  return Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify(badReply?{...sample,message:'unexpected'}:sample)}}]});
 }
 assert(url.startsWith('https://test.supabase.co/rest/v1/rpc/bowen_travel_generation_'));
 assert.equal(opt.redirect,'error');assert.equal(opt.cache,'no-store');assert.equal(opt.headers.apikey,'fake-service-key');
 const body=JSON.parse(opt.body),finish=url.endsWith('_finish');
 const args=finish?['p_user','p_request','p_hash','p_lease','p_outcome','p_expected','p_sealed_draft']:
   ['p_user','p_request','p_hash','p_days','p_destinations','p_preferences','p_expected','p_quote_until'];
 const name=finish?'finish':'begin';
 const rpc=await scalar('select public.bowen_travel_generation_'+name+'('+args.map((_,i)=>'$'+(i+1)).join(',')+')',args.map(k=>body[k]));
 if(finish&&losingFinish){losingFinish=false;return new Response(null,{status:503});}
 return Response.json(rpc);
};
const paused=()=>!!pause&&!!started;
const handler=createCloudSession({env,net,now:()=>now});
const headers={host:'duyuetong.com',origin:'https://duyuetong.com','content-type':'application/json'};
async function api(handle,action,args,token='test0.jwt',extra={}){
 const res={headers:{},setHeader(k,v){this.headers[k]=v;},status(n){this.code=n;return this;},json(v){this.body=v;return this;},end(){return this;}};
 await handle({method:'PUT',headers:{...headers,...(token?{cookie:cookieName+'='+token}:{}),...extra},body:{action,args}},res);
 return res;
}
const input={destinations:['深圳'],start:'2026-12-15',end:'2026-12-16',map_provider:'apple'};
const quote=(t='test0.jwt',v=input)=>api(handler,'travel_generate_quote',v,t);
const gen=(token,t='test0.jwt',confirm=true)=>api(handler,'travel_generate',{token,confirm},t);
try{
 await db.exec(
  "create role anon;create role authenticated;create role service_role;create schema auth;create schema bowen_private;"+
  "create table auth.users(id uuid primary key,email_confirmed_at timestamptz,banned_until timestamptz);"+
  "create table public.profiles(id uuid primary key,username text);"+
  "create table bowen_private.credit_accounts(user_id uuid primary key,balance bigint check(balance>=0));"+
  "create table bowen_private.credit_events(user_id uuid,delta bigint,kind text,actor uuid,note text,constraint credit_events_kind_check check(kind in ('welcome','transfer_in')));"
 );
 await db.exec(await fs.readFile('supabase/migrations/20261214142000_pdf_word_wallet.sql','utf8'));
 await db.exec(ds);
 for(const [i,id] of Object.values(users).entries()){
  await q('insert into auth.users values($1,now(),null)',[id]);
  await q('insert into public.profiles values($1,$2)',[id,'tester_'+i]);
  await q('insert into bowen_private.credit_accounts values($1,$2)',[id,i===6?0:200]);
 }
 assert.equal(await scalar("select has_function_privilege('authenticated','public.bowen_travel_generation_begin(uuid,uuid,text,integer,integer,integer,integer,timestamptz)','execute')"),false);
 assert.equal(await scalar("select has_function_privilege('anon','public.bowen_travel_generation_finish(uuid,uuid,text,uuid,text,integer,text)','execute')"),false);
 assert.equal(await scalar("select has_function_privilege('service_role','public.bowen_travel_generation_finish(uuid,uuid,text,uuid,text,integer,text)','execute')"),true);
 const disabled=createCloudSession({env:{...env,BOWEN_TRAVEL_GENERATION_ENABLED:'0'},net});
 assert.deepEqual((await api(disabled,'travel_generate_quote',input)).body,{status:'disabled'});
 assert.equal(nNet,0);
 assert.equal((await api(handler,'travel_generate_quote',input,'test0.jwt',{origin:'https://other.example'})).code,403);
 assert.equal((await quote('')).code,401);assert.equal(nNet,0);
 assert.equal((await quote('test0.jwt',{...input,preferences:'联系 13800138000'})).code,400);
 assert.equal((await quote('test0.jwt',{...input,end:'2026-02-30'})).code,400);
 const max=await quote('test0.jwt',{...input,end:'2026-12-28',destinations:['深圳','东京','巴黎','纽约'],preferences:'步'.repeat(300)});
 assert.equal(max.body.price_cents,130);
 const r=await quote();assert.deepEqual(Object.keys(r.body).sort(),['expires_at','price_cents','status','token']);assert.equal(r.body.price_cents,10);
 const token=r.body.token;
 assert.equal(nGen,0);assert.equal(await jobs(uuid(1)),0);assert.equal(await balance(uuid(1)),200);
 assert.equal((await gen(token,'test0.jwt',false)).code,400);
 assert.equal((await gen(token,'test1.jwt')).code,400);
 assert.equal((await gen((token[0]==='a'?'b':'a')+token.slice(1))).code,400);
 assert.equal(nGen,0);
 let release, signal;
 pause=new Promise(r=>{release=r;});const inflight=new Promise(r=>{signal=r;});started=signal;
 const p=gen(token);await inflight;
 assert.equal(await balance(uuid(1)),200);
 assert.deepEqual((await gen(token)).body,{status:'pending'});
 assert.equal(nGen,1); release();
 let result=await p; assert.equal(result.body.status,'generated');assert.equal(result.body.replayed,false);
 assert.equal(result.body.price_cents,10);assert.equal(await balance(uuid(1)),190);assert.equal(await deductions(uuid(1)),1);
 for(const e of result.body.draft.events){assert.equal(new URL(e.map).hostname,'maps.apple.com');assert.equal(new URL(e.map).searchParams.get('query'),e.query);}
 const sealed=await scalar('select sealed_draft from bowen_private.travel_generation_jobs where user_id=$1',[uuid(1)]);
 assert(!sealed.includes('深圳'));
 result=await gen(token); assert.equal(result.body.replayed,true);assert.equal(nGen,1);assert.equal(await deductions(uuid(1)),1);
 await q("update bowen_private.travel_generation_jobs set closed_at=clock_timestamp()-interval '25 hours' where user_id=$1",[uuid(1)]);
 assert.equal(await scalar('select public.bowen_travel_generation_prune()'),1);
 assert.deepEqual((await gen(token)).body,{status:'expired'});assert.equal(nGen,1);
 badReply=true;const invalid=(await quote('test1.jwt')).body.token;
 assert.deepEqual((await gen(invalid,'test1.jwt')).body,{status:'failed'});
 assert.deepEqual((await gen(invalid,'test1.jwt')).body,{status:'failed'});
 assert.equal(await deductions(uuid(2)),0);assert.equal(await balance(uuid(2)),200);badReply=false;
 losingFinish=true;const unknown=(await quote('test2.jwt')).body.token;
 assert.deepEqual((await gen(unknown,'test2.jwt')).body,{status:'pending'});
 assert.equal(await balance(uuid(3)),190);assert.equal(await deductions(uuid(3)),1);
 assert.equal((await gen(unknown,'test2.jwt')).body.replayed,true);assert.equal(await deductions(uuid(3)),1);
 drainActor=uuid(4);const drain=(await quote('test3.jwt')).body.token;
 assert.deepEqual((await gen(drain,'test3.jwt')).body,{status:'insufficient'});
 assert.equal(await deductions(uuid(4)),0);
 expireActor=uuid(5);const deadline=(await quote('test4.jwt')).body.token;
 assert.deepEqual((await gen(deadline,'test4.jwt')).body,{status:'failed'});
 assert.equal(await deductions(uuid(5)),0);assert.equal(await balance(uuid(5)),200);
 now=Date.now()-11*60_000;
 const expired=(await quote('test5.jwt')).body.token;
 now=Date.now();
 const beforeCalls=nGen;
 assert.deepEqual((await gen(expired,'test5.jwt')).body,{status:'expired'});
 const poor=(await quote('test6.jwt')).body.token;
 assert.deepEqual((await gen(poor,'test6.jwt')).body,{status:'insufficient'});
 assert.equal(nGen,beforeCalls);assert.equal(await jobs(uuid(7)),0);
 for(let i=0;i<4;i++){
  const t=(await quote('test7.jwt')).body.token;
  assert.equal((await gen(t,'test7.jwt')).body.status,'generated');
 }
 const capped=(await quote('test7.jwt')).body.token;
 assert.deepEqual((await gen(capped,'test7.jwt')).body,{status:'limited'});
 assert.equal(await deductions(uuid(8)),4);
 assert.equal((await quote('test8.jwt')).headers['Cache-Control'],'private, no-store');
 assert.equal(await scalar("select to_regclass('bowen_private.travel_trips') is null"),true);
 await db.exec('set role service_role');
 const pdfReceipt=await q('select public.bowen_pdf_word_charge($1,$2,1,false,false,20) as outcome',[uuid(1),uuid(91)]);
 assert.equal(pdfReceipt.rows[0].outcome.status,'paid');
 await db.exec('reset role');
 assert.equal(await deductions(uuid(1)),1);
 assert.equal(await balance(uuid(1)),170);
 console.log('travel draft HTTP + PGlite: confirmation, pure quote, server price, provider-only draft, replay, anonymous/no-origin, wallet races, lease expiry, faults and no auto-save passed');
}catch(e){console.error(e.stack,e.detail??'',e.where??'',e.query?.slice(0,200)??'');process.exitCode=1;}finally{await db.close();}
