import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {createCloudSession} from '../api/cloud-session.mjs';
import {cookieName} from '../api/_private/credits.mjs';
const actor='11111111-1111-4111-8111-111111111111',target='22222222-2222-4222-8222-222222222222';
const env={BOWEN_SUPABASE_URL:'https://test.supabase.co',BOWEN_SUPABASE_ANON_KEY:'public-test',BOWEN_SUPABASE_SERVICE_KEY:'server-test'};
const headers={host:'duyuetong.com',origin:'https://duyuetong.com',cookie:cookieName+'=test.token','content-type':'application/json'};
const response=(data,status=200)=>Response.json(data,{status});
function reply(){return {headers:{},setHeader(k,v){this.headers[k]=v;},status(n){this.code=n;return this;},json(v){this.data=v;return this;},end(){return this;}};}
let ready='ready',ticketState='ready',emailState='ready',authResult=200,calls=[],proofRecord;
const handler=createCloudSession({env,net:async(url,init)=>{
  const path=new URL(url).pathname, args=init.body?JSON.parse(init.body):null;calls.push({path,args});
  if(path==='/auth/v1/user')return response({id:actor,email_confirmed_at:'2026-12-01T00:00:00Z'});
  if(path.endsWith('/bowen_owner_create_ready'))return response(ready);
  if(path.endsWith('/bowen_owner_create_ticket')){
    assert.equal(init.headers.Authorization,'Bearer test.token');assert.match(args.p_email,/^owner-[a-f0-9]{32}@accounts\.invalid$/);
    assert.match(args.p_digest,/^[a-f0-9]{64}$/);proofRecord=args;return response(ticketState);
  }
  if(path==='/auth/v1/admin/users'){
    assert.equal(init.headers.apikey,'server-test');
    assert.equal(args.email,proofRecord.p_email);
    assert.equal(createHash('sha256').update(args.user_metadata.bowen_signup_ticket).digest('hex'),proofRecord.p_digest);
    assert.deepEqual(args.app_metadata.bowen_owner_create_v1,{actor,username:'kotori_test',nickname:'测试账号',contact_email:null});
    return response(authResult===200?{id:target}:{code:'creation_failed'},authResult);
  }
  if(path.endsWith('/bowen_owner_email_change_ready')){
    assert.equal(init.headers.Authorization,'Bearer test.token');
    return response({status:emailState});
  }
  if(path==='/auth/v1/admin/users/'+target){
    assert.equal(init.headers.apikey,'server-test');assert.deepEqual(args,{email:'new@example.test',email_confirm:true});
    return response({id:target,email:args.email});
  }
  if(path.endsWith('/bowen_owner_email_change_audit')){
    assert.deepEqual(args,{p_user:target,p_email:'new@example.test'});return response(true);
  }
  throw Error('unexpected mocked request: '+path);
}});
const create={action:'owner_create_account',args:{username:'kotori_test',nickname:'测试账号',password:'Example!99-Test',contact_email:''}};
const email={action:'owner_change_registration_email',args:{p_user:target,p_expected:'old@example.test',p_email:'new@example.test',p_confirm:'kotori_test'}};
async function run(body,h=headers){calls=[];let r=reply();await handler({method:'PUT',headers:h,body},r);return r}
let r=await run(create); assert.equal(r.code,201);assert.equal(r.data.status,'created');
ready='taken';r=await run(create);assert.equal(r.code,409);assert.equal(r.data.code,'username_taken');assert.equal(calls.some(x=>x.path==='/auth/v1/admin/users'),false);
ready='denied';r=await run(create);assert.equal(r.code,403);assert.equal(calls.some(x=>x.path.endsWith('bowen_owner_create_ticket')),false);
ready='ready';ticketState='denied';r=await run(create);assert.equal(r.code,403);assert.equal(calls.some(x=>x.path==='/auth/v1/admin/users'),false);
ticketState='ready';authResult=403;r=await run(create);assert.equal(r.code,503);assert.equal(r.data.code,'creation_authorization_failed');
authResult=200;r=await run(email);assert.equal(r.code,200);assert.equal(r.data.status,'saved');
emailState='protected';r=await run(email);assert.equal(r.data.status,'protected');assert.equal(calls.some(x=>x.path.includes('/auth/v1/admin/users')),false);
emailState='email_taken';r=await run(email);assert.equal(r.data.status,'email_taken');assert.equal(calls.some(x=>x.path.includes('/auth/v1/admin/users')),false);
r=await run({...email,args:{...email.args,p_email:'owner-123@accounts.invalid'}});assert.equal(r.code,400);assert.equal(calls.some(x=>x.path.includes('/auth/v1/admin/users')),false);
r=await run(email,{...headers,origin:'https://unrelated.example'});assert.equal(r.code,403);assert.equal(calls.length,0);
r=await run(email,{...headers,cookie:''});assert.equal(r.code,401);assert.equal(calls.length,0);
console.log('PASS: owner account creation, address-bound one-time proof, denied/taken mapping, email change guard, audit, origin and session');
