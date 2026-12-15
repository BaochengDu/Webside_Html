import assert from 'node:assert/strict';
import { test } from 'node:test';
import * as serverRules from '../lib/online-board.mjs';
import * as appRules from '../android-feature-trials/online-board.mjs';
import { createGamesHandler } from '../api/_private/online-games.mjs';

function memory(rules, seats) {
  return { ...rules.newGame('memory', seats), cards: Array.from({length:16}, (_, i)=>Math.floor(i/2)) };
}
function exposed(state) {
  assert.equal(Object.hasOwn(state, 'cards'), false);
  assert.equal(Object.hasOwn(state, 'seen'), false);
  return state.faces.flatMap((face, i) => face === null ? [] : [[i, face]]);
}
for (const seats of [2,3]) {
  test(`memory rules match client and server with ${seats} seats`, () => {
    let offline=memory(appRules,seats), server=memory(serverRules,seats);
    const step=(move)=>{
      offline=appRules.playMove(offline,offline.turn,move);
      server=serverRules.playMove(server,server.turn,move);
      assert.deepEqual(offline,server);
      return appRules.playerView(offline,0);
    };
    assert.deepEqual(exposed(appRules.playerView(offline,0)), []);
    assert.deepEqual(exposed(step(0)), [[0,0]]);
    assert.equal(offline.turn,0);
    assert.ok(!appRules.legalMoves(offline).includes(0));
    assert.throws(()=>appRules.playMove(offline,0,0),/occupied/);
    assert.deepEqual(exposed(step(1)), [[0,0],[1,0]]);
    assert.equal(offline.scores[0],1);
    assert.equal(offline.turn,0);
    step(2);
    assert.deepEqual(exposed(step(4)), [[0,0],[1,0],[2,1],[4,2]]);
    assert.equal(offline.turn,1);
    assert.deepEqual(exposed(step(3)), [[0,0],[1,0],[3,1]]);
    assert.deepEqual(offline.scores, [1,...Array(seats-1).fill(0)]);
    step(5);
    assert.equal(offline.turn,2%seats);

    for(let clicks=0;clicks<240&&offline.status==='playing';clicks++){
      const move=appRules.npcMove(offline,offline.turn);
      assert.notEqual(move,null);
      exposed(step(move));
    }
    assert.notEqual(offline.status,'playing');
    assert.equal(offline.scores.reduce((a,b)=>a+b,0),8);
  });
}

test('memory room polling shows a mismatch to authenticated participants, not the deck', async () => {
  const ids=Array.from({length:4},(_,i)=>`00000000-0000-4000-8000-00000000000${i+1}`);
  let row={id:'00000000-0000-4000-8000-000000000011',access:'private',code:'243BCDEF6789',
    game:'memory',seats:3,users:ids.slice(0,3),phase:'playing',revision:0,state:memory(serverRules,3)};
  let upstream=[];
  const handler=createGamesHandler({
    env:{TONG_GAMES_ENABLED:'1',BOWEN_SUPABASE_URL:'https://fixture.supabase.co',
      BOWEN_SUPABASE_ANON_KEY:'public-key',BOWEN_SUPABASE_SERVICE_KEY:'server-key'},
    async net(url,init){
      const path=new URL(url).pathname;
      if(path==='/auth/v1/user'){
        const id=ids[Number(init.headers.Authorization.match(/Bearer fixture([0-3])$/)?.[1])];
        return id?Response.json({id,email_confirmed_at:'fixture'}):Response.json({}, {status:401});
      }
      if(path==='/rest/v1/profiles')return Response.json(ids.map((id,i)=>({id,nickname:'访客'+i})));
      assert.equal(path,'/rest/v1/rpc/tong_game_op');
      const msg=JSON.parse(init.body);upstream.push(msg.p_action);
      if(!row.users.includes(msg.p_actor))return Response.json({error:'missing'});
      if(msg.p_action==='get')return Response.json(row);
      assert.equal(msg.p_action,'move');
      assert.equal(msg.p.revision,row.revision);
      assert.deepEqual(msg.p.state.cards,row.state.cards);
      row={...row,revision:row.revision+1,state:msg.p.state};
      return Response.json(row);
    }
  });
  async function request(actor,action,data={}){
    const res={code:0,setHeader(){},status(code){this.code=code;return this;},json(body){this.body=body;}};
    await handler({method:'POST',
      headers:{host:'dubaocheng.com',origin:'https://dubaocheng.com','sec-fetch-site':'same-origin',
        'content-type':'application/json',cookie:actor===null?'':'__Host-bowen-cloud=fixture'+actor},
      body:{action,room:row.id,...data}},res);
    return res;
  }
  async function patch(actor,move,revision=row.revision){return request(actor,'move',{move,revision});}
  assert.equal((await request(null,'get')).code,401);
  assert.deepEqual(upstream,[]);
  assert.equal((await request(3,'get')).code,404);
  const first=await patch(0,0);
  assert.equal(first.code,200);assert.deepEqual(exposed(first.body.state),[[0,0]]);
  assert.equal((await patch(0,0)).code,400);
  assert.equal((await patch(1,2)).code,409);
  assert.deepEqual(exposed((await request(2,'get')).body.state),[[0,0]]);
  const mismatch=await patch(0,2);
  assert.equal(mismatch.code,200);
  assert.equal(mismatch.body.state.turn,1);
  assert.deepEqual(exposed(mismatch.body.state),[[0,0],[2,1]]);
  assert.deepEqual(exposed((await request(1,'get')).body.state),[[0,0],[2,1]]);
  assert.deepEqual(exposed((await request(2,'get')).body.state),[[0,0],[2,1]]);
  assert.equal((await patch(1,1,0)).code,409);
  const next=await patch(1,1);
  assert.equal(next.code,200);
  assert.deepEqual(exposed(next.body.state),[[1,0]]);
  const pair=await patch(1,0);
  assert.equal(pair.code,200);
  assert.equal(pair.body.state.turn,1);
  assert.deepEqual(pair.body.state.scores,[0,1,0]);
  assert.deepEqual(exposed(pair.body.state),[[0,0],[1,0]]);
});
