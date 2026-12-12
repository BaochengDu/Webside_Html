import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import {createCloudSession} from '../api/cloud-session.mjs';
import {cookieName} from '../api/_private/credits.mjs';
const {PGlite}=await import(process.env.PGLITE_MODULE??'@electric-sql/pglite');

const db=await PGlite.create();
const exec=sql=>db.exec(sql);
const scalar=async(sql,params=[])=>Object.values((await db.query(sql,params)).rows[0])[0];
const status=o=>o.status;
const owner='11111111-1111-4111-8111-111111111111';
const guest='22222222-2222-4222-8222-222222222222';
const stranger='33333333-3333-4333-8333-333333333333';
const unconfirmed='44444444-4444-4444-8444-444444444444';
const as=async(role,actor='')=>{
  await exec('reset role');
  await scalar("select set_config('request.jwt.claim.sub',$1,false)",[actor]);
  await exec('set role '+role);
};
const op=(name,args)=>scalar('select public.bowen_travel_op($1,$2)',[name,args]);
const create=id=>scalar('select public.bowen_travel_link_create($1)',[id]);
const read=token=>scalar('select public.bowen_travel_link_read($1)',[token]);
const join=token=>scalar('select public.bowen_travel_link_join($1)',[token]);
try{
  await exec(`
    create schema auth;
    create schema bowen_private;
    create role anon;
    create role authenticated;
    create role service_role;
    create table public.profiles(id uuid primary key,username text);
    create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
    create function auth.uid() returns uuid language sql as
      $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
    create table bowen_private.dm_threads(id uuid primary key,status text,first_user uuid,second_user uuid);
    create table bowen_private.dm_blocks(blocker uuid,blocked uuid);
    create function public.bowen_direct_message_actions(text,jsonb) returns jsonb
      language sql as $$select '{"status":"invalid"}'::jsonb$$;
  `);
  for(const file of ['20261213011600_travel.sql','20261213015000_travel_remove_trip.sql','20261213022000_travel_public_links.sql'])
    await exec(await fs.readFile(new URL('../supabase/migrations/'+file,import.meta.url),'utf8'));
  for(const [id,name] of [[owner,'owner'],[guest,'guest'],[stranger,'stranger'],[unconfirmed,'unconfirmed']]){
    await db.query('insert into public.profiles values($1,$2)',[id,name]);
    await db.query('insert into auth.users values($1,case when $2 then now() end)',[id,id!==unconfirmed]);
  }
  await as('authenticated',owner);
  const {id}=await op('create',{title:'深圳周末',start:'2026-12-15',end:'2026-12-16'});
  const {id:eventId}=await op('save',{id,day:'2026-12-15',at:'09:30',place:'深圳湾',map:'https://surl.amap.com/example',note:'入口集合'});
  assert.ok(eventId);
  const link=await create(id);
  assert.equal(status(link),'ok');
  assert.match(link.token,/^[A-Za-z0-9_-]{32}$/);
  assert.ok(Math.abs(Date.parse(link.expires_at)-Date.now()-168*3600000)<5000);
  await exec('reset role');
  assert.equal(await scalar("select token_hash=sha256(convert_to($1,'UTF8')) from bowen_private.travel_public_links",[link.token]),true);
  await as('anon');
  assert.deepEqual(await read(link.token),{status:'ok',id,title:'深圳周末',start:'2026-12-15',end:'2026-12-16',
    events:[{id:eventId,day:'2026-12-15',at:'09:30',place:'深圳湾',map:'https://surl.amap.com/example',note:'入口集合'}]});
  for(const token of [null,'',link.token+'\n',link.token+'x','_'.repeat(32)])assert.equal(status(await read(token)),'missing');
  await assert.rejects(create(id),/permission denied/);
  await assert.rejects(join(link.token),/permission denied/);
  await assert.rejects(op('list',{}),/permission denied/);
  await as('authenticated',unconfirmed);
  assert.equal(status(await join(link.token)),'login');
  await as('authenticated',guest);
  await assert.rejects(read(link.token),/permission denied/);
  assert.equal(status(await create(id)),'missing');
  assert.deepEqual(await join(link.token),{status:'ok',id});
  assert.equal((await op('get',{id})).role,'viewer');
  assert.equal(status(await op('save',{id,day:'2026-12-15',at:'10:00',place:'不可改'})),'denied');
  await as('authenticated',owner);
  assert.equal(status(await op('role',{id,recipient:'guest',role:'editor'})),'ok');
  const rotated=await create(id);
  assert.equal(status(rotated),'ok');
  assert.notEqual(rotated.token,link.token);
  await as('anon');
  assert.equal(status(await read(link.token)),'missing');
  await as('authenticated',guest);
  assert.equal(status(await join(link.token)),'missing');
  assert.equal(status(await join(rotated.token)),'ok');
  assert.equal((await op('get',{id})).role,'editor');
  await exec('reset role');
  await db.query('insert into bowen_private.dm_blocks values($1,$2)',[stranger,owner]);
  await as('authenticated',stranger);
  assert.equal(status(await join(rotated.token)),'missing');
  await exec('reset role');
  await exec('delete from bowen_private.dm_blocks');
  await db.query(`with added as (insert into public.profiles select gen_random_uuid(),'m'||g from generate_series(1,49) g returning id)
    insert into bowen_private.travel_members select $1,id,'viewer' from added`,[id]);
  await as('authenticated',stranger);
  assert.equal(status(await join(rotated.token)),'limited');
  await as('authenticated',guest);
  assert.equal(status(await join(rotated.token)),'ok');
  await exec('reset role');
  await exec("update bowen_private.travel_public_links set expires_at=clock_timestamp()-interval '1 second'");
  await as('authenticated',guest);
  assert.equal(status(await join(rotated.token)),'missing');
  await as('anon');
  assert.equal(status(await read(rotated.token)),'missing');
  await as('authenticated',owner);
  const active=await create(id);
  await as('anon');
  assert.equal(status(await read(active.token)),'ok');
  await as('authenticated',owner);
  assert.equal(status(await scalar('select public.bowen_travel_remove_trip($1)',[id])),'ok');
  await as('anon');
  assert.equal(status(await read(active.token)),'missing');
  await exec('reset role');
  assert.equal(Number(await scalar('select count(*) from bowen_private.travel_public_links')),0);
  console.log('PASS PostgreSQL roles, hashed token, rotation, read projection, viewer/edit boundaries, blocking, capacity, expiration, deletion.');
}finally{await db.close();}

const env={BOWEN_SUPABASE_URL:'https://test.supabase.co',BOWEN_SUPABASE_ANON_KEY:'fake-key'};
const header={host:'duyuetong.com',origin:'https://duyuetong.com','content-type':'application/json'};
const token='A'.repeat(32);
const api=async(body,more={})=>{
  const res={headers:{},setHeader(k,v){this.headers[k]=v;},status(n){this.code=n;return this;},json(v){this.data=v;return this;},end(){return this;}};
  await handler({method:'PUT',headers:{...header,...more},body},res);return res;
};
let calls=0;
const handler=createCloudSession({env,net:async(url,opt)=>{
  calls++;
  assert.equal(opt.cache,'no-store');
  const args=JSON.parse(opt.body);
  if(url.endsWith('/bowen_travel_link_read')){
    assert.equal(opt.headers.Authorization,undefined);assert.equal(opt.headers.apikey,'fake-key');assert.equal(opt.redirect,'error');
    if(args.p_token!==token)return Response.json({status:'missing',secret:'not forwarded'});
    return Response.json({status:'ok',id:owner,title:'Title',start:'2026-12-13',end:'2026-12-13',owner:'secret',events:[
      {id:owner,day:'2026-12-13',at:'09:30',place:'Place',note:'',map:'',rev:5}
    ]});
  }
  assert.equal(opt.headers.Authorization,'Bearer test.jwt');
  if(url.endsWith('/bowen_travel_link_create')){
    assert.deepEqual(args,{p_id:owner});return Response.json({status:'ok',token,expires_at:'2026-12-20T00:00:00Z'});
  }
  assert.ok(url.endsWith('/bowen_travel_link_join'));assert.deepEqual(args,{p_token:token});
  return Response.json({status:'ok',id:owner});
}});
const publicReq={action:'travel_public',args:{token}};
const cookie={[ 'cookie' ]:cookieName+'=test.jwt'};
let res=await api(publicReq);
assert.equal(res.code,200);assert.equal(res.headers['Cache-Control'],'private, no-store');
assert.deepEqual(Object.keys(res.data).sort(),['end','events','id','start','status','title']);
assert.equal(res.data.events[0].rev,undefined);
assert.equal((await api(publicReq,cookie)).code,200);
assert.equal((await api(publicReq,{origin:'https://other.test'})).code,403);
assert.equal(calls,2);
assert.deepEqual((await api({action:'travel_public',args:{token:'wrong'}})).data,{status:'missing'});
assert.equal(calls,2);
assert.deepEqual((await api({action:'travel_public',args:{token:'B'.repeat(32)}})).data,{status:'missing'});
assert.equal(calls,3);
const issue={action:'travel',args:{op:'link_create',p:{id:owner}}};
const save={action:'travel',args:{op:'link_join',p:{token}}};
assert.equal((await api(issue)).code,401);assert.equal((await api(save)).code,401);
assert.equal((await api(issue,cookie)).data.token,token);assert.equal((await api(save,cookie)).data.id,owner);
assert.equal(calls,5);
console.log('PASS cloud-session adapter anonymous isolation, no-store, response projection, validation, and authenticated forwarding.');
