// Run from repo root with @electric-sql/pglite installed as a dev test dependency.
import test from 'node:test';import assert from 'node:assert/strict';import {readFile} from 'node:fs/promises';
const m=process.env.PGLITE_MODULE||'@electric-sql/pglite';
const {PGlite}=await import(m);
const C={
 a:'00000000-0000-4000-8000-000000000001',b:'00000000-0000-4000-8000-000000000002',
 c:'00000000-0000-4000-8000-000000000003',d:'00000000-0000-4000-8000-000000000004',
 e:'00000000-0000-4000-8000-000000000005',f:'00000000-0000-4000-8000-000000000006',
 g:'00000000-0000-4000-8000-000000000007',t:'00000000-0000-4000-8000-000000000099'
};
const hex=n=>String(n).repeat(64);
test('actual migration: disable by default, one proof, verified atomic wallet awards, secure origin/race invariants',async()=>{
 const db=new PGlite();
 try{
 await db.exec(`
 create role anon;create role authenticated;create role service_role;create role supabase_auth_admin;
 create schema auth;create schema bowen_private;create schema bowen_signup_private;
 create table auth.users(id uuid primary key,email text,created_at timestamptz not null default now(),
    email_confirmed_at timestamptz,banned_until timestamptz,raw_app_meta_data jsonb);
 create table public.profiles(id uuid primary key);
 create table bowen_private.credit_accounts(user_id uuid primary key references public.profiles(id),balance bigint not null default 0 check(balance between 0 and 1000000000000), tool_fraction_quanta numeric not null default 0);
 create table bowen_private.credit_jobs(user_id uuid,cost bigint,status text);
 create table bowen_private.precise_tool_jobs(user_id uuid,held numeric,status text);
 create table bowen_private.credit_events(id uuid primary key default gen_random_uuid(),user_id uuid references bowen_private.credit_accounts,delta bigint,kind text check(kind in ('welcome','calendar_sync','credit_transfer_send')),note text);
 create table bowen_signup_private.tickets(digest text primary key,issued timestamptz not null default now());
 create function bowen_private.credit_transfer_fits(peer uuid,cents bigint) returns boolean language sql set search_path='' as $$
  select ((a.balance::numeric+cents+coalesce((select sum(cost) from bowen_private.credit_jobs where user_id=peer and status='pending'),0))*360000000000+
     a.tool_fraction_quanta+coalesce((select sum(held) from bowen_private.precise_tool_jobs where user_id=peer and status='in_progress'),0))
   <=360000000000000000000000 from bowen_private.credit_accounts a where a.user_id=peer$$;
 create function bowen_private.fixture_profile() returns trigger language plpgsql as $$begin insert into public.profiles values(new.id);return new;end$$;
 create trigger aa_fixture_profile after insert on auth.users for each row execute function bowen_private.fixture_profile();
 create function bowen_private.grant_after_auth_confirm() returns trigger language plpgsql as $$begin
  if new.email_confirmed_at is not null then insert into bowen_private.credit_accounts(user_id,balance) values(new.id,10000) on conflict do nothing;end if;
  return new;end$$;
 create trigger bowen_welcome_credit after insert or update of email_confirmed_at on auth.users for each row execute function bowen_private.grant_after_auth_confirm();
 `);
 await db.exec(await readFile('supabase/migrations/20261214132000_referral_rewards.sql','utf8'));
 const val=async(sql,args=[])=>Object.values((await db.query(sql,args)).rows[0]||{})[0];
 const auth=(id,email,confirmed=false,app=null)=>db.query('insert into auth.users(id,email,email_confirmed_at,raw_app_meta_data) values($1,$2,case when $3 then now() end,$4)',[id,email,confirmed,app]);
 const confirm=id=>db.query('update auth.users set email_confirmed_at=now() where id=$1',[id]);
 const mint=id=>val('select public.bowen_referral_link($1)',[id]);
 const proof=(id,d)=>val('select public.bowen_referral_proof($1,$2)',[id,d]);
 const receipt=id=>val('select public.bowen_referral_registration_status($1)',[id]);
 const issue=async(proof,channel,token)=>{
  const digest=await val("select encode(sha256(convert_to($1,'UTF8')),'hex')",[proof]);
  await db.query('insert into bowen_signup_private.tickets(digest) values($1)',[digest]);
  return val('select public.bowen_referral_attach_signup_ticket($1,$2,$3)',[digest,channel,token]);
 };
 const hook=(id,ticket,extra={})=>val('select public.bowen_signup_captcha_hook($1)',[{user:{id,user_metadata:{bowen_signup_ticket:ticket,...extra}}}]);
 const wallet=id=>val('select balance::text from bowen_private.credit_accounts where user_id=$1',[id]);
 await auth(C.a,'inviter@example.test',true);await auth(C.b,'other@example.test',true);
 assert.deepEqual(await mint(C.a),{status:'disabled'});
 assert.equal(await proof(C.a,hex(5)),'disabled');
 await db.exec('update bowen_private.referral_config set generic_registration_enabled=true,screenshot_enabled=true');
 const link=await mint(C.a);assert.match(link.token,/^[a-f0-9]{32}$/);assert.deepEqual(await mint(C.a),link);
 assert.equal((await val('select public.bowen_referral_preview($1)',[link.token])).visit_enabled,false);
 assert.equal(await proof(C.a,hex(5)),'awarded');assert.equal(await proof(C.a,hex(6)),'already');
 await mint(C.b);assert.equal(await proof(C.b,hex(5)),'already_proof');assert.equal(await wallet(C.b),'10000');
 assert.equal(await wallet(C.a),'10100');
 assert.equal(await issue(hex(3),'generic',link.token),'bound');
 assert.ok((await hook(C.c,hex(2))).error);
 assert.deepEqual(await hook(C.c,hex(3),{tong_referral:{type:'travel',token:hex(4)}}),{});
 assert.ok((await hook(C.c,hex(3))).error);
 await auth(C.c,'new@example.test');
 assert.equal(await wallet(C.c),undefined);assert.equal((await receipt(C.c)).status,'not_eligible');
 assert.equal(await val("select bowen_private.referral_award_new_registration($1,$2,'travel',$3)",[C.c,C.b,C.t]),'missing');
 await confirm(C.c);
 assert.equal(await wallet(C.c),'10500');assert.equal(await wallet(C.a),'11100');
 assert.deepEqual(await receipt(C.c),{status:'awarded',coins:5});await confirm(C.c);
 assert.equal(await wallet(C.c),'10500');assert.equal(await wallet(C.a),'11100');

 // The same already-created account may spend a new CAPTCHA ticket but
 // cannot attach invitation provenance retroactively.
 assert.equal(await issue(hex(7),'generic',link.token),'bound');assert.deepEqual(await hook(C.b,hex(7)),{});
 assert.equal((await receipt(C.b)).status,'missing');
 // The inviter cannot register/claim a referral typed in their own metadata.
 assert.equal(await issue(hex(8),'generic',link.token),'bound');assert.deepEqual(await hook(C.a,hex(8)),{});
 assert.equal((await receipt(C.a)).status,'missing');

 // Test the exact travel callback contract. Legitimate travel signup grants
 // nothing at verification and pays together only on the trusted save helper.
 await db.exec(`create function bowen_private.referral_validate_travel_signup(text)
     returns table(inviter_id uuid,evidence uuid) language sql as $$select '${C.b}'::uuid,'${C.t}'::uuid where $1='traveltesttoken1234567890abcdefg'$$;`);
 const travelToken='traveltesttoken1234567890abcdefg';assert.equal(travelToken.length,32);
 assert.equal(await issue(hex(4),'travel',travelToken),'bound');assert.deepEqual(await hook(C.d,hex(4)),{});
 await auth(C.d,'travel@example.test');await confirm(C.d);
 assert.equal(await wallet(C.d),'10000');assert.equal(await wallet(C.b),'10000');
 assert.deepEqual(await receipt(C.d),{status:'awaiting_travel_save'});
 assert.equal(await val("select bowen_private.referral_award_new_registration($1,$2,'travel',$3)",[C.d,C.b,C.t]),'awarded');
 assert.equal(await val("select bowen_private.referral_award_new_registration($1,$2,'travel',$3)",[C.d,C.b,C.t]),'already');
 assert.equal(await wallet(C.d),'10500');assert.equal(await wallet(C.b),'11000');

 // A legacy hold leaves insufficient refund headroom for the inviter. The
 // other Wallet and claim remain untouched; verification itself still succeeds.
 await db.query('update bowen_private.credit_accounts set balance=999999999000 where user_id=$1',[C.a]);
 await db.query("insert into bowen_private.credit_jobs values($1,1,'pending')",[C.a]);
 assert.equal(await issue(hex(9),'generic',link.token),'bound');assert.deepEqual(await hook(C.e,hex(9)),{});
 await auth(C.e,'capacity@example.test');await confirm(C.e);
 assert.deepEqual(await receipt(C.e),{status:'capacity'});assert.equal(await wallet(C.e),'10000');assert.equal(await wallet(C.a),'999999999000');
 await db.query('delete from bowen_private.credit_jobs where user_id=$1',[C.a]);
 assert.deepEqual(await receipt(C.e),{status:'awarded',coins:5});
 assert.equal(await wallet(C.e),'10500');assert.equal(await wallet(C.a),'1000000000000');
 await auth(C.f,'owner-test@accounts.invalid',true,{bowen_owner_create_v1:true});
 assert.equal((await mint(C.f)).status,'not_eligible');
 await auth(C.g,'ordinary@example.test');await confirm(C.g);
 assert.deepEqual(await receipt(C.g),{status:'missing'});
 assert.equal(await val("select count(*)::int from bowen_private.credit_events where kind='referral_registration_new'"),3);
 assert.equal(await val("select count(*)::int from bowen_private.credit_events where kind='referral_registration_inviter'"),3);
 assert.equal(await val("select count(*)::int from bowen_private.credit_events where kind='referral_share_proof'"),1);
 assert.equal(await val("select has_function_privilege('authenticated','public.bowen_referral_proof(uuid,text)','EXECUTE')"),false);
 assert.equal(await val("select has_function_privilege('service_role','bowen_private.referral_award_new_registration(uuid,uuid,text,uuid)','EXECUTE')"),false);
 assert.equal(await val("select has_function_privilege('supabase_auth_admin','public.bowen_signup_captcha_hook(jsonb)','EXECUTE')"),true);

 await db.exec(await readFile('supabase/migrations/20261215140000_referral_verified_visits.sql','utf8'));
 const hash=n=>n.toString(16).padStart(64,'0');
 const visit=async(browser,ticket,actor=null,preIssue=true)=>{
  if(preIssue)await db.query('insert into bowen_signup_private.tickets(digest) values($1)',[hash(ticket)]);
  return val('select public.bowen_referral_verified_visit($1,$2,$3,$4)',[link.token,hash(browser),hash(ticket),actor]);
 };
 await db.query("update bowen_private.credit_accounts set balance=20000 where user_id=$1",[C.a]);
 const start=+(await wallet(C.a));
 assert.equal(await visit(101,201),'disabled');
 await db.exec('update bowen_private.referral_config set visit_enabled=true');
 assert.equal(await visit(101,201,null,false),'awarded');
 assert.equal(await visit(102,201,null,false),'invalid');
 assert.equal(await visit(101,202),'already');
 assert.equal(await visit(102,203,C.a),'not_eligible');
 assert.equal(await visit(102,204,C.b),'awarded');
 assert.equal(await visit(103,205,C.b),'already');
 for(let n=0;n<8;n++)assert.equal(await visit(110+n,220+n),'awarded');
 assert.equal(await visit(999,998),'limited');
 assert.equal(await wallet(C.a),String(start+1000));
 await db.exec('set role anon');await assert.rejects(visit(1000,1001,null,false),/permission denied/);await db.exec('reset role');
 }finally{await db.close();}
});
