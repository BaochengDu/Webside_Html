import {beforeWebSession} from './_private/web-session.mjs';
import {cookieName,settings,siteAllowed} from './_private/credits.mjs';

const kinds=new Set(['mention','friend_photo','album_photo','feedback']);
const isUuid=v=>typeof v==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v);

export function createFriendNotices({env=process.env,net=fetch}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  try{const refresh=beforeWebSession({req,res,cfg:()=>settings(env,{requireServer:false}),net});if(refresh)await refresh;}
  catch{return res.status(503).json({error:'暂时无法续期登录，请稍后重试。'});}
  res.setHeader('Vary','Cookie, Origin');
  const out=(status,data)=>res.status(status).json(data);
  const fail=(status,error)=>out(status,{error});
  const signIn=()=>fail(401,'登录后才能查看提醒。');
  let p_action,p_id=null,p_kind=null;
  if(req.method==='GET'){
   p_action=req.query?.summary==='1'?'summary':'list';
  }else if(req.method==='POST'){
   if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host
    ||!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return fail(403,'请从个人中心操作。');
   if(Number(req.headers['content-length'])>1200)return fail(413,'请求过长。');
   let body;
   try{body=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return fail(400,'提醒请求不正确。');}
   if(body?.kind!==undefined&&!kinds.has(body.kind))return fail(400,'提醒分类不正确。');
   if(body?.action==='read'&&isUuid(body.id)){p_action='read';p_id=body.id;p_kind=body.kind??'mention';}
   else if(body?.action==='read_all'){p_action='read_all';p_kind=body.kind??null;}
   else return fail(400,'提醒请求不正确。');
  }else{
   res.setHeader('Allow','GET, POST');
   return fail(405,'不支持该请求方式。');
  }
  const authCookie=typeof req.headers.cookie==='string'?req.headers.cookie:'';
  const token=authCookie.split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return signIn();
  const config=settings(env,{requireServer:false});
  if(!config)return fail(503,'提醒暂时无法连接。');
  try{
   const r=await net(config.host+'/rest/v1/rpc/bowen_friend_notices_v2',{
    method:'POST',headers:{apikey:config.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify({p_action,p_id,p_kind}),cache:'no-store',signal:AbortSignal.timeout(8000)
   });
   if(r.status===401||r.status===403)return signIn();
   if(!r.ok)throw Error();
   const data=await r.json();
   if(data.status==='login')return signIn();
   if(data.status==='denied')return fail(403,'没有管理提醒的权限。');
   if(data.status==='invalid')return fail(400,'提醒请求不正确。');
   if(data.status!=='ok'||!Number.isSafeInteger(data.unread)||data.unread<0)throw Error();
   if(p_action!=='list')return out(200,{unread:data.unread});
   if(!Array.isArray(data.items))throw Error();
   return out(200,{unread:data.unread,items:data.items.slice(0,30).map(
    ({kind,id,target_id,post_id,root_id,nickname,username,excerpt,created_at,read})=>({kind,id,target_id,post_id,root_id,nickname,username,excerpt,created_at,read})
   )});
  }catch{return fail(503,'提醒暂时无法连接，请稍后重试。');}
 };
}
export default createFriendNotices();
