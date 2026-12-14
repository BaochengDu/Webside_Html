import assert from 'node:assert/strict';
import {createCloudSession} from '../api/cloud-session.mjs';
const env={BOWEN_SUPABASE_URL:'https://demo.supabase.co',BOWEN_SUPABASE_ANON_KEY:'fake',BOWEN_SUPABASE_SERVICE_KEY:'fake-service',BOWEN_PDF_WORD_RELEASE:'1'};
let hits=0;
const net=async(url,opts)=>{
  if(url.endsWith('/auth/v1/user'))return Response.json({id:'00000001-1111-4111-8111-111111111111',email_confirmed_at:'fixed'});
  assert.ok(url.endsWith('/rest/v1/rpc/bowen_pdf_word_charge'));
  assert.equal(opts.headers.apikey,'fake-service');
  const p=JSON.parse(opts.body);
  assert.deepEqual(Object.keys(p).sort(),['p_expected','p_many_images','p_pages','p_request','p_structured','p_user']);
  hits++;
  return Response.json({status:'paid',cost_cents:20,replayed:hits>1});
};
const job={job:'00000002-1111-4111-8111-111111111111',pages:1,many_images:false,structured:false,expected_cents:20};
const run=async(action,args,config=env,session=true)=>{
  const res={status(c){this.code=c;return this},setHeader(){},json(j){this.data=j;return this},end(){return this}};
  await createCloudSession({env:config,net})({method:'PUT',headers:{'content-type':'application/json',
     origin:'https://duyuetong.com',host:'duyuetong.com',cookie:session?'__Host-bowen-cloud=fake':''},body:{action,args}},res);
  return [res.code,res.data];
};
assert.deepEqual(await run('pdf_word_status',{}),[200,{status:'ready'}]);
assert.deepEqual(await run('pdf_word_charge',job,{...env,BOWEN_PDF_WORD_RELEASE:'0'}),[200,{status:'disabled'}]);
assert.equal((await run('pdf_word_charge',{...job,example_pdf:'data'}))[0],400);
assert.equal((await run('pdf_word_charge',job,env,false))[0],401);
assert.deepEqual(await run('pdf_word_charge',job),[200,{status:'paid',cost_cents:20,replayed:false}]);
assert.deepEqual(await run('pdf_word_charge',job),[200,{status:'paid',cost_cents:20,replayed:true}]);
assert.equal(hits,2);
const actor='00000001-1111-4111-8111-111111111111';
assert.deepEqual(await run('pdf_word_quote',job),[200,{status:'quoted',actor,cost_cents:20}]);
assert.deepEqual(await run('pdf_word_quote',{...job,pages:11,many_images:true,structured:true}),[200,{status:'quoted',actor,cost_cents:80}]);
assert.equal(hits,2);
assert.deepEqual(await run('pdf_word_web_charge',{...job,actor:'bad'}),[409,{status:'account_changed'}]);
assert.equal(hits,2);
assert.deepEqual(await run('pdf_word_web_charge',{...job,actor}),[200,{status:'paid',cost_cents:20,replayed:true}]);
console.log('PASS: feature off by default, session and accepted metadata only, receipt');
