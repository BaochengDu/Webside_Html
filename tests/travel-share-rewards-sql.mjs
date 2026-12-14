import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
const {PGlite}=await import(process.env.PGLITE_MODULE||'@electric-sql/pglite');
const db=new PGlite();
try{
 await db.exec(`
 create role anon;create role authenticated;create role service_role;create role supabase_auth_admin;
 create function public.bowen_direct_message_actions(text,jsonb) returns jsonb language sql as $$select '{"status":"ok"}'::jsonb$$;
 create table public.memberships(user_id uuid,active_from timestamptz,expires_at timestamptz,revoked_at timestamptz);
 create schema auth;create schema bowen_private;create schema bowen_signup_private;
 create function auth.uid() returns uuid language sql as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
 create table bowen_private.dm_threads(id uuid primary key,status text,first_user uuid,second_user uuid);
 create table bowen_private.dm_blocks(blocker uuid,blocked uuid);
 create table auth.users(id uuid primary key,email text,created_at timestamptz not null default now(),
    email_confirmed_at timestamptz,banned_until timestamptz,raw_app_meta_data jsonb);
 create table public.profiles(id uuid primary key,username text);
 create table bowen_private.credit_accounts(user_id uuid primary key references public.profiles(id),balance bigint not null default 0 check(balance between 0 and 1000000000000), tool_fraction_quanta numeric not null default 0);
 create table bowen_private.credit_jobs(user_id uuid,cost bigint,status text);
 create table bowen_private.precise_tool_jobs(user_id uuid,held numeric,status text);
 create table bowen_private.credit_events(id uuid primary key default gen_random_uuid(),user_id uuid references bowen_private.credit_accounts,delta bigint,kind text check(kind in ('welcome','calendar_sync','credit_transfer_send')),note text);
 create table bowen_signup_private.tickets(digest text primary key,issued timestamptz not null default now());
 create function bowen_private.credit_transfer_fits(peer uuid,cents bigint) returns boolean language sql set search_path='' as $$
  select ((a.balance::numeric+cents+coalesce((select sum(cost) from bowen_private.credit_jobs where user_id=peer and status='pending'),0))*360000000000+
     a.tool_fraction_quanta+coalesce((select sum(held) from bowen_private.precise_tool_jobs where user_id=peer and status='in_progress'),0))
   <=360000000000000000000000 from bowen_private.credit_accounts a where a.user_id=peer$$;
 create function bowen_private.fixture_profile() returns trigger language plpgsql as $$begin insert into public.profiles values(new.id,split_part(new.email,'@',1));return new;end$$;
 create trigger aa_fixture_profile after insert on auth.users for each row execute function bowen_private.fixture_profile();
 create function bowen_private.grant_after_auth_confirm() returns trigger language plpgsql as $$begin
  if new.email_confirmed_at is not null then insert into bowen_private.credit_accounts(user_id,balance) values(new.id,10000) on conflict do nothing;end if;
  return new;end$$;
 create trigger bowen_welcome_credit after insert or update of email_confirmed_at on auth.users for each row execute function bowen_private.grant_after_auth_confirm();
 `);
 for(const file of ['20261213011600_travel.sql','20261213022000_travel_public_links.sql','20261214132000_referral_rewards.sql','20261215135000_travel_sharing_rewards.sql'])
   await db.exec(await readFile('supabase/migrations/'+file,'utf8'));
 const get=async(sql,a=[])=>Object.values((await db.query(sql,a)).rows[0]??{})[0];
 const id=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
 const [owner,bob,cat,rich,old,dog,ghost,thread]=[1,2,3,4,5,6,7,8].map(id);
 const init=async(uid,days=0)=>db.query('insert into auth.users(id,email,created_at,email_confirmed_at) values($1,$2,now()-($3::int * interval \'1 day\'),now())',[uid,'uid'+Number(uid.slice(-2))+'@example.org',days]);
 const who=async(uid)=>{await db.exec('reset role');await get("select set_config('request.jwt.claim.sub',$1,false)",[uid]);await db.exec('set role authenticated');};
 const reset=async()=>db.exec('reset role');
 const op=(name,args={})=>get('select public.bowen_travel_op($1,$2)',[name,args]);
 const mk=async()=> (await op('create',{title:'测试行程',start:'2027-01-01',end:'2027-01-01'})).id;
 const link=(trip,quota)=>get('select public.bowen_travel_link_create($1,$2)',[trip,quota]);
 const join=token=>get('select public.bowen_travel_link_join($1)',[token]);
 const coins=uid=>get('select balance::int from bowen_private.credit_accounts where user_id=$1',[uid]);
 for(const u of [owner,bob,cat,rich,old,dog,ghost])await init(u,u===old?5:0);
 await db.exec('update bowen_private.referral_config set travel_code_enabled=true');
 await db.query("insert into bowen_private.dm_threads values($1,'accepted',$2,$3)",[thread,owner,bob]);

 // Chat send/opening offers does not enroll or charge; explicit saves do.
 await who(owner);const trip=await mk();
 assert.equal((await op('share',{id:trip,recipient:'uid2',thread,message:id(101),role:'editor'})).status,'ok');
 assert.equal(await op('get',{id:trip}).then(x=>x.members?.uid2),undefined);
 await who(bob);assert.equal((await op('list')).items.length,0);
 assert.equal((await op('preview_friend',{id:trip})).status,'ok');
 assert.equal((await op('get',{id:trip})).status,'missing');
 await reset();assert.equal(await coins(owner),10000);
 await who(bob);assert.equal((await op('save_friend',{id:trip})).charged,true);
 assert.equal((await op('save_friend',{id:trip})).charged,false);
 assert.equal((await op('get',{id:trip})).role,'editor');
 await reset();assert.equal(await coins(owner),9980);

 // Public read and owner self-save consume neither credits nor quota.
 await who(owner);const limited=await link(trip,1);assert.equal((await join(limited.token)).charged,false);
 await reset();await db.exec('set role anon');
 assert.equal((await get('select public.bowen_travel_link_read($1)',[limited.token])).status,'ok');
 await who(cat);assert.equal((await join(limited.token)).charged,true);
 await who(rich);assert.equal((await join(limited.token)).status,'quota');
 await who(owner);const open=await link(trip,null);assert.notEqual(open.token,limited.token);
 await who(rich);assert.equal((await join(open.token)).status,'ok');
 await reset();assert.equal(await coins(owner),9940);

 // Code inside five days pays 10/5 once, five-day boundary and old account do not.
 await who(owner);const other=await mk();const code=(await op('code',{id:other})).code;
 await who(old);assert.equal((await op('join',{code})).newcomer_reward,false);
 await who(dog);assert.equal((await op('join',{code})).newcomer_reward,true);
 await reset();assert.equal(await coins(dog),10500);assert.equal(await coins(owner),10900);
 await who(owner);const third=await mk();const more=(await op('code',{id:third})).code;
 await who(dog);assert.equal((await op('join',{code:more})).newcomer_reward,false);
 await reset();assert.equal(await coins(dog),10500);

 // Verified link attribution is immutable and exact. Doing nothing after signup pays nothing.
 await who(owner);const originTrip=await mk(),origin=(await link(originTrip,2)).token;
 await reset();const evidence=await get('select evidence from bowen_private.referral_validate_travel_signup($1)',[origin]);
 await db.query("insert into bowen_private.referral_signup_origins(new_user,channel,inviter_id,evidence) values($1,'travel',$2,$3)",[ghost,owner,evidence]);
 assert.equal(await coins(ghost),10000);
 await who(ghost);assert.equal((await join(origin)).newcomer_reward,true);
 await reset();assert.equal(await coins(ghost),10500);

 // Member save is free; insufficient non-member leaves no membership or credit mutation.
 await db.query("insert into public.memberships values($1,now()-interval '1 day',now()+interval '1 day',null)",[owner]);
 await who(owner);const freeTrip=await mk(),free=(await link(freeTrip,null)).token;
 await who(bob);assert.equal((await join(free)).charged,false);
 await reset();await db.exec('delete from public.memberships');
 await db.query('update bowen_private.credit_accounts set balance=0 where user_id=$1',[owner]);
 await who(cat);assert.equal((await join(free)).status,'sharer_insufficient');
 assert.equal((await op('get',{id:freeTrip})).status,'missing');
 console.log('PASS: travel actual migrations, pending friend, membership, first-save charge, quota, age, replay, attribution.');
}finally{await db.close();}
