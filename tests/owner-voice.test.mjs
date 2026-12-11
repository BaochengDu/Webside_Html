import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createOwnerVoice} from '../api/_private/owner-voice.mjs';
const env={BOWEN_SUPABASE_URL:'https://fake.supabase.co',BOWEN_SUPABASE_ANON_KEY:'public'};
const actor='ab2ccdef-1122-3344-8899-001122334455';
const h={host:'duyuetong.com',origin:'https://duyuetong.com',cookie:'__Host-bowen-cloud=fixture.jwt','x-bowen-voice-test':'1','content-type':'application/json','sec-fetch-site':'same-origin'};
const reply=(a,status=200)=>new Response(JSON.stringify(a),{status});
function setup(account={username:'bowen',role:'owner'}){
 let calls=0,rendered=0;const now=()=>100000;
 const net=async(url,opts)=>{
  calls++;
  assert.equal(opts.headers.Authorization,'Bearer fixture.jwt');
  if(url.endsWith('/auth/v1/user'))return reply({id:actor,email_confirmed_at:'2025-01-01T00:00:00Z'});
  const q=new URL(url);assert.equal(q.pathname,'/rest/v1/profiles'); assert.equal(q.searchParams.get('id'),'eq.'+actor);
  return reply([account]);
 };
 const handle=createOwnerVoice({env,net,now,render:async()=>{rendered++;return Buffer.alloc(1600);}});
 async function run({method='GET',headers=h,body}={}){
  const out={headers:{},statusCode:0,data:null};
  const res={setHeader(k,v){out.headers[k]=v;},status(s){out.statusCode=s;return this;},json(x){out.data=x;},send(x){out.data=x;}};
  await handle({method,headers,body},res);return out;
 }
 return {run,count:()=>[calls,rendered]};
}
test('only canonical owner session can check status',async()=>{
 const a=setup(),r=await a.run();
 assert.equal(r.statusCode,200);assert.equal(r.data.enabled,true);
 assert.equal(r.headers['Cache-Control'],'private, no-store');assert.deepEqual(a.count(),[2,0]);
});
test('unauthenticated and alternate host bypass are denied without inference',async()=>{
 const a=setup();
 assert.equal((await a.run({headers:{...h,cookie:''}})).statusCode,401);
 assert.equal((await a.run({headers:{...h,host:'attacker.invalid'}})).statusCode,403);
 assert.equal((await a.run({headers:{...h,'sec-fetch-site':'cross-site'}})).statusCode,403);
 assert.deepEqual(a.count(),[0,0]);
});
test('other accounts, similar nicknames and other roles cannot synthesize',async()=>{
 for(const x of [{username:'tongtong',role:'user',nickname:'bowen'},{username:'bowen',role:'admin'},{username:'bowen2',role:'owner'}]){
  const a=setup(x);assert.equal((await a.run({method:'POST'})).statusCode,403);assert.deepEqual(a.count(),[2,0]);
 }
});
test('voice generation POST must be same origin and exact private audio input',async()=>{
 const a=setup();
 assert.equal((await a.run({method:'POST',headers:{...h,origin:'https://dubaocheng.com'}})).statusCode,403);
 const wrong=Buffer.alloc(698480).toString('base64');
 assert.equal((await a.run({method:'POST',body:{text:'晚上好',reference:wrong}})).statusCode,400);
 assert.equal((await a.run({method:'POST',body:{text:'阿'.repeat(53),reference:wrong}})).statusCode,400);
 assert.deepEqual(a.count(),[4,0]);
});
test('valid private sample authorizes sound once; concurrent/recent request throttled', {skip:!process.env.BOWEN_TEST_PRIVATE_WAV},async()=>{
 const a=setup(),reference=fs.readFileSync(process.env.BOWEN_TEST_PRIVATE_WAV).toString('base64');
 const req={method:'POST',body:{text:'试音',reference}};
 const r=await a.run(req);assert.equal(r.statusCode,200);assert.equal(r.headers['Content-Type'],'audio/wav');
 assert.equal((await a.run(req)).statusCode,429);assert.deepEqual(a.count(),[4,1]);
});
