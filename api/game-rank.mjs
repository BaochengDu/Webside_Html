import {beforeWebSession} from './_private/web-session.mjs';
import {createHmac,randomUUID,timingSafeEqual} from 'node:crypto';
import {cookieName,identify,settings,siteAllowed} from './_private/credits.mjs';

import {SUDOKU_POINTS,createPuzzle,sudokuDifficulty,validSudoku} from './_private/sudoku-rank.mjs';

const GAMES=Object.freeze({thunder:[1000000,300,1],snake:[2860,150,1],blocks:[10000000,12000,1],bricks:[1000000,1000,10],merge:[10000000,40000,4]});
const known=g=>typeof g==='string'&&(g==='sudoku'||Object.hasOwn(GAMES,g));
const life=2*60*60*1000;
const JSON_TYPE=/^application\/json(?:\s*;|$)/i;
const cookieToken=req=>(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
const sig=(value,secret)=>createHmac('sha256',secret).update('bowen-game-rank/v1\0'+value).digest();
const make=(user,game,now,key,challenge)=>{
 const body=Buffer.from(JSON.stringify([user,game,now,randomUUID(),...(challenge?[challenge]:[])])).toString('base64url');
 return body+'.'+sig(body,key).toString('base64url');
};
function read(ticket,user,game,now,key){
 if(typeof ticket!=='string'||ticket.length>400||!/^[-_\w]+\.[-_\w]+$/.test(ticket))return null;
 const [body,mac]=ticket.split('.'),given=Buffer.from(mac,'base64url'),want=sig(body,key);
 if(given.length!==want.length||!timingSafeEqual(given,want))return null;
 try{
  const [uid,g,issued,,challenge]=JSON.parse(Buffer.from(body,'base64url').toString('utf8'));
  return uid===user&&g===game&&Number.isSafeInteger(issued)&&now>=issued&&now-issued<=life?{issued,challenge}:null;
 }catch{return null;}
}
export function createRankHandler({env=process.env,net=fetch,now=Date.now}={}){
 const window=new Map();
 return async(req,res)=>{
  res.setHeader('Cache-Control','no-store');
  try{const refresh=beforeWebSession({req,res,cfg:()=>settings(env,{requireServer:false}),net});if(refresh)await refresh;}
  catch{return res.status(503).json({error:'暂时无法续期登录，请稍后重试。'});}
  const out=(status,value)=>res.status(status).json(value);
  const problem=(status,error)=>out(status,{error});
  const isGet=req.method==='GET';
  if(!isGet&&req.method!=='POST'){res.setHeader('Allow','GET, POST');return problem(405,'此请求方式不受支持。');}
  const cfg=settings(env,{requireServer:!isGet});
  if(!cfg)return problem(503,'排行榜暂不可用，请稍后再试。');
  const rpc=async(name,body,server=false,viewer,noBody=false)=>{
   const key=server?cfg.serviceKey:cfg.publicKey;
   const reply=await net(cfg.host+'/rest/v1/rpc/'+name,{method:'POST',headers:{apikey:key,...(viewer||key.startsWith('eyJ')?{Authorization:'Bearer '+(viewer||key)}:{}),'Content-Type':'application/json'},
    body:JSON.stringify(body),cache:'no-store',signal:AbortSignal.timeout(8000)});
   if(!reply.ok)throw Error('database unavailable');
   return noBody?null:reply.json();
  };
  try{
   if(isGet){
    const game=req.query?.game;
    if(!known(game))return problem(400,'请选择榜单。');
    const args={p_game:game,p_limit:20},viewer=cookieToken(req);
    const data=await rpc('bowen_leaderboard_with_profiles',args,false,viewer)
       .catch(()=>rpc('bowen_leaderboard_with_profiles',args))
       .catch(()=>rpc('bowen_leaderboard',args));
    if(!Array.isArray(data))throw Error('invalid ranking');
    return out(200,{rows:data.slice(0,20).map(({rank,nickname,score,username})=>({rank,nickname,score,username}))});
   }
   if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!JSON_TYPE.test(req.headers['content-type']||''))return problem(403,'请在小游戏页面操作。');
   if(Number(req.headers['content-length'])>2000)return problem(413,'提交内容过长。');
   const input=typeof req.body==='string'?JSON.parse(req.body):req.body;
   if(!input||!known(input.game)||!['start','submit'].includes(input.action))return problem(400,'提交内容不正确。');
   const token=cookieToken(req);
   if(!token)return problem(401,'请先登录个人中心，再开始一局。');
   const ts=now(), ip=String(req.headers['x-vercel-forwarded-for']||req.socket?.remoteAddress||'unknown').split(',')[0].slice(0,80);
   if(window.size>=1500)window.clear();
   const recent=window.get(ip);
   const count=recent&&ts-recent[0]<60000?recent[1]+1:1;
   if(count>45)return problem(429,'操作太频繁，请稍后再试。');
   window.set(ip,[count===1?ts:recent[0],count]);
   const user=await identify(cfg,token,net);
   if(!user)return problem(401,'登录已过期，请重新登录后再开一局。');
   const {game}=input;
   if(input.action==='start'){
    if(game==='sudoku'&&!sudokuDifficulty(input.difficulty))return problem(400,'请选择数独难度。');
    const best=await rpc('bowen_rank_personal_best',{p_user:user,p_game:game},true);
    if(!Number.isSafeInteger(best)||best<0)throw Error('invalid personal best');
    if(game==='sudoku'){
     const puzzle=createPuzzle(input.difficulty);
     return out(200,{ticket:make(user,game,ts,cfg.serviceKey,[input.difficulty,puzzle]),best,puzzle});
    }
    return out(200,{ticket:make(user,game,ts,cfg.serviceKey),best});
   }
   const round=read(input.ticket,user,game,ts,cfg.serviceKey);
   if(round===null)return problem(422,'本局资格已失效，请重新开一局。');
   const {issued,challenge}=round,score=input.score;
   if(game==='sudoku'){
    const [difficulty,puzzle]=Array.isArray(challenge)?challenge:[];
    if(!sudokuDifficulty(difficulty)||ts-issued<500||!validSudoku(input.board,puzzle))
     return problem(422,'盘面未通过校验，请确认数字和原题一致。');
    // The existing score routine only writes improvements, so a duplicate
    // ticket cannot add points or change the time at which a score was set.
    // Use it without altering the five older games' submission history.
    const me=await net(cfg.host+'/rest/v1/profiles?id=eq.'+encodeURIComponent(user)+'&select=username&limit=1',{
     headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token},cache:'no-store',signal:AbortSignal.timeout(5000)});
    if(!me.ok)throw Error('profile unavailable');
    if(!(await me.json())?.[0]?.username)return problem(403,'请先在个人中心完善账号资料。');
    const p_score=SUDOKU_POINTS[difficulty],args={p_user:user,p_game:game};
    const before=await rpc('bowen_rank_personal_best',args,true);
    if(!Number.isSafeInteger(before)||before<0)throw Error('invalid personal best');
    if(before>=p_score)return out(200,{status:'kept',best:before});
    // PostgREST can return an empty body for a void SQL function.
    await rpc('bowen_record_score',{...args,p_score},true,undefined,true);
    const best=await rpc('bowen_rank_personal_best',args,true);
    if(!Number.isSafeInteger(best)||best<p_score)throw Error('score confirmation failed');
    return out(200,{status:'recorded',best});
   }
   const [max,rate,step]=GAMES[game], secs=(ts-issued)/1000;
   if(!Number.isSafeInteger(score)||score<1||score>max||score%step!==0||secs<.5||score>rate*(secs+1))return problem(422,'该分数未通过本站的基本校验。');
   const result=await rpc('bowen_submit_ranked_game',{p_user:user,p_game:game,p_score:score,p_issued_ms:issued},true);
   if(result.status==='duplicate_or_wait')return problem(409,'本局已提交或操作太快，请勿重复提交。');
   if(result.status==='profile_required')return problem(403,'请先在个人中心完善账号资料。');
   if(!['recorded','kept'].includes(result.status))return problem(422,'本局成绩暂未收录。');
   return out(200,result);
  }catch{return problem(503,'排行榜暂不可用，请稍后再试。');}
 };
}
export default createRankHandler();
