import assert from 'node:assert/strict';
import {test} from 'node:test';
import {readFileSync} from 'node:fs';
import {PGlite} from '@electric-sql/pglite';
import {newGame} from '../lib/online-board.mjs';
import {newLandlord,landlordCombo,landlordBeats} from '../lib/online-landlord.mjs';
import {landlordHints} from '../lib/online-landlord-hints.mjs';
import {advanceOffline,applyForfeitOutcome} from '../lib/online-resilience.mjs';
import {clientRoom} from '../api/_private/online-games.mjs';
const base=readFileSync(new URL('../supabase/migrations/20261216004600_tong_online_games.sql',import.meta.url),'utf8');
const migration=readFileSync(new URL('../supabase/migrations/20261223182300_online_game_presence_and_forfeit.sql',import.meta.url),'utf8');
const ids=[1,2,3,4].map(i=>'00000000-0000-4000-8000-00000000000'+i);
const room='00000000-0000-4000-8000-000000000099';
async function fixture(game='tictactoe',seats=2){
 const db=new PGlite();
 await db.exec('create role anon;create role authenticated;create role service_role;'+base+migration);
 const state=game==='landlord'?newLandlord('fixture'):newGame(game,seats);
 state.turn=1;state.ply=5;
 await db.query('insert into tong_game_rooms(id,code,game,seats,users,phase,state,revision,presence) values($1,$2,$3,$4,$5,\'playing\',$6,10,$7)',[room,'TESTGAME1234',game,seats,ids.slice(0,seats),JSON.stringify(state),JSON.stringify(Object.fromEntries(ids.slice(0,seats).map(id=>[id,new Date().toISOString()])))]);
 const call=async(actor,op,p={})=>(await db.query('select tong_game_op($1::uuid,$2::text,$3::jsonb) as r',[actor,op,JSON.stringify({room,...p})])).rows[0].r;
 const age=async(seat,seconds)=>db.query("update tong_game_rooms set presence=jsonb_set(presence,array[$1::text],to_jsonb(clock_timestamp()-($2::text||' seconds')::interval),true) where id=$3",[ids[seat],seconds,room]);
 return {db,call,age,state};
}
test('20-second disconnect, legal automatic move, stale rejection and reconnect within 120 seconds',async()=>{
 const f=await fixture();try{
  await f.age(1,30);let r=await f.call(ids[0],'get');assert.deepEqual(r.disconnected,[1]);assert.deepEqual(r.forfeits,[]);
  const move=advanceOffline(r);assert.equal(move.action,'auto_move');assert.equal(move.state.ply,6);
  const n=await f.call(ids[0],move.action,{revision:r.revision,state:move.state});assert.equal(n.phase,'playing');assert.equal(n.state.ply,6);
  assert.equal((await f.call(ids[0],move.action,{revision:r.revision,state:move.state})).error,'stale');
  let re=await f.call(ids[1],'get');assert.deepEqual(re.disconnected,[]);assert.deepEqual(re.forfeits,[]);
  assert.equal((await f.call(ids[1],'resume',{game:'tictactoe'})).id,room);
  assert.equal((await f.call(ids[3],'resume',{game:'tictactoe'})).error,'missing');
 }finally{await f.db.close();}
});
test('timeout assessed before reconnect and manual resignation forces loss; rank once',async()=>{
 const f=await fixture();try{
  await f.age(1,130);let r=await f.call(ids[1],'get');assert.deepEqual(r.forfeits,[1]);
  assert.equal((await f.call(ids[1],'move',{revision:r.revision,state:r.state})).error,'turn');
  const force=advanceOffline(r);assert.equal(force.action,'settle_forfeit');assert.equal(force.state.winner,0);
  let n=await f.call(ids[0],force.action,{revision:r.revision,state:force.state});assert.equal(n.phase,'won');assert.deepEqual(n.rank_result.forfeit_seats,[1]);
  assert(n.rank_result.deltas[1]<=0);const old=n.rank_result;
  assert.equal((await f.call(ids[0],force.action,{revision:r.revision,state:force.state})).error,'stale');
  assert.deepEqual((await f.call(ids[0],'get')).rank_result,old);
 }finally{await f.db.close();}
 const q=await fixture();try{const r=await q.call(ids[1],'resign');assert.deepEqual(r.forfeits,[1]);assert.equal(advanceOffline(r).state.winner,0);}finally{await q.db.close();}
});
test('all six games retain legal AI moves and only project own cards',()=>{
 for(const game of ['gomoku','tictactoe','connect4','reversi','memory','landlord']){
  let state=game==='landlord'?newLandlord('test'):newGame(game,2);
  const row={id:room,game,users:ids.slice(0,state.players),phase:'playing',state,revision:7,seats:state.players,disconnected:[state.turn],forfeits:[]};
  const step=advanceOffline(row);assert.equal(step?.action,'auto_move',game);assert.equal(step.state.ply,1);
  const view=clientRoom(row,ids[0]);assert(!('users' in view));assert(!('presence' in view));
  if(game==='landlord')assert(!('hands' in view.state));
  if(game==='memory')assert(!('cards' in view.state));
 }
});
test('forfeited farmer never gets nominal win: keep remaining teammate as winner',()=>{
 const n=applyForfeitOutcome({game:'landlord',players:3,status:'won',winner:1,landlord:0,winningSide:'farmers',ply:10},[1]);
 assert.equal(n.winner,2);assert.deepEqual(n.forfeitSeats,[1]);
});
test('hints cycle rank-distinct legal suggestions; no illegal reply or duplicate',()=>{
 for(let i=0;i<100;i++){const s=newLandlord('seed'+i);for(const h of s.hands){
  for(const prev of [null,landlordCombo([0]),landlordCombo([0,1]),landlordCombo([0,1,2,3])]){
   const hints=landlordHints(h,prev);const keys=hints.map(c=>c.map(n=>n<52?Math.floor(n/4)+3:n-36).sort((a,b)=>a-b).join(','));
   assert.equal(new Set(keys).size,keys.length);
   assert(hints.every(c=>c.every(n=>h.includes(n))&&landlordBeats(landlordCombo(c),prev)));
  }
 }}
});
