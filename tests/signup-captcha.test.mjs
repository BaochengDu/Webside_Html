import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
const {PGlite}=await import(process.env.PGLITE_TEST_MODULE||'@electric-sql/pglite');
import {signupCaptcha} from '../api/_private/signup-captcha.mjs';
const db = new PGlite();
await db.exec('CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role; CREATE ROLE supabase_auth_admin;');
await db.exec(await readFile(new URL('../supabase/migrations/20261211094500_signup_image_captcha.sql',import.meta.url),'utf8'));
const known='038257', email='fixture@example.test';
async function fakeRPC(url,req){
 const name=new URL(url).pathname.split('/').at(-1), values=Object.values(JSON.parse(req.body));
 assert.ok(['bowen_issue_signup_challenge','bowen_verify_signup_challenge'].includes(name));
 await db.exec('SET ROLE service_role');
 try{const ret=await db.query('SELECT public.'+name+'('+values.map((_,i)=>'$'+(i+1)).join(',')+') AS answer',values);return new Response(JSON.stringify(ret.rows[0].answer));}
 finally{await db.exec('RESET ROLE');}
}
const env={BOWEN_SIGNUP_CAPTCHA:'1',BOWEN_SUPABASE_URL:'https://fixture.supabase.co',BOWEN_SUPABASE_ANON_KEY:'fake-public',BOWEN_SUPABASE_SERVICE_KEY:'fake-server',BOWEN_SIGNUP_CAPTCHA_SECRET:'local fixture only'};
const api=signupCaptcha({env,net:fakeRPC,number:()=>known});
async function req(body,options={}){
 const {ip='192.0.2.1',origin='https://duyuetong.com',method='POST'}=options;
 const out={headers:{},setHeader(k,v){this.headers[k]=v},status(s){this.code=s;return this},json(j){this.body=j;return this}};
 await api({method,headers:{origin,'x-vercel-forwarded-for':ip},body},out);return out;
}
const issue=async opts=>{const r=await req({action:'challenge'},opts); assert.equal(r.code,200);return r.body;};
const verify=(id,code=known,opts)=>req({action:'verify',id,code},opts);
async function hook(ticket,forEmail=email){
 await db.exec('SET ROLE supabase_auth_admin');
 try{return (await db.query('select public.bowen_signup_captcha_hook($1::jsonb) as result',[JSON.stringify({user:{email:forEmail,user_metadata:{bowen_signup_ticket:ticket}}})])).rows[0].result;}
 finally{await db.exec('RESET ROLE');}
}
assert.equal((await req({action:'challenge'},{method:'GET'})).code,405);
assert.equal((await req({action:'challenge'},{origin:'https://other.example.test'})).code,403);
assert.equal((await req({action:'challenge'},{ip:'bogus'})).code,503);
assert.equal((await hook()).error.http_code,403);
const i=await issue();assert.ok(i.image.startsWith('data:image/svg+xml;base64,'));
const image=Buffer.from(i.image.split(',')[1],'base64').toString();
assert.equal((image.match(/<path transform=/g)||[]).length,6);
assert.doesNotMatch(image,/<text|<script|\b038257\b/);
assert.equal((await verify(i.id,known,{ip:'192.0.2.2'})).code,400);
assert.equal((await verify(i.id,'000000')).code,400);
assert.equal((await verify(i.id)).code,400);
const valid=await issue();
const pass=await verify(valid.id);
assert.equal(pass.code,200);assert.match(pass.body.ticket,/^[a-f0-9]{64}$/);
assert.equal((await verify(valid.id)).code,400);
assert.deepEqual(await hook(pass.body.ticket),{});
assert.equal((await hook(pass.body.ticket)).error.http_code,403);
const exp=await issue();
await db.query("update bowen_signup_private.challenges set issued=now()-interval '4 minutes' where id=$1",[exp.id]);
assert.equal((await verify(exp.id)).code,400);
const opt={ip:'192.0.2.4'};
for(let i=0;i<12;i++)await issue(opt);
assert.equal((await req({action:'challenge'},opt)).code,429);
await db.exec('SET ROLE anon');
await assert.rejects(db.query("select public.bowen_signup_captcha_hook('{}')"),/permission denied/);
await assert.rejects(db.query("select * from bowen_signup_private.challenges"),/permission denied/);
await db.close();
console.log('Signup API + PostgreSQL passed: image, missing/invalid code, IP, rate, expiration, one-time proof, SQL role access.');
