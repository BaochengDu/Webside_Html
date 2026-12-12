import assert from 'node:assert/strict';
import {createRankHandler} from '../api/game-rank.mjs';
import {createPuzzle,validSudoku,SUDOKU_POINTS} from '../api/_private/sudoku-rank.mjs';
const users={player:'00000001-0000-4000-8000-000000000001',another:'00000002-0000-4000-8000-000000000002'};
const scores=new Map();
let t=Date.now(),postCount=0,legacyWrites=0,profile=true;
const env={BOWEN_SUPABASE_URL:'https://ranktest.supabase.co',BOWEN_SUPABASE_ANON_KEY:'unit-public',BOWEN_SUPABASE_SERVICE_KEY:'unit-only-key'};
const net=async(url,opts={})=>{
 const u=new URL(url); const name=u.pathname.split('/').at(-1);
 if(name==='user'){
  const token=opts.headers.Authorization.split(' ')[1];
  return Response.json({id:users[token],email_confirmed_at:'2026-12-12'});
 }
 if(name==='profiles'){assert.equal(opts.headers.apikey,'unit-public');return Response.json(profile?[{username:'one'}]:[]);}
 const data=JSON.parse(opts.body);
 const k=data.p_user+':'+data.p_game;
 if(name==='bowen_rank_personal_best'){assert.equal(opts.headers.apikey,'unit-only-key');return Response.json(scores.get(k)??0);}
 if(name==='bowen_record_score'){
  assert.equal(opts.headers.apikey,'unit-only-key');++postCount;
  scores.set(k,Math.max(scores.get(k)??0,data.p_score));return new Response(null,{status:204});
 }
 if(name==='bowen_submit_ranked_game'){++legacyWrites;return Response.json({status:'recorded',best:data.p_score});}
 if(name==='bowen_leaderboard_with_profiles'){
  const best=scores.get(users.player+':'+data.p_game);
  return Response.json(best?[{rank:1,nickname:'玩家',score:best,username:'one'}]:[]);
 }
 throw Error('unexpected fetch: '+name);
};
const rank=createRankHandler({env,net,now:()=>t});
async function request(method,input,token='player',host='duyuetong.com'){
 const req={method,headers:{host,origin:'https://'+host,'content-type':'application/json',cookie:token?'__Host-bowen-cloud='+token:''},query:method==='GET'?input:{},body:method==='POST'?input:undefined};
 const res={code:0,body:null,setHeader(){},status(code){this.code=code;return this},json(data){this.body=data;return this}};
 await rank(req,res);return [res.code,res.body];
}
function solve(src){
 const a=Array.from(src,Number),r=Array(9).fill(0),c=Array(9).fill(0),b=Array(9).fill(0);
 const box=(i)=>Math.floor(i/27)*3+Math.floor(i%9/3);
 a.forEach((d,i)=>{if(d){r[i/9|0]|=1<<d;c[i%9]|=1<<d;b[box(i)]|=1<<d;}});
 let n=0,answer;
 function fill(){
  let p=-1,v=0,low=10;
  for(let i=0;i<81;i++){
   if(a[i])continue;
   const m=1022&~(r[i/9|0]|c[i%9]|b[box(i)]);const len=m.toString(2).replace(/0/g,'').length;
   if(len===0)return;
   if(len<low){p=i;v=m;low=len;if(len===1)break;}
  }
  if(p<0){n++;answer=a.join('');return;}
  while(v&&n<=1){
   const bit=v&-v;v^=bit;const i=p/9|0,j=p%9,k=box(p);
   r[i]|=bit;c[j]|=bit;b[k]|=bit;a[p]=Math.log2(bit);fill();a[p]=0;r[i]^=bit;c[j]^=bit;b[k]^=bit;
  }
 }
 fill();assert.equal(n,1);return answer;
}

for(const difficulty of Object.keys(SUDOKU_POINTS)){
 for(let i=0;i<32;i++){const puzzle=createPuzzle(difficulty);assert(validSudoku(solve(puzzle),puzzle));}
}
const start={action:'start',game:'sudoku',difficulty:'easy'};
assert.equal((await request('POST',start,null))[0],401);
assert.equal((await request('POST',{...start,difficulty:'extreme'}))[0],400);
const [startCode,round]=await request('POST',start);assert.equal(startCode,200);
const board=solve(round.puzzle);
const submit={action:'submit',game:'sudoku',ticket:round.ticket,board,score:9000};
assert.equal((await request('POST',submit))[0],422);t+=1500;
assert.equal((await request('POST',submit,'another'))[0],422);
assert.equal((await request('POST',{...submit,board:round.puzzle}))[0],422);
profile=false;assert.equal((await request('POST',submit))[0],403);profile=true;
assert.deepEqual(await request('POST',submit),[200,{status:'recorded',best:100}]);
assert.deepEqual(await request('POST',submit),[200,{status:'kept',best:100}]);assert.equal(postCount,1);
const [,hard]=await request('POST',{...start,difficulty:'hard'});
t+=1500;assert.deepEqual(await request('POST',{...submit,ticket:hard.ticket,board:solve(hard.puzzle)}),[200,{status:'recorded',best:300}]);
assert.deepEqual(await request('GET',{game:'sudoku'},null,'dubaocheng.com'),[200,{rows:[{rank:1,nickname:'玩家',score:300,username:'one'}]}]);
const [status,old]=await request('POST',{action:'start',game:'snake'});assert.equal(status,200);t+=1500;
assert.deepEqual(await request('POST',{action:'submit',game:'snake',ticket:old.ticket,score:100}),[200,{status:'recorded',best:100}]);assert.equal(legacyWrites,1);
t+=2*60*60*1000+1;
assert.equal((await request('POST',submit))[0],422);
console.log('PASS: unique puzzles, two-domain scoreboard, verified full-board scoring, idle/foreign/expired/guest checks, replay no-op, legacy ranks');
