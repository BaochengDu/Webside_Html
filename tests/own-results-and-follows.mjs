import assert from 'node:assert/strict';
import {createCloudSession} from '../api/cloud-session.mjs';
import {createProfileNetwork} from '../api/_private/profile-network.mjs';
import {cookieName} from '../api/_private/credits.mjs';
const env={BOWEN_SUPABASE_URL:'https://example.supabase.co',BOWEN_SUPABASE_ANON_KEY:'fixture'};
const host='duyuetong.com', now='2026-12-11T15:00:00.000Z';
const id='11111111-1111-4111-8111-111111111111';
const ticket={id,category:'complaint',subject:'test',status:'resolved',created_at:now,resolved_at:now,resolution_reply:'done',body:'not needed',reporter_username:'not needed'};
const reply=(d,status=200)=>Response.json(d,{status});
function res(){return {headers:{},setHeader(k,v){this.headers[k]=v;},status(n){this.code=n;return this;},json(o){this.value=o;return this;},end(){return this;}};}
const hdr={host,origin:'https://'+host,'content-type':'application/json',cookie:cookieName+'=signed-fixture'};
let hits=0;
const help=createCloudSession({env,net:async (u,q)=>{
  ++hits;assert(u.endsWith('/bowen_feedback_list'));assert.equal(q.headers.Authorization,'Bearer signed-fixture');
  assert.deepEqual(JSON.parse(q.body),{p_scope:'mine'});
  return reply([ticket,{...ticket,category:'bug'}]);
}});
let x=res();await help({method:'PUT',headers:hdr,body:{action:'complaint_results',args:{}}},x);
assert.equal(x.code,200);assert.equal(x.value.items.length,1);assert.equal(x.value.items[0].resolution_reply,'done');
assert(!('reporter_username' in x.value.items[0])&&!('body' in x.value.items[0]));
assert.equal(x.headers['Cache-Control'],'private, no-store');
x=res();await help({method:'PUT',headers:hdr,body:{action:'complaint_results',args:{scope:'auto'}}},x);assert.equal(x.code,400);
x=res();await help({method:'PUT',headers:{...hdr,cookie:''},body:{action:'complaint_results'}},x);assert.equal(x.code,401);assert.equal(hits,1);
const network=createProfileNetwork({env,net:async (u,q)=>{
  ++hits;assert(u.endsWith('/bowen_my_follow_list'));assert.equal(q.headers.Authorization,'Bearer signed-fixture');
  const a=JSON.parse(q.body); assert(['following','followers'].includes(a.p_direction));
  assert(a.p_after===null||a.p_after==='somebody');
  return reply({status:'ok',items:[{username:'friend',nickname:'Test',private_note:'not exposed'}],has_more:true});
}});
for(const query of [{network:'1',view:'my_followers'},{network:'1',view:'my_following',after:'somebody'}]){
 x=res();await network({method:'GET',headers:hdr,query},x);
 assert.equal(x.code,200);assert.deepEqual(x.value,{items:[{username:'friend',nickname:'Test'}],has_more:true});
}
x=res();await network({method:'GET',headers:hdr,query:{network:'1',view:'my_following',user:'other'}},x);assert.equal(x.code,400);
x=res();await network({method:'GET',headers:{...hdr,cookie:''},query:{network:'1',view:'my_following'}},x);assert.equal(x.code,401);assert.equal(hits,3);
console.log('Passed complaint and follow route fixtures');
