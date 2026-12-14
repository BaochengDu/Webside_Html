import test from 'node:test';import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {handleReferral,referralSignupValid,referralSignupEnabled,referralScreenshotBody,referralPublic} from '../api/_private/referral-rewards.mjs';
import {signupCaptcha} from '../api/_private/signup-captcha.mjs';
const id='50000000-0000-4000-8000-000000000001';
const ref='7'.repeat(32);
const env={BOWEN_SUPABASE_URL:'https://example.supabase.co',BOWEN_SUPABASE_ANON_KEY:'anon',BOWEN_SUPABASE_SERVICE_KEY:'server-secret',BOWEN_REFERRAL_RELEASE:'1',BOWEN_SIGNUP_CAPTCHA:'1'};
const res=()=>({headers:{},setHeader(k,v){this.headers[k]=v;},status(code){this.code=code;return this;},json(body){this.body=body;return this;}});
const reply=(body,code=200)=>new Response(JSON.stringify(body),{status:code});
const handler=async(action,args,overrides={})=>{
 const events=[],r=res(),net=async(url,opts)=>{
  const path=new URL(url).pathname.split('/').at(-1);
  events.push({path,body:opts.body&&JSON.parse(opts.body),auth:opts.headers.Authorization,apikey:opts.headers.apikey});
  if(path==='user')return overrides.noUser?reply({},401):reply({id,email_confirmed_at:'now'});
  if(path==='bowen_referral_visit_enabled')return reply(true);
  if(path==='bowen_referral_verified_visit')return reply('awarded');
  if(path==='bowen_referral_preview')return reply({status:'ok',registration_enabled:true,private_field:'not observable'});
  if(path==='bowen_referral_link')return reply({status:'ok',token:ref,screenshot_enabled:true,screenshot_claimed:false,registration_enabled:true});
  if(path==='bowen_referral_proof')return reply(overrides.proofResult||'awarded');
  if(path==='bowen_referral_registration_status')return reply(overrides.receipt||{status:'awaiting_travel_save'});
  throw Error(path);
 };
 await handleReferral({req:overrides.req,res:r,env:{...env,...overrides.env},net,prior:overrides.prior===undefined?'valid.token':overrides.prior,
  body:{action,args},...('normalize' in overrides?{normalize:overrides.normalize}:{})});
 return {r,events};
};
test('private stable links, capability/preview privacy, fail-closed anonymous visits',async()=>{
 assert(referralPublic('referral_preview'));assert(!referralPublic('referral_link'));
 let {r,events}=await handler('referral_preview',{token:ref},{prior:null});
 assert.deepEqual(r.body,{status:'ok',registration_enabled:true,visit_enabled:false});
 assert.deepEqual(events.map(x=>[x.path,x.apikey]),[['bowen_referral_preview','server-secret']]);
 ({r,events}=await handler('referral_preview',{token:'abcdef'}));
 assert.deepEqual(r.body,{status:'missing'});assert.equal(events.length,0);
 ({r,events}=await handler('referral_link',{}, {prior:null}));
 assert.equal(r.code,401);assert.equal(events.length,0);
 ({r,events}=await handler('referral_link',{}));
 assert.deepEqual(r.body,{status:'ok',url:'https://duyuetong.com/referral.html?r='+ref,screenshot_enabled:true,
  screenshot_claimed:false,registration_enabled:true,visit_enabled:false});
 assert.equal(events[1].body.p_actor,id);
 ({r}=await handler('referral_link',{}, {env:{BOWEN_SIGNUP_CAPTCHA:'0'}}));
 assert.equal(r.body.registration_enabled,false);
 ({r,events}=await handler('referral_visit',{token:ref},{prior:null}));
 assert.deepEqual(r.body,{status:'disabled'});assert.equal(events.length,0);
 assert.equal(r.headers['Set-Cookie'],undefined);
});
test('image proof requires affirmative sharing and verified actor; only digest passes to RPC',async()=>{
 const b64=Buffer.from('test fixture image').toString('base64');
 const n=async input=>{assert.equal(input,b64);return Buffer.from('normalized').toString('base64');};
 assert(referralScreenshotBody({action:'referral_screenshot',args:{image_b64:b64}}));
 let {r,events}=await handler('referral_screenshot',{shared:true,image_b64:b64,p_actor:'spoof'},{normalize:n});
 assert.equal(r.code,400);assert.equal(events.length,0);
 ({r,events}=await handler('referral_screenshot',{shared:true,image_b64:'bad-b64'}));
 assert.equal(r.code,400);assert.equal(events.length,1);
 ({r,events}=await handler('referral_screenshot',{shared:true,image_b64:b64},{normalize:n}));
 assert.deepEqual(r.body,{status:'awarded',coins:1});
 assert.deepEqual(events[1].body,{p_actor:id,p_digest:createHash('sha256').update('normalized').digest('hex')});
 assert.ok(!JSON.stringify(events).includes(b64));
 ({r}=await handler('referral_screenshot',{shared:true,image_b64:b64},{normalize:n,proofResult:'already'}));
 assert.deepEqual(r.body,{status:'already'});
 ({r}=await handler('referral_registration_status',{}, {receipt:{status:'awaiting_travel_save',coins:99}}));
 assert.deepEqual(r.body,{status:'awaiting_travel_save'});
});
test('existing CAPTCHA consumes first, attaches exact ticket digest, then replies without forwarding mutable metadata',async()=>{
 assert(referralSignupValid({type:'generic',token:ref}));
 assert(!referralSignupValid({type:'generic',token:ref.toUpperCase()+'aaa'}));
 assert(!referralSignupEnabled({...env,BOWEN_SIGNUP_CAPTCHA:'0'},'generic'));
 const seen=[];
 const net=async(url,opts)=>{
  const name=new URL(url).pathname.split('/').at(-1);
  const body=JSON.parse(opts.body);seen.push({name,body});
  if(name==='bowen_verify_signup_challenge')return reply(true);
  if(name==='bowen_referral_attach_signup_ticket')return reply('bound');
  throw Error(name);
 };
 const base={method:'POST',headers:{origin:'https://duyuetong.com','x-vercel-forwarded-for':'192.0.2.1'},
    body:{action:'verify',id,code:'123456'}};
 let r=res();
 await signupCaptcha({env,net})({...base,body:{...base.body,referral:{type:'generic',token:ref}}},r);
 assert.equal(r.code,200);assert.equal(r.body.referral_status,'bound');assert.match(r.body.ticket,/^[0-9a-f]{64}$/);
 const digest=createHash('sha256').update(r.body.ticket).digest('hex');
 assert.deepEqual(seen.map(e=>e.name),['bowen_verify_signup_challenge','bowen_referral_attach_signup_ticket']);
 assert.equal(seen[0].body.p_ticket,digest);
 assert.deepEqual(seen[1].body,{p_digest:digest,p_channel:'generic',p_token:ref});
 seen.length=0;r=res();await signupCaptcha({env,net})(base,r);
 assert.equal(r.body.referral_status,undefined);assert.equal(seen.length,1);
});

test('explicit verified visit, signed first-party cookie, no award on link preview',async()=>{
 const allow={BOWEN_REFERRAL_VISIT_RELEASE:'1',BOWEN_REFERRAL_VISIT_SECRET:'testing-only-referral-key-of-at-least-32-bytes'};
 const host='duyuetong.com',d='b'.repeat(64);
 let {r,events}=await handler('referral_preview',{token:ref},{env:allow,req:{headers:{host}},prior:null});
 assert.equal(r.body.visit_enabled,true);
 assert.deepEqual(events.map(x=>x.path),['bowen_referral_preview','bowen_referral_visit_enabled']);
 const cookie=r.headers['Set-Cookie'].split(';')[0];
 assert.match(r.headers['Set-Cookie'],/Secure; HttpOnly; SameSite=Lax/);
 ({r,events}=await handler('referral_visit',{token:ref,ticket:d},{env:allow,req:{headers:{host,cookie:cookie.replace(/[a-f0-9]$/,'z')}},prior:null}));
 assert.equal(r.code,400);assert(!events.some(x=>x.path==='bowen_referral_verified_visit'));
 ({r,events}=await handler('referral_visit',{token:ref,ticket:d},{env:allow,req:{headers:{host,cookie}}}));
 assert.equal(r.body.status,'awarded');
 const accepted=events.at(-1).body;
 assert.equal(accepted.p_visitor,id);assert.equal(accepted.p_ticket,createHash('sha256').update(d).digest('hex'));
 assert.match(accepted.p_browser,/^[a-f0-9]{64}$/);assert(!JSON.stringify(accepted).includes(cookie));
});
