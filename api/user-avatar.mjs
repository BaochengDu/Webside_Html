import sharp from 'sharp';
import {cookieName,identify,settings,siteAllowed} from './_private/credits.mjs';

const bucket='bowen-user-avatars';
const objectKey=/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\.jpg$/;
const type=/^application\/json(?:\s*;|$)/i;
const maxEncoded=600000;
const maxJpeg=75000;
const handle=value=>{
 if(typeof value!=='string'||value.length>65)return null;
 const clean=value.trim().replace(/^@/,'').toLowerCase();
 return /^[a-z0-9_]{3,32}$/.test(clean)?clean:null;
};

export async function avatarJpeg(input){
 if(typeof input!=='string'||input.length<4||input.length>maxEncoded||!/^[A-Za-z0-9+/]+={0,2}$/.test(input))throw Error('bad image encoding');
 const src=sharp(Buffer.from(input,'base64'),{limitInputPixels:12000000,failOn:'warning'});
 const info=await src.metadata();
 if(!['jpeg','png','webp'].includes(info.format)||(info.pages||1)!==1||!info.width||!info.height)throw Error('bad image format');
 const upright=src.rotate().resize(256,256,{fit:'cover',position:'centre'}).flatten({background:'#fff'}).toColourspace('srgb');
 for(const quality of [82,70,55]){
  const jpeg=await upright.clone().jpeg({quality,mozjpeg:true}).toBuffer();
  if(jpeg.length<=maxJpeg)return jpeg;
 }
 throw Error('avatar too large');
}

export function createUserAvatar({env=process.env,net=fetch,encode=avatarJpeg}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const bad=(code,error)=>res.status(code).json({error});
  if(!['GET','POST'].includes(req.method)){res.setHeader('Allow','GET, POST');return bad(405,'请从个人主页操作。');}
  const writing=req.method==='POST';
  const cfg=settings(env);
  if(!cfg)return bad(503,'头像暂时无法连接。');
  if(writing&&(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!type.test(req.headers['content-type']||'')))
   return bad(403,'请从个人主页修改头像。');
  if(writing&&Number(req.headers['content-length'])>maxEncoded+1000)return bad(413,'头像图片太大。');
  let username=null,input=null;
  if(writing){
   if(req.query?.user!==undefined)return bad(400,'只能修改自己的头像。');
   let payload;
   try{payload=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return bad(400,'上传格式不正确。');}
   input=payload?.image;
   if(!payload||typeof input!=='string'||Object.keys(payload).length!==1)return bad(400,'请选择一张头像图片。');
  }else if(req.query?.user!==undefined){
   username=handle(req.query.user);
   if(!username)return bad(400,'账号 ID 不正确。');
  }
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(s=>s.trim()).find(s=>s.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  const auth={apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{})};
  const call=(path,o={})=>net(cfg.host+path,{...o,headers:{...auth,...o.headers},cache:'no-store',signal:AbortSignal.timeout(8000)});
  try{
   const actor=await identify(cfg,token,net);
   if(!actor)return bad(401,'请先登录。');
   let jpeg;
   if(writing){
    try{jpeg=await encode(input);if(!Buffer.isBuffer(jpeg)||jpeg.length<4||jpeg.length>maxJpeg)throw Error();}
    catch{return bad(400,'请上传 JPG、PNG 或 WebP 静态图片。');}
   }
   const response=await call('/rest/v1/rpc/bowen_user_avatar_op',{method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify({p_op:writing?'reserve':'get',p_actor:actor,p_username:username})});
   if(!response.ok)throw Error();
   const data=await response.json();
   if(data.status==='login')return bad(401,'请先登录。');
   if(data.status==='missing')return bad(404,'没有头像。');
   if(data.status==='invalid')return bad(400,'账号 ID 不正确。');
   if(data.status==='limited')return bad(429,'更换太频繁，请稍后再试。');
   if(data.status==='capacity')return bad(503,'头像空间暂时已满。');
   if(data.status!=='ok'||!objectKey.test(data.key)||writing&&data.key!==actor+'.jpg')throw Error();
   const target='/storage/v1/object/'+(writing?'':'authenticated/')+bucket+'/'+data.key;
   if(writing){
    const saved=await call(target,{method:'POST',headers:{'Content-Type':'image/jpeg','x-upsert':'true','Cache-Control':'no-cache'},body:jpeg});
    if(!saved.ok)throw Error();
    return res.status(200).json({ok:true});
   }
   const stored=await call(target);
   if(stored.status===404)return bad(404,'没有头像。');
   if(stored.status===400){
    const error=await stored.json().catch(()=>null);
    if(error?.statusCode==='404'||error?.statusCode===404||error?.error==='not_found')return bad(404,'没有头像。');
   }
   if(!stored.ok)throw Error();
   const buffer=Buffer.from(await stored.arrayBuffer());
   if(buffer.length<4||buffer.length>maxJpeg||buffer[0]!==0xff||buffer[1]!==0xd8)throw Error();
   res.setHeader('Content-Type','image/jpeg');
   return res.status(200).send(buffer);
  }catch{return bad(503,'头像暂时不可用，请稍后再试。');}
 };
}
export default createUserAvatar();
