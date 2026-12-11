import {cookieName,settings,siteAllowed} from './credits.mjs';

const types=new Set(['dm','follow','moment_like','mention']);
const views=new Set(['followers','inbox','moment_notices']);
const handle=v=>typeof v==='string'&&/^[a-z0-9_]{3,32}$/.test(v);
const canExposePeer=v=>typeof v==='string'&&/^[a-z0-9_]{3,32}$/.test(v);
const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v);
const date=v=>typeof v==='string'&&v.length<=40&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(v)&&Number.isFinite(Date.parse(v));
const bool=v=>typeof v==='boolean';
const count=v=>Number.isSafeInteger(v)&&v>=0;
export function createAppNotifications({env=process.env,net=fetch}={}){
 return async(req,res,parsed)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=(status,error)=>res.status(status).json({error});
  const invalid=()=>fail(400,'通知请求格式不正确。');
  const signIn=()=>fail(401,'请先登录，再查看通知。');
  const unavailable=()=>fail(503,'通知暂时无法连接。');
  const q=req.query||{};
  let op,p;
  if(req.method==='GET'){
   if(!views.has(q.view)||q.user!==undefined||q.after!==undefined||(q.before===undefined)!==(q.prior===undefined))return invalid();
   p={view:q.view};
   if(q.before!==undefined){
    if(!date(q.before)||!(q.view==='followers'?handle(q.prior):uuid(q.prior)))return invalid();
    p.before=q.before;p.prior=q.prior;
   }
   op='list';
  }else if(req.method==='POST'){
   if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||
    !/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return fail(403,'请从通知页面操作。');
   if(Number(req.headers['content-length'])>8000)return fail(413,'通知请求过长。');
   const b=parsed;
   if(q.before!==undefined||q.after!==undefined||q.prior!==undefined||q.user!==undefined||q.view!==undefined||
     !b||Array.isArray(b)||Object.keys(b).length!==3||b.action!=='ack'||!views.has(b.view)||
     !Array.isArray(b.ids)||b.ids.length<1||b.ids.length>100||!b.ids.every(uuid))return invalid();
   op='ack';p={view:b.view,ids:[...new Set(b.ids.map(x=>x.toLowerCase()))]};
  }else{
   res.setHeader('Allow','GET, POST');return fail(405,'不支持该请求方式。');
  }
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim())
   .find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return signIn();
  const cfg=settings(env,{requireServer:false});
  if(!cfg)return unavailable();
  try{
   const r=await net(cfg.host+'/rest/v1/rpc/bowen_app_events_op',{
    method:'POST',headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify({op,p}),cache:'no-store',signal:AbortSignal.timeout(8000)
   });
   if(r.status===401||r.status===403)return signIn();
   if(!r.ok)return unavailable();
   const d=await r.json();
   if(d?.status==='login')return signIn();
   if(d?.status==='invalid')return invalid();
   if(d?.status!=='ok'||!count(d.unread_count))return unavailable();
   if(op==='ack')return res.status(200).json({unread_count:d.unread_count});
   if(!Array.isArray(d.items))return unavailable();
   const items=d.items.slice(0,30).map(p.view==='inbox'?row=>{
    const {id,type,created_at,unread,dm_username}=row;
    if(!uuid(id)||!types.has(type)||!date(created_at)||!bool(unread))throw Error();
    return {id,type,created_at,unread,...(type==='dm'&&canExposePeer(dm_username)?{dm_username}:{})};
   }:p.view==='moment_notices'?row=>{
    const {id,type,created_at,unread,username,nickname,post_id,root_id}=row;
    if(!uuid(id)||!['moment_like','mention'].includes(type)||!date(created_at)||!bool(unread)||
      !handle(username)||typeof nickname!=='string'||!uuid(post_id)||!uuid(root_id))throw Error();
    return {id,type,created_at,unread,username,nickname,post_id,root_id};
   }:row=>{
    const {username,nickname,friend,following,thread_id,followed_at,event_id,unread}=row;
    if(!handle(username)||typeof nickname!=='string'||![friend,following,unread].every(bool)||
     thread_id!==null&&!uuid(thread_id)||event_id!==null&&!uuid(event_id)||!date(followed_at))throw Error();
    return {username,nickname,friend,following,thread_id,followed_at,event_id,unread};
   });
   const reply={items,has_more:d.has_more===true,unread_count:d.unread_count};
   if(p.view==='inbox'){
    const {dm,follow,moments}=d.counts||{};
    if(![dm,follow,moments].every(count)||dm+follow+moments!==d.unread_count)return unavailable();
    reply.counts={dm,follow,moments};
   }
   return res.status(200).json(reply);
  }catch{return unavailable();}
 };
}

