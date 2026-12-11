import assert from 'node:assert/strict';
import {createCloudSession} from '../api/cloud-session.mjs';
import {cookieName} from '../api/_private/credits.mjs';
const now=Date.parse('2026-12-12T00:20:00.000Z');
const actor='11111111-1111-4111-8111-111111111111';
const body={action:'membership_status',args:{}};
const hdr={host:'duyuetong.com',origin:'https://duyuetong.com',cookie:cookieName+'=test.token','content-type':'application/json'};
const env={BOWEN_SUPABASE_URL:'https://test.supabase.co',BOWEN_SUPABASE_ANON_KEY:'public-test'};
const response=(data,status=200)=>Response.json(data,{status});
function testResponse(){return {headers:{},setHeader(k,v){this.headers[k]=v;},status(n){this.code=n;return this;},json(v){this.data=v;return this;},end(){return this;}};}
const req=(h=hdr,b=body)=>({method:'PUT',headers:h,body:b});
let calls=0, membership=[], identityStatus=200;
const handler=createCloudSession({env,now:()=>now,net:async(url,init)=>{
 calls++; assert.equal(init.headers.Authorization,'Bearer test.token');assert.equal(init.cache,'no-store');
 let u=new URL(url);
 if(u.pathname==='/auth/v1/user') return response({id:actor,email_confirmed_at:'2026-12-11T00:20:00.000Z'},identityStatus);
 assert.equal(u.pathname,'/rest/v1/memberships');
 assert.deepEqual(Object.fromEntries(u.searchParams),{select:'expires_at',user_id:'eq.'+actor,revoked_at:'is.null',active_from:'lte.2026-12-12T00:20:00.000Z',expires_at:'gt.2026-12-12T00:20:00.000Z',limit:'1'});
 return response(membership);
}});
let r=testResponse();await handler(req({...hdr,cookie:''}),r);assert.equal(r.code,401);assert.equal(calls,0);
r=testResponse();await handler(req(hdr,{...body,args:{user:'someone_else'}}),r);assert.equal(r.code,400);assert.equal(calls,0);
for (let [rows,outcome] of [
 [[],{member:false,permanent_member:false,expires_at:null}],
 [[{expires_at:'infinity',extra:'not forwarded'}],{member:true,permanent_member:true,expires_at:null}],
 [[{expires_at:'2027-06-30T00:00:00+08:00'}],{member:true,permanent_member:false,expires_at:'2027-06-29T16:00:00.000Z'}],
]){
 membership=rows;r=testResponse();await handler(req(),r);assert.equal(r.code,200);assert.equal(r.headers['Cache-Control'],'private, no-store');assert.deepEqual(r.data,outcome);
}
membership=[{expires_at:'2025-01-01T00:00:00Z'}];r=testResponse();await handler(req(),r);assert.equal(r.code,503);
identityStatus=401;let before=calls;r=testResponse();await handler(req(),r);assert.equal(r.code,401);assert.equal(calls,before+1);
console.log('PASS owner-only membership query, no guest or target argument, finite/forever/inactive dates.');
