import {beforeWebSession} from './_private/web-session.mjs';
import {mediaServices} from './_private/friend-media-service.mjs';
import {cookieName,settings,siteAllowed} from './_private/credits.mjs';

const uuid=/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const validUUID=x=>typeof x==='string'&&uuid.test(x);
const validDate=x=>typeof x==='string'&&x.length<40&&/^\d{4}-\d{2}-\d{2}T/.test(x)&&Number.isFinite(Date.parse(x));
const getCookie=req=>{
 const raw=typeof req.headers.cookie==='string'?req.headers.cookie:'';
 const t=raw.split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
 return t&&t.length<=3800&&/^[-.\w]+$/.test(t)?t:null;
};

export function createFriends({env=process.env,net=fetch}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  try{const refresh=beforeWebSession({req,res,cfg:()=>settings(env,{requireServer:false}),net});if(refresh)await refresh;}
  catch{return res.status(503).json({error:'暂时无法续期登录，请稍后重试。'});}
  res.setHeader('Vary','Cookie, Origin');
  const reply=(code,data)=>res.status(code).json(data);
  const error=(code,message)=>reply(code,{error:message});
  const config=settings(env,{requireServer:false});
  if(!config)return error(503,'朋友圈暂时无法连接。');
  const rpc=async(f,body,token)=>{
    const r=await net(config.host+'/rest/v1/rpc/'+f,{method:'POST',headers:{apikey:config.publicKey,...(token?{Authorization:'Bearer '+token}:{}),'Content-Type':'application/json'},
     body:JSON.stringify(body),cache:'no-store',signal:AbortSignal.timeout(9000)});
    return {code:r.status,data:r.ok?await r.json():null};
  };
  const token=getCookie(req);
  try{
   if(req.method==='GET'){
    const {parent,before,prior,limit}=req.query||{};
    if(parent!==undefined&&!validUUID(parent)||before!==undefined&&!validDate(before)||prior!==undefined&&!validUUID(prior)||(before===undefined)!==(prior===undefined))
      return error(400,'评论位置不正确。');
    if(limit!==undefined&&(parent!==undefined||!['1','5'].includes(limit)))
      return error(400,'加载动态数量不正确。');
    const q={p_parent:parent??null,p_before:before??null,p_before_id:prior??null};
    let r=await rpc('bowen_friends_feed',q,token);
    if(token&&r.code===401)r=await rpc('bowen_friends_feed',q,null);
    if(r.code!==200||!Array.isArray(r.data?.items))throw Error();
    // Keyset users advance using their last returned row, never the end
    // of the underlying RPC page. Keep both older clients and replies unchanged.
    const rows=limit===undefined?r.data.items:r.data.items.slice(0,Number(limit));
    const hasMore=r.data.has_more===true||rows.length<r.data.items.length;
    const attachments=new Map();
    let mediaComplete=parent!==undefined||rows.length===0;
    if(parent===undefined&&rows.length){
     try{
      const media=await mediaServices(req,env,net).op('media',null,{ids:rows.map(v=>v.id)});
      if(!Array.isArray(media))throw Error();
      for(const {post_id,id} of media){if(!validUUID(post_id)||!validUUID(id))continue;
       const list=attachments.get(post_id)||[];list.push({id});attachments.set(post_id,list);}
      mediaComplete=true;
     }catch{ /* Missing media is ambiguous; old clients keep the same response shape. */ }
    }
    return reply(200,{media_complete:mediaComplete,signed_in:r.data.signed_in===true,has_more:hasMore,items:rows.map(({id,nickname,username,body,created_at,likes,liked,replies})=>({id,nickname,username,body,created_at,likes,liked,replies,photos:attachments.get(id)||[]}))});
   }
   if(req.method!=='POST'){res.setHeader('Allow','GET, POST');return error(405,'请从朋友圈页面操作。');}
   if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))
    return error(403,'请从朋友圈页面操作。');
   if(!token)return error(401,'你还没有登录，请登录后再进行操作。');
   if(Number(req.headers['content-length'])>9000)return error(413,'文字太长，最多 1000 字。');
   let data;
   try{data=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return error(400,'提交的格式不对。');}
   if(!data||!validUUID(data.id))return error(400,'评论位置不正确。');
   let r;
   if(data.action==='post'){
    const message=typeof data.body==='string'?data.body.trim():'';
    if(!message||Array.from(message).length>1000||data.parent!=null&&!validUUID(data.parent))return error(400,'请填写 1–1000 字的文字。');
    r=await rpc('bowen_friends_post',{p_id:data.id,p_parent:data.parent??null,p_body:message},token);
   }else if(data.action==='like'&&typeof data.on==='boolean'){
    r=await rpc('bowen_friends_like',{p_id:data.id,p_on:data.on},token);
   }else{return error(400,'不支持这项操作。');}
   const status=typeof r.data==='string'?r.data:r.data?.status;
   if(r.code===401||status==='login')return error(401,'你还没有登录，请登录后再进行操作。');
   if(status==='gone')return error(404,'这条内容已不可见。');
   if(status==='limited')return error(429,'操作有点快，稍等一下再试。');
   if(status==='invalid')return error(400,'这条内容没有提交，请检查后重试。');
   if(status==='pending')return reply(202,{posted:false,status:'pending'});
   if(status==='posted')return reply(201,{posted:true});
   if(status==='ok')return reply(200,{liked:r.data.liked===true,likes:r.data.likes});
   throw Error();
  }catch{return error(503,'朋友圈暂时无法连接，请稍后再试。');}
 };
}
export default createFriends();
