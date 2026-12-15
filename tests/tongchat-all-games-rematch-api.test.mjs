import assert from 'node:assert/strict';
import {test} from 'node:test';
import {createGamesHandler} from '../api/_private/online-games.mjs';

const actor='00000000-0000-4000-8000-000000000001';
const room='00000000-0000-4000-8000-000000000091';
const target='00000000-0000-4000-8000-000000000092';
const other='00000000-0000-4000-8000-000000000002';
const third='00000000-0000-4000-8000-000000000003';
const host='dubaocheng.com',token='signed-fixture';
const env={TONG_GAMES_ENABLED:'1',BOWEN_SUPABASE_URL:'https://fixture.supabase.co',
 BOWEN_SUPABASE_ANON_KEY:'public-fixture',BOWEN_SUPABASE_SERVICE_KEY:'service-fixture'};
const snapshot={ready:[true,true,false],present:[true,true,false],target,solo:false};
const lobby={id:target,code:'NEXTGAME1234',game:'landlord',seats:3,access:'public',users:[other,third,actor],revision:2,phase:'lobby',state:null};
const serviceError=(status,code)=>Response.json({code},{status});

async function exercise(body,{cookie='__Host-bowen-cloud='+token,origin='https://'+host,rpc}={}){
 const calls=[];
 const handle=createGamesHandler({env,net:async(url,init)=>{
  const target=new URL(url);
  if(target.pathname==='/auth/v1/user'){
   assert.equal(init.headers.Authorization,'Bearer '+token);
   return Response.json({id:actor,email_confirmed_at:'2026-12-15T00:00:00Z'});
  }
  // Candidate play-time names are orthogonal to the RPC under test.
  if(target.pathname==='/rest/v1/profiles')return Response.json([]);
  const match=target.pathname.match(/^\/rest\/v1\/rpc\/(.+)$/);
  assert.ok(match,target.pathname);
  assert.equal(init.headers.apikey,'service-fixture');
  const sent=JSON.parse(init.body);
  assert.equal(sent.p_actor,actor);
  calls.push({rpc:match[1],...sent});
  if(rpc)return rpc(match[1],sent.p_action,sent.p);
  return Response.json({...snapshot,unexpected:[actor,other]});
 }});
 const res={statusCode:0,data:null,setHeader(){},status(s){this.statusCode=s;return this;},json(data){this.data=data;}};
 await handle({method:'POST',headers:{host,origin,'sec-fetch-site':'same-origin','content-type':'application/json',cookie},body},res);
 return {res,calls};
}

test('rematch reads and writes use only verified membership RPC and projected seat flags',async()=>{
 for(const action of ['status','ready','leave']){
  const {res,calls}=await exercise({action:'rematch_'+action,room,actor:other,code:'EVILWANTED12'});
  assert.equal(res.statusCode,200);
  assert.deepEqual(res.data,snapshot);
  assert.equal(calls.length,1);
  assert.equal(calls[0].rpc,'tong_game_rematch');
  assert.equal(calls[0].p_action,action);
  assert.equal(calls[0].p.room,room);
  if(action==='ready'){
   assert.match(calls[0].p.code,/^[A-Z0-9]{12}$/);
   assert.notEqual(calls[0].p.code,'EVILWANTED12');
   assert.deepEqual(Object.keys(calls[0].p).sort(),['code','room']);
  }else assert.deepEqual(calls[0].p,{room});
 }
});

test('guest, malicious origin, malformed room and non-member cannot issue readiness',async()=>{
 const req={action:'rematch_ready',room};
 for(const [body,options,status] of [
   [req,{cookie:''},401],
   [req,{origin:'https://fixture.invalid'},403],
   [{action:'rematch_status',room:'not-a-uuid'},{},400],
 ]){
  const {res,calls}=await exercise(body,options);
  assert.equal(res.statusCode,status);
  assert.deepEqual(calls,[]);
 }
 const {res}=await exercise(req,{rpc:()=>Response.json({error:'missing'})});
 assert.equal(res.statusCode,404);
});

test('backfill match and normal get enter a full new lobby via the existing safe start path',async()=>{
 for(const request of [{action:'match',game:'landlord',seats:3},{action:'get',room:target}]){
  const {res,calls}=await exercise(request,{rpc:(name,action,p)=>{
   if(action==='start'){
    assert.equal(name,'tong_game_op');assert.equal(p.room,target);assert.equal(p.revision,2);
    assert.equal(p.state.phase,'bidding');
    return Response.json({...lobby,state:p.state,phase:'playing',revision:3});
   }
   return Response.json(lobby);
  }});
  assert.equal(res.statusCode,200);
  assert.equal(res.data.id,target);
  assert.equal(res.data.seat,2);
  assert.equal(res.data.status,'playing');
  assert.equal(res.data.state.hand.length,17);
  assert.ok(!Object.hasOwn(res.data.state,'hands'));
  assert.deepEqual(calls.map(x=>[x.rpc,x.p_action]),[[request.action==='match'?'tong_game_rematch':'tong_game_op',request.action],['tong_game_op','start']]);
 }
});

test('match fallback is limited to a missing rematch RPC and never masks a database failure',async()=>{
 for(const [status,error,allow] of [[404,'PGRST202',true],[404,'irrelevant',false],[500,'PGRST202',false]]){
  const {res,calls}=await exercise({action:'match',game:'landlord',seats:3},{rpc:name=>name==='tong_game_rematch'?serviceError(status,error):
   Response.json({...lobby,users:[actor],revision:0})});
  assert.equal(res.statusCode,allow?200:503);
  assert.equal(calls.length,allow?2:1);
 }
 const nonLandlord=await exercise({action:'match',game:'gomoku',seats:2},{rpc:()=>Response.json({...lobby,game:'gomoku',seats:2,users:[actor]})});
 assert.equal(nonLandlord.res.statusCode,200);
 assert.deepEqual(nonLandlord.calls.map(x=>x.rpc),['tong_game_rematch']);
});

test('two-seat metadata is supported, but malformed or mismatched arrays are rejected',async()=>{
 const snapshot={ready:[true,false],present:[true,false],target:null,solo:true};
 const normal=await exercise({action:'rematch_status',room},{rpc:()=>Response.json(snapshot)});
 assert.equal(normal.res.statusCode,200);
 assert.deepEqual(normal.res.data,snapshot);
 for(const value of [
  {...snapshot,present:[true,true,true]},
  {...snapshot,ready:[1,false]},
  {...snapshot,target:'invalid'},
 ]){
  const bad=await exercise({action:'rematch_status',room},{rpc:()=>Response.json(value)});
  assert.equal(bad.res.statusCode,503);
 }
});

test('ordinary two-player matches still start the correct board with two participants',async()=>{
 const board={...lobby,game:'connect4',seats:2,users:[other,actor]};
 const {res,calls}=await exercise({action:'match',game:'connect4',seats:2},{rpc:(name,action,p)=>{
  if(action==='start'){
   assert.equal(p.state.game,'connect4');assert.equal(p.state.players,2);
   return Response.json({...board,state:p.state,phase:'playing',revision:3});
  }
  return Response.json(board);
 }});
 assert.equal(res.statusCode,200);
 assert.equal(res.data.game,'connect4');
 assert.deepEqual(calls.map(x=>x.rpc),['tong_game_rematch','tong_game_op']);
});
