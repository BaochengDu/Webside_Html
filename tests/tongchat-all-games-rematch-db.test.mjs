import assert from 'node:assert/strict';
import {test} from 'node:test';
import {readFileSync} from 'node:fs';
import {PGlite} from '@electric-sql/pglite';
const base=readFileSync(new URL('../supabase/migrations/20261216004600_tong_online_games.sql',import.meta.url),'utf8');
const migration=readFileSync(new URL('../supabase/migrations/20261216023500_tong_game_rematches.sql',import.meta.url),'utf8');
const presence=readFileSync(new URL('../supabase/migrations/20261223182300_online_game_presence_and_forfeit.sql',import.meta.url),'utf8');
const [A,B,C,D,E]=[1,2,3,4,5].map(i=>'00000000-0000-4000-8000-00000000000'+i);
const ROOM='00000000-0000-4000-8000-000000000099';
const priorState={game:'landlord',players:3,status:'won',winner:0,winningSide:'landlord',landlord:0,ply:7};
const priorRank={eligible:true,deltas:[14,0,0],ratings:[14,0,0]};
async function init(access){
 const db=new PGlite();
 await db.exec('create role anon;create role authenticated;create role service_role;'+base+migration+presence);
 await db.query('insert into public.tong_game_rooms(id,code,game,seats,users,phase,access,revision,state,rank_result) values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)',
 [ROOM,'ABCDEFG12345','landlord',3,[A,B,C],'won',access,4,JSON.stringify(priorState),JSON.stringify(priorRank)]);
 return db;
}
const call=async(db,actor,action,options={})=>
 (await db.query('select public.tong_game_rematch($1::uuid,$2::text,$3::jsonb) as response',
 [actor,action,JSON.stringify({...action==='match'?{game:'landlord',seats:3,code:'MATCH1234567'}:{room:ROOM,code:'READY1234567'},...options})])).rows[0].response;
const history=async(db)=>{
 const {rows}=await db.query('select users,revision,state,rank_result from public.tong_game_rooms where id=$1',[ROOM]);
 assert.deepEqual(rows[0],{users:[A,B,C],revision:4,state:priorState,rank_result:priorRank});
};

test('three ready seats have one new private room, recheck and duplicate ready are idempotent',async()=>{
 const db=await init('private');
 try{
  assert.deepEqual(await call(db,A,'status'),{ready:[false,false,false],present:[true,true,true],target:null,solo:false});
  assert.deepEqual((await call(db,A,'ready')).ready,[true,false,false]);
  assert.deepEqual((await call(db,B,'ready')).ready,[true,true,false]);
  const [one,two]=await Promise.all([call(db,C,'ready',{code:'ABCDEFG12345'}),call(db,C,'ready')]);
  assert(one.target&&one.target!==ROOM);assert.equal(one.target,two.target);
  assert.equal((await call(db,A,'status')).target,one.target);
  assert.equal((await call(db,D,'status')).error,'missing');
  const {rows}=await db.query('select access,users,phase,code from public.tong_game_rooms where id=$1',[one.target]);
  assert.equal(rows[0].access,'private');assert.equal(rows[0].phase,'lobby');assert.deepEqual(rows[0].users,[A,B,C]);
  assert.notEqual(rows[0].code,'ABCDEFG12345');
  await history(db);
 }finally{await db.close();}
});

test('public fill requires two ready and one departure; preserves the exact vacant seat',async()=>{
 const db=await init('public');
 try{
  await call(db,A,'ready');
  await call(db,B,'leave');
  assert.deepEqual((await call(db,C,'status')).present,[true,false,true]);
  const fallback=await call(db,D,'match');
  assert.deepEqual(fallback.users,[D]);assert.equal((await call(db,A,'status')).target,null);
  await call(db,C,'ready');
  const next=await call(db,E,'match',{code:'MATCH1234568'});
  assert.deepEqual(next.users,[A,E,C]);assert.notEqual(next.id,ROOM);assert.equal(next.access,'public');
  assert.equal((await call(db,A,'status')).target,next.id);
  assert.equal((await call(db,C,'status')).target,next.id);
  assert.equal((await call(db,B,'status')).target,null);
  assert.equal((await call(db,E,'match')).id,next.id);
  await db.query('select public.tong_game_op($1::uuid,$2::text,$3::jsonb)',[E,'start',JSON.stringify({room:next.id,revision:next.revision,state:{game:'landlord',players:3,status:'playing',ply:0,turn:0}})]);
  assert.equal((await call(db,E,'match')).id,next.id); // HTTP retry after automatic start
  await history(db);
 }finally{await db.close();}
});

test('private vacancy stays private, and two exits tell only the remaining player to confirm',async()=>{
 const db=await init('private');
 try{
  await call(db,A,'ready');await call(db,B,'ready');await call(db,C,'leave');
  assert.equal((await call(db,C,'ready')).error,'turn');
  assert.deepEqual((await call(db,D,'match')).users,[D]);
  const last=await call(db,B,'leave');assert.equal(last.solo,false);
  const only=await call(db,A,'status');
  assert.deepEqual(only,{ready:[true,false,false],present:[true,false,false],target:null,solo:true});
  assert.deepEqual(await call(db,null,'status'),{error:'login'});
  const {rows}=await db.query("select has_function_privilege('authenticated','public.tong_game_rematch(uuid,text,jsonb)','execute') as viewer,has_function_privilege('service_role','public.tong_game_rematch(uuid,text,jsonb)','execute') as server");
  assert.deepEqual(rows[0],{viewer:false,server:true});
 }finally{await db.close();}
});

test('expired ready tables cannot backfill, and an already queued user never gets double-seated',async()=>{
 const db=await init('public');
 try{
  const fresh=await call(db,D,'match');
  await call(db,A,'ready');await call(db,B,'leave');await call(db,C,'ready');
  assert.equal((await call(db,D,'match')).id,fresh.id);
  assert.equal((await call(db,A,'status')).target,null);
  await db.query("update public.tong_game_rematches set expires_at=clock_timestamp()-interval '1 second' where source_room=$1",[ROOM]);
  assert.deepEqual(await call(db,A,'status'),{error:'missing'});
  assert.deepEqual(await call(db,A,'ready'),{error:'missing'});
  const next=await call(db,E,'match',{code:'MATCH1234568'});
  assert.equal(next.id,fresh.id);assert.deepEqual(next.users,[D,E]);
 }finally{await db.close();}
});
const ROOM2='00000000-0000-4000-8000-000000000098';
async function finished(db,id,game,seats,users,access='private'){
 const prior={game,players:seats,status:'draw',ply:4};
 await db.query('insert into public.tong_game_rooms(id,code,game,seats,users,phase,access,revision,state) values($1,$2,$3,$4,$5,$6,$7,$8,$9)',
  [id,id===ROOM?'ABCDEFG12345':'MIXGAMES1234',game,seats,users,'draw',access,4,JSON.stringify(prior)]);
}
async function database(){
 const db=new PGlite();
 await db.exec('create role anon;create role authenticated;create role service_role;'+base+migration+presence);
 return db;
}

test('each two-person game supports same-seat private rematch; readiness arrays have length two',async()=>{
 const db=await database();
 try{
  const games=['gomoku','memory','connect4','tictactoe','reversi'];
  for(const [index,game] of games.entries()){
   const source='00000000-0000-4000-8000-00000000008'+index;
   await db.query("insert into public.tong_game_rooms(id,code,game,seats,users,phase,access,revision,state) values($1,$2,$3,2,$4,'won','private',4,$5)",
    [source,'TESTROOM000'+index,game,[A,B],JSON.stringify({game,players:2,status:'won',winner:0,ply:5})]);
   assert.deepEqual(await call(db,A,'status',{room:source}),{ready:[false,false],present:[true,true],target:null,solo:false});
   assert.deepEqual((await call(db,B,'ready',{room:source})).ready,[false,true]);
   const result=await call(db,A,'ready',{room:source});
   assert.notEqual(result.target,source);
   const {rows}=await db.query('select access,users,game,seats from public.tong_game_rooms where id=$1',[result.target]);
   assert.deepEqual(rows[0],{access:'private',users:[A,B],game,seats:2});
  }
 }finally{await db.close();}
});

test('after one exit in a two-player room, matchmaking waits for the survivor’s explicit request',async()=>{
 const db=await database();
 try{
  await finished(db,ROOM,'reversi',2,[A,B],'public');
  await call(db,A,'ready');await call(db,B,'leave');
  assert.deepEqual(await call(db,A,'status'),{ready:[true,false],present:[true,false],target:null,solo:true});
  const match={game:'reversi',seats:2,code:'MATCH1234567'};
  const other=await call(db,C,'match',match);
  assert.deepEqual(other.users,[C]);
  await call(db,A,'leave');
  const confirmed=await call(db,A,'match',match);
  assert.equal(confirmed.id,other.id);
  assert.deepEqual(confirmed.users,[C,A]);
  assert.deepEqual((await db.query('select users from public.tong_game_rooms where id=$1',[ROOM])).rows[0].users,[A,B]);
 }finally{await db.close();}
});

test('public three-player backfill is confined to the correct game and seat count',async()=>{
 const db=await database();
 try{
  await finished(db,ROOM,'memory',3,[A,B,C],'public');
  await finished(db,ROOM2,'gomoku',3,[A,B,C],'public');
  for(const room of [ROOM,ROOM2]){
   await call(db,A,'ready',{room});
   await call(db,C,'ready',{room});
   await call(db,B,'leave',{room});
  }
  const two=await call(db,D,'match',{game:'memory',seats:2,code:'MATCH1234560'});
  assert.deepEqual(two.users,[D]);
  const three=await call(db,D,'match',{game:'memory',seats:3,code:'MATCH1234561'});
  assert.deepEqual(three.users,[A,D,C]);
  assert.equal((await call(db,A,'status')).target,three.id);
  assert.equal((await call(db,A,'status',{room:ROOM2})).target,null);
  const other=await call(db,E,'match',{game:'gomoku',seats:3,code:'MATCH1234562'});
  assert.deepEqual(other.users,[A,E,C]);
  for(const [game,seats] of [['landlord',2],['reversi',3],['oops',2],['gomoku',4],['memory','injection']]){
   assert.deepEqual(await call(db,D,'match',{game,seats,code:'MATCH1234563'}),{error:'invalid'});
  }
 }finally{await db.close();}
});
