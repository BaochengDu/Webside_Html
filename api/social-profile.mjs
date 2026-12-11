import publicVoice from './_private/avatar-public-voice.mjs';
import ownerVoice from './_private/owner-voice.mjs';
import avatarChat from './_private/avatar-context.mjs';
import {beforeWebSession} from './_private/web-session.mjs';
import chatPhotoRelay from './_private/chat-photo-relay.mjs';
import chatPhotoAccount from './_private/chat-photo-account.mjs';
import profileNetwork from './_private/profile-network.mjs';
import aiHistory from './_private/ai-history.mjs';
import directMessages from './_private/direct-messages.mjs';
import userAvatar from './_private/user-avatar.mjs';
import {cookieName,identify,settings,siteAllowed} from './_private/credits.mjs';
import {isSiteOwnerProfile} from './_private/site-owner-badge.mjs';
import {readProfileMembership} from './_private/profile-membership.mjs';
const handle=value=>{
 if(typeof value!=='string'||value.length>65)return null;
 const clean=value.trim().replace(/^@/,'').toLowerCase();
 return /^[a-z0-9_]{3,32}$/.test(clean)?clean:null;
};
const count=value=>Number.isSafeInteger(value)&&value>=0;
const type=/^application\/json(?:\s*;|$)/i;

export function createSocialProfile({env=process.env,net=fetch}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  try{const refresh=beforeWebSession({req,res,cfg:()=>settings(env,{requireServer:false}),net});if(refresh)await refresh;}
  catch{return res.status(503).json({error:'暂时无法续期登录，请稍后重试。'});}
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const bad=(status,error)=>res.status(status).json({error});
  if(!['GET','POST'].includes(req.method)){res.setHeader('Allow','GET, POST');return bad(405,'请从个人主页操作。');}
  const writing=req.method==='POST';
  if(writing&&(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!type.test(req.headers['content-type']||'')))return bad(403,'请从个人主页操作。');
  if(writing&&Number(req.headers['content-length'])>1000)return bad(413,'请求太长。');
  let username=null, like=null;
  if(writing){
   let b;
   try{b=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return bad(400,'请求格式不正确。');}
   username=handle(b?.user);
   if(!username||typeof b?.like!=='boolean')return bad(400,'请求格式不正确。');
   like=b.like;
  }else if(req.query?.user!==undefined){
   username=handle(req.query.user);
   if(!username)return bad(400,'请输入完整账号 ID。');
  }
  const cfg=settings(env);
  if(!cfg)return bad(503,'个人主页暂时无法连接。');
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(s=>s.trim()).find(s=>s.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  try{
   const actor=await identify(cfg,token,net);
   if(!actor)return bad(401,'请先登录，再查看个人主页。');
   const headers={apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),'Content-Type':'application/json'};
   const response=await net(cfg.host+'/rest/v1/rpc/bowen_social_profile_op',{method:'POST',headers,body:JSON.stringify({p_actor:actor,p_username:username,p_like:like}),signal:AbortSignal.timeout(8000),cache:'no-store'});
   if(!response.ok)throw Error();
   const d=await response.json();
   if(d.status==='self')return bad(403,'不能给自己的主页点赞。');
   if(d.status==='login')return bad(401,'请先登录，再查看个人主页。');
   if(d.status==='missing')return bad(404,'没有找到这个账号。');
   if(d.status==='invalid')return bad(400,'请输入完整账号 ID。');
   if(d.status!=='ok'||!handle(d.username)||typeof d.nickname!=='string'||!count(d.posts)||!count(d.likes))throw Error();
   const details=req.method==='GET'&&req.query?.member_detail==='1'&&d.is_member===true;
   const [isSiteOwner,membership]=await Promise.all([
    isSiteOwnerProfile(cfg,net,d.username),
    details?readProfileMembership(cfg,net,d.username):null
   ]);
   return res.status(200).json({username:d.username,nickname:d.nickname,is_member:d.is_member===true,is_site_owner:isSiteOwner,posts:d.posts,likes:d.likes,liked:d.liked===true,self:d.self===true,...(membership?{membership}:{})});
  }catch{return bad(503,'个人主页暂时无法连接，请稍后再试。');}
 };
}
const profile=createSocialProfile();
export default async function social(req,res){
 const path=String(req.url||'').split('?')[0];
 const mode=req.query?.__social_route;
 if(path==='/api/avatar-voice'||mode==='public_voice')return publicVoice(req,res);
 if(path==='/api/bowen-voice-test'||mode==='owner_voice')return ownerVoice(req,res);
 if(path==='/api/deepseek-avatar'||mode==='avatar_chat')return avatarChat(req,res);
 if(path==='/api/direct-messages'||path==='/api/user-avatar'||mode==='dm'||mode==='avatar'||req.query?.network==='1'){
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  try{const refresh=beforeWebSession({req,res,cfg:()=>settings(process.env,{requireServer:false}),net:fetch});if(refresh)await refresh;}
  catch{return res.status(503).json({error:'暂时无法续期登录，请稍后重试。'});}
 }
 if(path==='/api/direct-messages'||mode==='dm'){
  if(req.query?.photo_relay==='1')return chatPhotoRelay(req,res);
  if(req.query?.photo_relay==='2')return chatPhotoAccount(req,res);
  return req.query?.ai_sessions==='1'?aiHistory(req,res):directMessages(req,res);
 }
 if(path==='/api/user-avatar'||mode==='avatar')return userAvatar(req,res);
 if(req.query?.network==='1')return profileNetwork(req,res);
 return profile(req,res);
}
