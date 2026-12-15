import {randomBytes} from 'node:crypto';
import {cookieName,identify,settings,siteAllowed} from './_private/credits.mjs';
import {beforeWebSession} from './_private/web-session.mjs';
import {games,newGame,playMove,playerView} from '../lib/online-board.mjs';
import {newLandlord,playLandlord,landlordView} from '../lib/online-landlord.mjs';
const uuid=/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i;
const codeRe=/^[A-Z0-9]{12}$/;
const modes={...games,landlord:{players:[3],title:'斗地主'}};
const issueCode=()=>randomBytes(6).toString('hex').toUpperCase();
const errors={
 login:[401,'请先登录潼Chat。'],invalid:[400,'请求格式不正确。'],missing:[404,'找不到房间，邀请码可能已失效。'],
 limit:[429,'同时开启的房间太多，请稍后再试。'],full:[409,'房间已满或已开局。'],
 stale:[409,'牌局已更新，请刷新后再试。'],waiting:[409,'还在等其他玩家加入。'],turn:[409,'还没轮到你。'],
 move:[400,'这个操作不符合游戏规则。']
};
const readToken=req=>String(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
export function clientRoom(row,actor){
 if(!row||!uuid.test(row.id)||!Array.isArray(row.users)||!Object.hasOwn(modes,row.game))throw Error('bad room');
 const seat=row.users.indexOf(actor);if(seat<0)throw Error('not member');
 return {id:row.id,code:row.access==='public'?null:row.code,game:row.game,seats:row.seats,
  access:row.access,seat,joined:row.users.length,status:row.phase,revision:row.revision,expires_at:row.expires_at,
  rank_result:row.rank_result??null,state:row.state?(row.game==='landlord'?landlordView(row.state,seat):playerView(row.state,seat)):null};
}
function selected(input){
 const just=input.action;
 if(['create','match','rank'].includes(just)){
  if(typeof input.game!=='string'||!Object.hasOwn(modes,input.game))return null;
  if(just==='rank')return {game:input.game};
  if(!modes[input.game].players.includes(input.seats))return null;
  return {game:input.game,seats:input.seats,code:issueCode()};
 }
 if(just==='join')return typeof input.code==='string'&&codeRe.test(input.code)?{code:input.code}:null;
 if(!['get','move','cancel'].includes(just)||typeof input.room!=='string'||!uuid.test(input.room))return null;
 if(just==='move'&&(!Number.isInteger(input.revision)||input.revision<0||!Object.hasOwn(input,'move')))return null;
 return {room:input.room};
}
export function createGamesHandler({env=process.env,net=fetch}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=key=>{const [status,message]=errors[key]||[503,'棋室暂时无法连接，请稍后重试。'];return res.status(status).json({code:key,error:message});};
  if(env.TONG_GAMES_ENABLED!=='1'&&!(env.TONG_GAMES_ENABLED==null&&env.VERCEL_ENV==='production'))return fail('unavailable');
  if(req.method!=='POST'){res.setHeader('Allow','POST');return res.status(405).json({error:'仅支持 POST。'});}
  if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||req.headers['sec-fetch-site']==='cross-site')
   return res.status(403).json({error:'请从潼Chat 打开联机小游戏。'});
  if(!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return fail('invalid');
  if(Number(req.headers['content-length'])>5000)return fail('invalid');
  let payload;try{payload=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return fail('invalid');}
  if(!payload||typeof payload!=='object'||JSON.stringify(payload).length>5000)return fail('invalid');
  const op=payload.action,args=selected(payload);if(!args)return fail('invalid');
  const cfg=settings(env);if(!cfg)return fail('unavailable');
  try{
   const refresh=beforeWebSession({req,res,cfg,net});if(refresh)await refresh;
   const actor=await identify(cfg,readToken(req),net);if(!actor)return fail('login');
   const rpc=async(op,p)=>{
     const r=await net(cfg.host+'/rest/v1/rpc/tong_game_op',{method:'POST',cache:'no-store',redirect:'error',
          headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),'Content-Type':'application/json'},
          body:JSON.stringify({p_actor:actor,p_action:op,p}),signal:AbortSignal.timeout(6000)});
     if(!r.ok)throw Error('room service unavailable');return r.json();
   };
   let row=await rpc(op==='move'?'get':op,args);if(row?.error)return fail(row.error);
   if(op==='rank'||op==='cancel')return res.status(200).json(row);
   if(op==='move'){
    if(row.phase!=='playing'||row.revision!==payload.revision)return fail('stale');
    const seat=row.users.indexOf(actor);if(row.state.turn!==seat)return fail('turn');
    let state;
    try{state=row.game==='landlord'?playLandlord(row.state,seat,payload.move):playMove(row.state,seat,payload.move);}
    catch{return fail('move');}
    row=await rpc('move',{room:row.id,revision:row.revision,state});if(row?.error)return fail(row.error);
   }else if(row.phase==='lobby'&&row.users.length===row.seats){
    const state=row.game==='landlord'?newLandlord():newGame(row.game,row.seats);
    let start=await rpc('start',{room:row.id,revision:row.revision,state});
    if(start?.error==='stale')start=await rpc('get',{room:row.id});
    if(start?.error)return fail(start.error);
    row=start;
   }
   return res.status(200).json(clientRoom(row,actor));
  }catch{return fail('unavailable');}
 };
}
export default createGamesHandler();
