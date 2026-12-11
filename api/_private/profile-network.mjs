import {createAppNotifications} from './app-notifications.mjs';
import {cookieName,settings,siteAllowed} from './credits.mjs';
import {isSiteOwnerProfile} from './site-owner-badge.mjs';

const handle=v=>typeof v==='string'&&/^@?[a-z0-9_]{3,32}$/i.test(v)?v.replace(/^@/,'').toLowerCase():null;
const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v);
const ownFollowViews=new Map([['my_followers','followers'],['my_following','following']]);
const count=v=>Number.isSafeInteger(v)&&v>=0;

export function createProfileNetwork({env=process.env,net=fetch}={}){
 const notifications=createAppNotifications({env,net});
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=(status,error)=>res.status(status).json({error});
  const signIn=()=>fail(401,'请先登录，再使用联系人。');
  const invalid=()=>fail(400,'请求格式不正确。');
  const q=req.query||{};
  if(req.method==='GET'&&['inbox','followers','moment_notices'].includes(q.view))return notifications(req,res);
  let op,p={};
  if(req.method==='GET'){
   if(ownFollowViews.has(q.view)){
    if(!Object.keys(q).every(key=>['network','view','after'].includes(key)))return invalid();
    op='own_follow_list';p.direction=ownFollowViews.get(q.view);
    if(q.after!==undefined){p.after=handle(q.after);if(!p.after)return invalid();}
   }else if(q.view==='friends'&&q.user===undefined){
    op='friends';
    if(q.after!==undefined){p.after=handle(q.after);if(!p.after)return invalid();}
   }else if(q.view===undefined&&q.after===undefined){
    op='show';
    if(q.user!==undefined){p.user=handle(q.user);if(!p.user)return invalid();}
   }else return invalid();
  }else if(req.method==='POST'){
   if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||
    !/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return fail(403,'请从个人主页操作。');
   if(Number(req.headers['content-length'])>8000)return fail(413,'请求太长。');
   if(q.view!==undefined||q.after!==undefined||q.user!==undefined)return invalid();
   let b;
   try{b=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return invalid();}
   if(b?.action==='ack')return notifications(req,res,b);
   if(Number(req.headers['content-length'])>1000)return fail(413,'请求太长。');
   if(!b||Array.isArray(b)||Object.keys(b).length!==2||typeof b.follow!=='boolean'||!handle(b.user))return invalid();
   op='follow';p={user:handle(b.user),follow:b.follow};
  }else{
   res.setHeader('Allow','GET, POST');return fail(405,'请从个人主页操作。');
  }
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim())
   .find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return signIn();
  const cfg=settings(env,{requireServer:false});
  if(!cfg)return fail(503,'联系人暂时无法连接。');
  try{
   const r=await net(cfg.host+'/rest/v1/rpc/'+(op==='own_follow_list'?'bowen_my_follow_list':'bowen_profile_network'),{
    method:'POST',headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify(op==='own_follow_list'?{p_direction:p.direction,p_after:p.after??null}:{op,p}),signal:AbortSignal.timeout(8000),cache:'no-store'
   });
   if(r.status===401||r.status===403)return signIn();
   if(!r.ok)throw Error();
   const d=await r.json();
   if(d?.status==='login')return signIn();
   if(d?.status==='missing')return fail(404,'没有找到这个账号。');
   if(d?.status==='denied')return fail(403,'现在不能进行这项操作。');
   if(d?.status==='limited')return fail(429,'已达到关注人数上限。');
   if(d?.status==='invalid')return invalid();
   if(d?.status!=='ok')throw Error();
   if(op==='own_follow_list'){
    if(!Array.isArray(d.items)||d.items.length>30||typeof d.has_more!=='boolean')throw Error();
    const items=d.items.map(x=>{
     if(!handle(x?.username)||typeof x.nickname!=='string')throw Error();
     return {username:x.username,nickname:x.nickname};
    });
    return res.status(200).json({items,has_more:d.has_more});
   }
   if(op==='friends'){
    if(!Array.isArray(d.items))throw Error();
    const items=d.items.slice(0,100).map(x=>{
     if(!handle(x.username)||typeof x.nickname!=='string'||!uuid(x.thread_id))throw Error();
     return {username:x.username,nickname:x.nickname,thread_id:x.thread_id};
    });
    return res.status(200).json({items,has_more:d.has_more===true});
   }
   if(!handle(d.username)||typeof d.nickname!=='string'||!count(d.following_count)||!count(d.follower_count)||
    d.thread_id!==null&&!uuid(d.thread_id))throw Error();
   const isSiteOwner=await isSiteOwnerProfile(cfg,net,d.username);
   return res.status(200).json({
    username:d.username,nickname:d.nickname,is_site_owner:isSiteOwner,following_count:d.following_count,follower_count:d.follower_count,
    following:d.following===true,follows_you:d.follows_you===true,friend:d.friend===true,self:d.self===true,
    blocked:d.blocked===true,thread_id:d.thread_id
   });
  }catch{return fail(503,'联系人暂时无法连接，请稍后再试。');}
 };
}
export default createProfileNetwork();
