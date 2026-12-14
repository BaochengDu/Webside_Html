import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import pg from 'pg';
const addr={host:'127.0.0.1',port:55547,user:'checkintest',database:'postgres'};
const [admin,a,b]=[0,1,2].map(()=>new pg.Client(addr));
const actor='11111111-1111-1111-1111-111111111111';
const run=c=>c.query('select public.bowen_daily_checkin() result').then(r=>r.rows[0].result);
const waitForContention=async(pid)=>{
  for(let i=0;i<100;i++){
    const rows=(await admin.query("select wait_event_type from pg_stat_activity where pid=$1",[pid])).rows;
    if(rows[0]?.wait_event_type==='Lock')return;
    await new Promise(r=>setTimeout(r,10));
  }
  throw new Error("contender never waited on wallet lock");
};
try{
 await Promise.all([admin.connect(),a.connect(),b.connect()]);
 await admin.query(await readFile(new URL('daily-checkin-fixture.sql',import.meta.url),'utf8'));
 await admin.query(await readFile(new URL('../supabase/migrations/20261214133000_daily_checkin.sql',import.meta.url),'utf8'));
 await admin.query('update bowen_private.daily_checkin_config set enabled=true');
 for(const client of [a,b]){
  await client.query("set role authenticated; set statement_timeout='4s'");
  await client.query("select set_config('request.jwt.claim.sub',$1,false)",[actor]);
 }
 await a.query('begin');
 assert.equal((await run(a)).status,'claimed');
 const pending=run(b);await waitForContention(b.processID);
 await a.query('commit');
 assert.equal((await pending).status,'already_claimed');
 const wallet=await admin.query('select balance from bowen_private.credit_accounts where user_id=$1',[actor]);
 assert.equal(+wallet.rows[0].balance,5);
 const changes=await admin.query("select count(*) n from bowen_private.credit_events where user_id=$1 and kind='daily_checkin'",[actor]);
 assert.equal(+changes.rows[0].n,1);
 console.log('PASS: real PostgreSQL, independent authenticated sessions, actual wallet lock contention, one award and ledger row');
}finally{await Promise.all([admin.end(),a.end(),b.end()]);}
