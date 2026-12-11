import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
const {PGlite}=await import(process.env.PGLITE_MODULE||'@electric-sql/pglite');
const db=new PGlite();
try {
await db.exec(`
create role anon;
create role authenticated;
create role service_role;
create schema auth;
create schema bowen_private;
create function auth.uid() returns uuid language sql stable as $u$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $u$;
create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
create table public.profiles(id uuid primary key,username text unique,nickname text);
create table bowen_private.profile_follows(follower uuid,followed uuid,primary key(follower,followed));
create table bowen_private.dm_blocks(blocker uuid,blocked uuid,primary key(blocker,blocked));
insert into public.profiles values
 ('11111111-1111-4111-8111-111111111111','alice','Alice'),
 ('22222222-2222-4222-8222-222222222222','bob','Bob'),
 ('33333333-3333-4333-8333-333333333333','carol','Carol'),
 ('44444444-4444-4444-8444-444444444444','dave','Dave');
insert into auth.users select id,case when username='dave' then null else now() end from public.profiles;
insert into public.profiles select ('66666666-6666-4666-8666-'||lpad(i::text,12,'0'))::uuid,'z'||lpad(i::text,2,'0'),'Extra' from generate_series(0,31)i;
insert into auth.users select id,now() from public.profiles where username like 'z%';
insert into bowen_private.profile_follows
 select a.id,b.id from public.profiles a cross join public.profiles b where
 (a.username='alice' and b.username in ('bob','dave')) or (a.username='carol' and b.username='alice')
 or (a.username='bob' and b.username='carol') or (a.username='alice' and b.username like 'z%');
insert into bowen_private.dm_blocks select a.id,b.id from public.profiles a cross join public.profiles b where a.username='alice' and b.username='carol';
`);
await db.exec(await readFile(new URL('../supabase/migrations/20261211152645_own_follow_lists.sql',import.meta.url),'utf8'));
const uid=x=>x.repeat(8)+'-'+x.repeat(4)+'-4'+x.repeat(3)+'-8'+x.repeat(3)+'-'+x.repeat(12);
const execAs=async x=>{await db.exec("reset role; set request.jwt.claim.sub = '"+(x?uid(x):'')+"'; set role authenticated;");};
const get=async (...args)=>(await db.query('select public.bowen_my_follow_list($1,$2) as r',args)).rows[0].r;
await execAs('1');
let a=await get('following',null);
assert.equal(a.items.length,30); assert.equal(a.items[0].username,'bob'); assert(a.has_more);
assert.deepEqual((await get('following',a.items.at(-1).username)).items.map(x=>x.username),['z29','z30','z31']);
assert.deepEqual((await get('followers',null)).items,[]);
assert.equal((await get('following','wrong cursor')).status,'invalid');
await execAs('2');
assert.deepEqual((await get('following',null)).items,[{username:'carol',nickname:'Carol'}]);
assert.deepEqual((await get('followers',null)).items,[{username:'alice',nickname:'Alice'}]);
await execAs('4'); assert.equal((await get('following',null)).status,'login');
await execAs(); assert.equal((await get('following',null)).status,'login');
await db.exec('reset role; set role anon');
await assert.rejects(get('following',null),/permission denied/);
console.log('Passed PostgreSQL own-account, block, login and 30-item pagination fixtures');
} finally {await db.close();}
