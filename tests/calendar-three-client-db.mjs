import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
const {PGlite}=await import(process.env.PGLITE??'@electric-sql/pglite');
const db=new PGlite();
const a='11111111-1111-1111-1111-111111111111',b='22222222-2222-2222-2222-222222222222';
try{
 await db.exec(`
 create role anon;create role authenticated;create role service_role;
 create schema auth;create schema bowen_private;
 create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
 create table profiles(id uuid primary key,username text);
 create table bowen_private.credit_accounts(user_id uuid primary key,balance bigint);
 create table bowen_private.credit_events(user_id uuid,delta bigint,kind text,note text,
   constraint credit_events_kind_check check(kind in ('credit')));
 create table bowen_private.ai_chat_history(owner_id uuid,peer text,id uuid,body text,mine bool);
 insert into auth.users values('${a}',now()),('${b}',now());
 insert into profiles values('${a}','a'),('${b}','b');`);
 for(const file of ['20261213115000_calendar_memos.sql','20261213143800_calendar_auto_sync.sql']){
  await db.exec(await readFile(new URL('../supabase/migrations/'+file,import.meta.url),'utf8'));
 }
 await db.exec('update bowen_private.calendar_cloud_config set enabled=true');
 const call=async(op,p,who=a,version='auto')=>(await db.query('select public.bowen_calendar_'+version+'($1,$2,$3::jsonb) val',
 [who,op,JSON.stringify(p)])).rows[0].val;
 const t={id:'r',title:'白班',body:'',time:'',remind:false};
 const row=(id,title,color)=>({id,date:'2026-12-20',title,body:'',time:'',remind:false,...(color===undefined?{}:{color})});
 const ids={notes:['r','s'],templates:['r']};
 assert.equal((await call('sync_pull',{ids})).status,'inactive');
 await db.query("insert into bowen_private.calendar_cloud(user_id,expires_at,rev,data) values($1,now()+interval '1 month',1,$2)",[a,JSON.stringify({notes:[row('r','旧班次','blue')],templates:[t]})]);
 const push=(rev,notes,deleted=[])=>call('sync_push',{rev,data:{notes,templates:[t]},deleted:{notes:deleted,templates:[]}});
 const r=await push(1,[row('r','旧班次','blue'),row('s','新班次','pink')]);
 assert.equal(r.rev,2);
 const removed=await push(2,[row('s','新班次','pink')],['r']);assert.equal(removed.rev,3);
 assert.equal((await push(2,[row('r','离线旧版')])).status,'conflict');
 const pull=await call('sync_pull',{ids});
 assert.deepEqual(pull.deleted,{notes:['r'],templates:[]});assert.equal(pull.data.templates[0].id,'r');
 await call('put',{rev:3,data:{notes:[row('r','离线旧版'),row('s','新班次')],templates:[t]}},a,'cloud');
 const web=await call('get',{},a,'cloud');assert.equal(web.data.notes.length,1);assert.equal(web.data.notes[0].color,'pink');
 assert.equal((await call('sync_pull',{ids},b)).status,'inactive');
 await db.exec('set role authenticated');await assert.rejects(call('sync_pull',{ids}),/permission denied/);await db.exec('reset role');
 assert.equal((await db.query('select count(*)::int n from bowen_private.credit_events')).rows[0].n,0);
 console.log('PASS: active entitlement, new-device read, CAS, cross-client deletion, legacy writes, Web colors, no charges');
}finally{await db.close();}
