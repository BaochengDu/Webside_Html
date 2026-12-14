import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '@electric-sql/pglite';
const load=(p)=>readFile(new URL(p,import.meta.url),'utf8');
const db=new PGlite();
const a='11111111-1111-1111-1111-111111111111',b='22222222-2222-2222-2222-222222222222',c='33333333-3333-3333-3333-333333333333',d='44444444-4444-4444-4444-444444444444';
const origin=Date.parse('2026-12-14T16:00:00Z');
const instant=n=>new Date(origin+(n-1)*86400000).toISOString();
const run=async(p,time)=>(await db.query("select bowen_private.daily_checkin_at($1,$2::timestamptz) result",[p,time])).rows[0].result;
try{
 await db.exec(await load('daily-checkin-fixture.sql'));
 await db.exec(await load('../supabase/migrations/20261214133000_daily_checkin.sql'));
 // One second apart across Beijing midnight (but the same UTC day).
 const first=await run(a,'2026-12-14T15:59:59Z');
 assert.equal(first.day,'2026-12-14');assert.equal(first.award_cents,5);assert.equal(first.streak,1);
 let total=5;
 for(let n=2;n<=31;n++){
  const r=await run(a,instant(n-1));
  assert.equal(r.status,'claimed');assert.equal(r.streak,n);
  const amount=n<7?5:n===30?1100:100;
  assert.equal(r.award_cents,amount);total+=amount;
  const replay=await run(a,instant(n-1));
  assert.equal(replay.status,'already_claimed');assert.equal(replay.award_cents,0);
 }
 assert.equal((await run(a,instant(29))).status,'unavailable'); // clock rolled back.
 const restart=await run(a,instant(32));assert.equal(restart.streak,1);assert.equal(restart.award_cents,5);total+=5;
 for(let n=2;n<=30;n++){
  const r=await run(a,instant(n+31));assert.equal(r.streak,n);
  const amount=n<7?5:100;assert.equal(r.award_cents,amount);total+=amount;
 }
 const wallet=(await db.query("select balance,tool_fraction_quanta from bowen_private.credit_accounts where user_id=$1",[a])).rows[0];
 assert.equal(+wallet.balance,total);assert.equal(+wallet.tool_fraction_quanta,123);
 assert.equal(+(await db.query('select sum(delta)::int total from bowen_private.credit_events where user_id=$1',[a])).rows[0].total,total);
 assert.equal((await run(b,instant(62))).status,'limit');
 assert.equal((await db.query('select * from bowen_private.daily_checkins where user_id=$1',[b])).rows.length,0);
 assert.equal((await run(c,instant(63))).status,'login');
 assert.equal((await run(d,instant(63))).status,'unavailable');
 await db.exec("set role anon");await assert.rejects(db.query('select public.bowen_daily_checkin()'),/permission denied/);
 await db.exec("set role authenticated");
 await assert.rejects(run(a,instant(64)),/permission denied/);
 await assert.rejects(db.query('select * from bowen_private.daily_checkins'),/permission denied/);
 const noAuth=await db.query('select public.bowen_daily_checkin() result');assert.equal(noAuth.rows[0].result.status,'login');
 await db.exec('reset role');await db.query("update bowen_private.credit_accounts set balance=0 where user_id=$1",[b]);
 await db.exec("set role authenticated;set request.jwt.claim.sub='22222222-2222-2222-2222-222222222222';");
 assert.equal((await db.query('select public.bowen_daily_checkin() result')).rows[0].result.status,'disabled');
 await assert.rejects(db.query('update bowen_private.daily_checkin_config set enabled=true'),/permission denied/);
 await db.exec('reset role; update bowen_private.daily_checkin_config set enabled=true; set role authenticated');
 assert.equal((await db.query('select public.bowen_daily_checkin() result')).rows[0].result.status,'claimed');
 assert.equal((await db.query('select public.bowen_daily_checkin() result')).rows[0].result.status,'already_claimed');
 await db.exec("reset role");
 await db.query("insert into bowen_private.credit_events(user_id,delta,kind) values($1,-100,'calendar_sync')",[a]);
 await assert.rejects(db.query("insert into bowen_private.credit_events(user_id,delta,kind) values($1,1,'invalid')",[a]),/check constraint/);
 console.log('PASS: Beijing midnight, reward curve, one-time bonus, gap reset, replay, rollback, precise fractions, existing ledger types, security');
}finally{await db.close();}
