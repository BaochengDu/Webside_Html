import {publicGameBoard} from './public-game-board.mjs';
import {randomBytes} from 'node:crypto';
import {cookieName,identify,settings,siteAllowed} from './credits.mjs';
import {beforeWebSession} from './web-session.mjs';
import {games,newGame,playMove,playerView} from '../../lib/online-board.mjs';
import {newLandlord,playLandlord,landlordView} from '../../lib/online-landlord.mjs';
import {landlordHints} from '../../lib/online-landlord-hints.mjs';
import {advanceOffline,applyForfeitOutcome} from '../../lib/online-resilience.mjs';
const uuid=/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i;
const codeRe=/^[A-Z0-9]{12}$/;
const modes={...games,landlord:{players:[3],title:'斗地主'}};
const rematchActions=new Map([['rematch_status','status'],['rematch_ready','ready'],['rematch_leave','leave']]);
function rematchForClient(value){
 const bools=v=>Array.isArray(v)&&(v.length===2||v.length===3)&&v.every(x=>typeof x==='boolean');
 if(!value||!bools(value.ready)||!bools(value.present)||value.present.length!==value.ready.length||typeof value.solo!=='boolean'||
    !(value.target===null||typeof value.target==='string'&&uuid.test(value.target)))throw Error('bad rematch state');
 return {ready:value.ready,present:value.present,target:value.target,solo:value.solo};
}
const issueCode=()=>randomBytes(6).toString('hex').toUpperCase();
const errors={
 login:[401,'请先登录潼Chat。'],invalid:[400,'请求格式不正确。'],missing:[404,'找不到房间，邀请码可能已失效。'],
 limit:[429,'同时开启的房间太多，请稍后再试。'],full:[409,'房间已满或已开局。'],
 stale:[409,'牌局已更新，请刷新后再试。'],waiting:[409,'还在等其他玩家加入。'],turn:[409,'还没轮到你。'],
 move:[400,'这个操作不符合游戏规则。'],forfeit:[409,'你已因退出或长时间掉线判负。']
};
const readToken=req=>String(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
export function clientRoom(row,actor){
 if(!row||!uuid.test(row.id)||!Array.isArray(row.users)||!Object.hasOwn(modes,row.game))throw Error('bad room');
 const seat=row.users.indexOf(actor);if(seat<0)throw Error('not member');
 const state=row.state?(row.game==='landlord'?landlordView(row.state,seat):playerView(row.state,seat)):null;
 const disconnected=Array.isArray(row.disconnected)?row.disconnected:[],forfeits=Array.isArray(row.forfeits)?row.forfeits:[];
 const hints=row.game==='landlord'&&state?.phase==='playing'&&state.turn===seat&&!forfeits.includes(seat)?landlordHints(state.hand,state.lastPlay?.combo??null):[];
 return {id:row.id,code:row.access==='public'?null:row.code,game:row.game,seats:row.seats,
  access:row.access,seat,joined:row.users.length,status:row.phase,revision:row.revision,expires_at:row.expires_at,
  rank_result:row.rank_result??null,disconnected,forfeits,hints,state};
}
// Only public seat labels in active and settled games are returned.
// IDs come from the authorized room, never from the request payload.
async function roomPlayerNames(row,cfg,net){
 const ids=row.users;
 if(ids.length<2||ids.length>3||!ids.every(id=>typeof id==='string'&&uuid.test(id)))return undefined;
 const empty=()=>ids.map(()=>null);
 const url=new URL(cfg.host+'/rest/v1/profiles');
 url.searchParams.set('select','id,nickname');
 url.searchParams.set('id','in.('+ids.join(',')+')');
 try{
  const r=await net(url.href,{cache:'no-store',redirect:'error',
   headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{})},
   signal:AbortSignal.timeout(1800)});
  if(!r.ok)return empty();
  const rows=await r.json();
  if(!Array.isArray(rows))return empty();
  const labels=new Map(rows.filter(p=>ids.includes(p?.id)&&typeof p.nickname==='string')
   .map(p=>[p.id,Array.from(p.nickname.trim()).slice(0,80).join('')||null]));
  return ids.map(id=>labels.get(id)??null);
 }catch{return empty();} // The move already succeeded even if profile lookup did not.
}

function selected(input){
 const just=input.action;
 if(['create','match','rank'].includes(just)){
  if(typeof input.game!=='string'||!Object.hasOwn(modes,input.game))return null;
  if(just==='rank')return {game:input.game};
  if(!modes[input.game].players.includes(input.seats))return null;
  return {game:input.game,seats:input.seats,code:issueCode()};
 }
 if(rematchActions.has(just)){
  if(typeof input.room!=='string'||!uuid.test(input.room))return null;
  return just==='rematch_ready'?{room:input.room,code:issueCode()}:{room:input.room};
 }
 if(just==='resume')return input.game===undefined?{}:typeof input.game==='string'&&Object.hasOwn(modes,input.game)?{game:input.game}:null;
 if(just==='join')return typeof input.code==='string'&&codeRe.test(input.code)?{code:input.code}:null;
 if(!['get','move','cancel','resign'].includes(just)||typeof input.room!=='string'||!uuid.test(input.room))return null;
 if(just==='move'&&(!Number.isInteger(input.revision)||input.revision<0||!Object.hasOwn(input,'move')))return null;
 return {room:input.room};
}
export function createGamesHandler({env=process.env,net=fetch}={}){
 const labelsCache=new Map();
 function cachedPlayerNames(row,cfg){
  if(!row.state)return undefined;
  const key=row.id+'|'+row.users.join(','),now=Date.now(),cached=labelsCache.get(key);
  if(cached&&cached.until>now)return cached.task;
  if(cached)labelsCache.delete(key);
  if(labelsCache.size>=256)labelsCache.delete(labelsCache.keys().next().value);
  const task=roomPlayerNames(row,cfg,net);
  labelsCache.set(key,{until:now+60000,task});
  return task;
 }
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=key=>{const [status,message]=errors[key]||[503,'棋室暂时无法连接，请稍后重试。'];return res.status(status).json({code:key,error:message});};
  if(env.TONG_GAMES_ENABLED!=='1'&&!(env.TONG_GAMES_ENABLED==null&&env.VERCEL_ENV==='production'))return fail('unavailable');
  if(req.method==='GET'){
   const origin='https://'+req.headers.host;
   if(!siteAllowed({headers:{...req.headers,origin}},env)||(req.headers.origin&&req.headers.origin!==origin)||req.headers['sec-fetch-site']==='cross-site')
    return res.status(403).json({error:'请从潼Chat 打开联机小游戏。'});
   const game=req.query?.game;
   if(typeof game!=='string'||!Object.hasOwn(modes,game))return fail('invalid');
   const cfg=settings(env,{requireServer:false});if(!cfg)return fail('unavailable');
   try{
    const refresh=beforeWebSession({req,res,cfg,net});if(refresh)await refresh;
    return res.status(200).json(await publicGameBoard({cfg,net,mode:'online',game,viewer:readToken(req)}));
   }catch{return fail('unavailable');}
  }
  if(req.method!=='POST'){res.setHeader('Allow','GET, POST');return res.status(405).json({error:'仅支持 GET 和 POST。'});}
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
   const callRpc=async(name,action,p,missingAllowed=false)=>{
     const r=await net(cfg.host+'/rest/v1/rpc/'+name,{method:'POST',cache:'no-store',redirect:'error',
          headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),'Content-Type':'application/json'},
          body:JSON.stringify({p_actor:actor,p_action:action,p}),signal:AbortSignal.timeout(6000)});
     if(!r.ok){
      if(missingAllowed&&r.status===404&&(await r.json())?.code==='PGRST202')return null;
      throw Error('room service unavailable');
     }
     const result=await r.json();
     if(!result||typeof result!=='object'||Array.isArray(result))throw Error('bad RPC response');
     return result;
   };
   const rpc=(action,p)=>callRpc('tong_game_op',action,p);
   if(rematchActions.has(op)){
    const status=await callRpc('tong_game_rematch',rematchActions.get(op),args);
    if(status.error)return fail(status.error);
    return res.status(200).json(rematchForClient(status));
   }
   let row;
   if(op==='match'){
    // Permit a rolling release only when the rematch RPC is not yet registered.
    // A substantive SQL/API error must not turn into a second matchmaking request.
    row=await callRpc('tong_game_rematch','match',args,true);
    if(row===null)row=await rpc('match',args);
   }else row=await rpc(op==='move'?'get':op,args);
   if(row?.error)return fail(row.error);
   if(op==='rank'||op==='cancel')return res.status(200).json(row);
   if(op==='move'){
    if(row.phase!=='playing'||row.revision!==payload.revision)return fail('stale');
    const seat=row.users.indexOf(actor);if((row.forfeits||[]).includes(seat))return fail('forfeit');if(row.state.turn!==seat)return fail('turn');
    let state;
    try{state=row.game==='landlord'?playLandlord(row.state,seat,payload.move):playMove(row.state,seat,payload.move);}
    catch{return fail('move');}
    state=applyForfeitOutcome(state,row.forfeits||[]);row=await rpc('move',{room:row.id,revision:row.revision,state});if(row?.error)return fail(row.error);
   }else if(row.phase==='lobby'&&row.users.length===row.seats){
    const state=row.game==='landlord'?newLandlord():newGame(row.game,row.seats);
    let start=await rpc('start',{room:row.id,revision:row.revision,state});
    if(start?.error==='stale')start=await rpc('get',{room:row.id});
    if(start?.error)return fail(start.error);
    row=start;
   }
   // One automatic legal move at most per poll; DB rechecks the offline
   // seat, revision and phase. A stale concurrent poll never replays a move.
   const automatic=advanceOffline(row);
   if(automatic){
    let advanced=await rpc(automatic.action,{room:row.id,revision:row.revision,state:automatic.state});
    if(advanced?.error==='stale'||advanced?.error==='turn')advanced=await rpc('get',{room:row.id});
    if(advanced?.error)return fail(advanced.error);
    row=advanced;
   }
   const room=clientRoom(row,actor); // membership verified before any nickname lookup
   const playerNames=await cachedPlayerNames(row,cfg);
   // Keep old clients informed too, without disclosing identity or hidden cards.
   const labels=playerNames?.map((n,i)=>room.forfeits.includes(i)?(n||'对手')+'（已判负）':room.disconnected.includes(i)?(n||'对手')+'（掉线托管）':n);
   return res.status(200).json(labels?{...room,player_names:labels}:room);
  }catch{return fail('unavailable');}
 };
}
export default createGamesHandler();
