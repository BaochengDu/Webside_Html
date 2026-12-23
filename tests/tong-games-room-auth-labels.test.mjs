import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createGamesHandler } from '../api/_private/online-games.mjs';
import { newLandlord } from '../lib/online-landlord.mjs';
import { newGame, playMove } from '../lib/online-board.mjs';

const owner='00000000-0000-4000-8000-000000000001';
const guest='00000000-0000-4000-8000-000000000002';
const stranger='00000000-0000-4000-8000-000000000003';
const room='00000000-0000-4000-8000-000000000099';
const host='dubaocheng.com';
const verified='apparentlyvalid';
const env={TONG_GAMES_ENABLED:'1',BOWEN_SUPABASE_URL:'https://fixture.supabase.co',
 BOWEN_SUPABASE_ANON_KEY:'public-fixture',BOWEN_SUPABASE_SERVICE_KEY:'service-fixture'};
let finished=newGame('tictactoe',2);
for(const [seat,pos] of [[0,0],[1,3],[0,1],[1,4],[0,2]])finished=playMove(finished,seat,pos);
const active=newGame('tictactoe',2);

async function exercise({actor=owner, phase='won', game='tictactoe', repeats=1, failProfiles=false, cookie='__Host-bowen-cloud='+verified, headers={}}={}){
 const requests=[];
 const participants=game==='landlord'?[owner,guest,'00000000-0000-4000-8000-000000000004']:[owner,guest];
 const handler=createGamesHandler({env,net:async(url,init)=>{
  const u=new URL(url);requests.push(u.pathname);
  if(u.pathname==='/auth/v1/user'){
   assert.equal(init.headers.Authorization,'Bearer '+verified);
   return Response.json({id:actor,email_confirmed_at:'2026-12-15T00:00:00Z'});
  }
  if(u.pathname==='/rest/v1/rpc/tong_game_op'){
   const body=JSON.parse(init.body);
   assert.deepEqual(body,{p_actor:actor,p_action:'get',p:{room}});
   if(actor===stranger)return Response.json({error:'missing'});
   return Response.json({id:room,phase,users:participants,seats:participants.length,revision:10,
    game,access:'private',code:'NNN000NNN000',state:game==='landlord'?newLandlord():phase==='won'?finished:active});
  }
  if(u.pathname==='/rest/v1/profiles'){
   assert.equal(init.headers.apikey,env.BOWEN_SUPABASE_SERVICE_KEY);
   assert.equal(u.searchParams.get('select'),'id,nickname');
   assert.equal(u.searchParams.get('id'),'in.('+participants.join(',')+')');
   if(failProfiles)return Response.json({error:'fixture'}, {status:503});
   return Response.json([{id:stranger,nickname:'非参赛者'}, {id:guest,nickname:'小羽',username:'hidden-handle'},
    {id:owner,nickname:' 小星 ',email:'hidden@example.invalid'}]);
  }
  assert.fail('unexpected fixture request: '+u.pathname);
 }});
 const res={statusCode:0,header:{},data:null,
    setHeader(name,value){this.header[name]=value;},
    status(code){this.statusCode=code;return this;},
    json(value){this.data=value;}};
 for(let i=0;i<repeats;i++)await handler({method:'POST',headers:{host,origin:'https://'+host,'sec-fetch-site':'same-origin',
   'content-type':'application/json',cookie,...headers},body:{action:'get',room}},res);
 return {res,requests};
}

test('only a member of a won room sees public nicknames in seat order',async()=>{
 const {res,requests}=await exercise({actor:guest});
 assert.equal(res.statusCode,200);
 assert.equal(res.data.seat,1);
 assert.deepEqual(res.data.player_names,['小星','小羽']);
 assert.equal(requests.at(-1),'/rest/v1/profiles');
 const text=JSON.stringify(res.data);
 for(const value of [owner,guest,stranger,'非参赛者','hidden-handle','hidden@example.invalid'])assert.ok(!text.includes(value));
});

test('active board games expose only player nicknames to members; outsiders get none',async()=>{
 const live=await exercise({phase:'playing'});
 assert.equal(live.res.statusCode,200);
 assert.deepEqual(live.res.data.player_names,['小星','小羽']);
 assert.ok(live.requests.includes('/rest/v1/profiles'));
 const outside=await exercise({actor:stranger});
 assert.equal(outside.res.statusCode,404);
 assert.ok(!outside.requests.includes('/rest/v1/profiles'));
});

test('profile lookup outage cannot undo the won result',async()=>{
 const {res}=await exercise({failProfiles:true});
 assert.equal(res.statusCode,200);
 assert.equal(res.data.status,'won');
 assert.deepEqual(res.data.player_names,[null,null]);
});

test('missing cookies or stale web generation markers never reach room operations',async()=>{
 for(const cookie of ['', '__Host-bowen-cloud='+verified+'; __Host-bowen-web-generation=old-marker']){
   const {res,requests}=await exercise({cookie});
   assert.equal(res.statusCode,401);
   assert.deepEqual(requests,[]);
 }
 const valid=await exercise({phase:'playing'});
 assert.equal(valid.res.statusCode,200);
 assert.deepEqual(valid.requests,['/auth/v1/user','/rest/v1/rpc/tong_game_op','/rest/v1/profiles']);
});

test('active Landlord seats use public names with a bounded room cache',async()=>{
 const {res,requests}=await exercise({phase:'playing',game:'landlord',repeats:2});
 assert.equal(res.statusCode,200);
 assert.deepEqual(res.data.player_names,['小星','小羽',null]);
 assert.equal(requests.filter(p=>p==='/rest/v1/profiles').length,1);
 assert.equal(res.data.state.hand.length,17);
 assert.equal(res.data.state.bottom.length,0);
 assert.ok(!Object.hasOwn(res.data.state,'hands'));
 const outside=await exercise({actor:stranger,phase:'playing',game:'landlord'});
 assert.equal(outside.res.statusCode,404);
 assert.ok(!outside.requests.includes('/rest/v1/profiles'));
});

test('resume and resign are membership checked, automatic moves never accept client requests',async()=>{
 const actions=[];
 const handler=createGamesHandler({env,net:async(url,init)=>{
  const u=new URL(url);
  if(u.pathname==='/auth/v1/user')return Response.json({id:owner,email_confirmed_at:'2026-12-15T00:00:00Z'});
  if(u.pathname==='/rest/v1/profiles')return Response.json([{id:owner,nickname:'小星'},{id:guest,nickname:'小羽'}]);
  const b=JSON.parse(init.body);actions.push(b);
  assert.equal(b.p_actor,owner);
  const base={id:room,phase:'playing',users:[owner,guest],seats:2,revision:10,game:'tictactoe',access:'private',state:active};
  if(b.p_action==='resume'){assert.deepEqual(b.p,{});return Response.json({...base,disconnected:[1],forfeits:[]});}
  if(b.p_action==='resign'){assert.deepEqual(b.p,{room});return Response.json({...base,disconnected:[0],forfeits:[0]});}
  if(b.p_action==='settle_forfeit'){assert.equal(b.p.state.winner,1);return Response.json({...base,phase:'won',state:b.p.state,disconnected:[0],forfeits:[0],revision:11});}
  assert.fail('unexpected action '+b.p_action);
 }});
 const run=async(body)=>{const res={statusCode:0,data:null,setHeader(){},status(c){this.statusCode=c;return this;},json(v){this.data=v;}};
 await handler({method:'POST',headers:{host,origin:'https://'+host,'content-type':'application/json',cookie:'__Host-bowen-cloud='+verified},body},res);return res;};
 const resumed=await run({action:'resume'});assert.equal(resumed.statusCode,200);assert.deepEqual(resumed.data.disconnected,[1]);assert.equal(resumed.data.player_names[1],'小羽（掉线托管）');
 assert.equal((await run({action:'auto_move',room,state:{}})).statusCode,400);
 const resigned=await run({action:'resign',room});assert.equal(resigned.statusCode,200);assert.equal(resigned.data.status,'won');assert.deepEqual(resigned.data.forfeits,[0]);
 assert.deepEqual(actions.map(x=>x.p_action),['resume','resign','settle_forfeit']);
});
