import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
const {PGlite}=await import(process.env.PGLITE_MODULE||'@electric-sql/pglite');
const db=await PGlite.create();
await db.exec(`
 create role anon;create role authenticated;create role service_role;
 create schema auth;create schema bowen_private;
 create function auth.uid() returns uuid language sql as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
 create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
 create table public.profiles(id uuid primary key,username text);
 create table bowen_private.dm_threads(id uuid);
 create table bowen_private.dm_blocks(blocker uuid,blocked uuid);
 insert into public.profiles values('00000001-1111-4111-8111-111111111111','alice'),('00000002-1111-4111-8111-111111111111','bob');
 insert into auth.users select id,now() from public.profiles;
`);
for(const m of ['20261213011600_travel.sql','20261214143000_travel_draft_save.sql']){
 await db.exec(await fs.readFile('supabase/migrations/'+m,'utf8'));
}
const [user,other]=['00000001-1111-4111-8111-111111111111','00000002-1111-4111-8111-111111111111'];
async function who(id){await db.exec('reset role');await db.query("select set_config('request.jwt.claim.sub',$1,false)",[id]);await db.exec('set role authenticated');}
const get=async(s,params=[])=>Object.values((await db.query(s,params)).rows[0])[0];
const save=d=>get('select public.bowen_travel_save_draft($1::jsonb)',[JSON.stringify(d)]);
const job='00000003-1111-4111-8111-111111111111';
const input={job,title:'深圳两日游',start:'2026-12-23',end:'2026-12-24',
 events:[{day:'2026-12-23',at:'09:40',place:'南头古城',note:'报名需核实',map:'https://ditu.amap.com/search?query=nantou'},
         {day:'2026-12-24',at:'14:10',place:'深圳湾公园',note:'',map:''}]};
await who(user);
const bad=structuredClone(input);bad.events[1].map='https://invalid.example/';
assert.equal((await save(bad)).status,'invalid');
await db.exec('reset role');
assert.equal(+await get('select count(*) from bowen_private.travel_trips'),0);
assert.equal(+await get('select count(*) from bowen_private.travel_events'),0);
await who(user);
const made=await save(input);
assert.equal(made.status,'ok');
assert.equal((await save(input)).id,made.id);
assert.equal((await save(input)).replayed,true);
await who(other);
const otherTrip=await save(input);
assert.equal(otherTrip.status,'ok');
assert.notEqual(otherTrip.id,made.id);
await db.exec('reset role');
assert.equal(+await get('select count(*) from bowen_private.travel_trips'),2);
assert.equal(+await get('select count(*) from bowen_private.travel_events'),4);
await db.query('delete from bowen_private.travel_trips where id=$1',[made.id]);
await who(user);
assert.equal((await save(input)).status,'missing');
await db.close();
console.log('PASS: atomic invalid-row rollback, exact maps, idempotency, owner isolation, no recreation after removal');
