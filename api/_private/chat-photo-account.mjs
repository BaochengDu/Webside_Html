import { createHash } from 'node:crypto';
import sharp from 'sharp';
import {cookieName,identify,settings,siteAllowed} from './credits.mjs';

const protocol='account-private-jpeg-v2';
const maxPhoto=1048576,maxBody=1400000;
const uuid=v=>typeof v==='string'&&/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(v);
const date=v=>typeof v==='string'&&v.length<=42&&Number.isFinite(Date.parse(v));
const shape=(v,k)=>v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===k.length&&k.every(x=>Object.hasOwn(v,x));
const fields={capabilities:[],send:['thread','attachment','data'],get:['thread','attachment'],thumb:['thread','attachment']};
const statuses={
 invalid:[400,'照片请求格式不正确。'],login:[401,'请先登录。'],denied:[403,'当前会话不能收发照片。'],
 missing:[404,'照片不存在或已过期。'],conflict:[409,'这张照片的消息编号与已有记录冲突。'],
 limited:[429,'发送太频繁，请稍后再试。'],capacity:[429,'本站图片暂存或传输额度已满，请稍后再试。'],
 disabled:[503,'聊天发图暂未开放。']
};
function jpeg(v){
 if(typeof v!=='string'||v.length<86||v.length>Math.ceil(maxPhoto*4/3)||!/^[-\w]+$/.test(v))return null;
 const b=Buffer.from(v,'base64url');
 return b.length>=64&&b.length<=maxPhoto&&b[0]===255&&b[1]===216&&b[2]===255&&b.at(-2)===255&&b.at(-1)===217&&b.toString('base64url')===v?b:null;
}
async function normalise(b){
 // Decode and re-encode to remove EXIF/GPS/ICC, animation and trailing data.
 const image=sharp(b,{limitInputPixels:12000000,failOn:'warning',pages:1,sequentialRead:true});
 const format=(await image.metadata()).format;if(format!=='jpeg')return null;
 const result=await image.rotate().resize({width:1600,height:1600,fit:'inside',withoutEnlargement:true}).jpeg({quality:80}).timeout({seconds:4}).toBuffer();
 return result.length<=maxPhoto?result:null;
}
async function reducedJpeg(bytes){
 for(const [size,quality] of [[224,67],[192,54],[144,48],[96,40],[64,38]]){
  const b=await sharp(bytes,{limitInputPixels:2560000,failOn:'warning',pages:1})
   .resize({width:size,height:size,fit:'inside',withoutEnlargement:true}).jpeg({quality}).timeout({seconds:3}).toBuffer();
  if(b.length<7200)return b;
 }
 throw Error('thumbnail size');
}
export function createChatPhotoAccount({env=process.env,net=fetch,sanitize=normalise,thumbnail=reducedJpeg}={}){
 return async (req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=(n,code,error)=>res.status(n).json({code,error});
  const known=code=>fail(statuses[code][0],code,statuses[code][1]);
  if(req.method!=='POST'){res.setHeader('Allow','POST');return fail(405,'method','请在小站私信中操作。');}
  if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host
    ||!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return fail(403,'origin','请在小站私信中操作。');
  if(Number(req.headers['content-length'])>maxBody)return fail(413,'size','照片文件太大。');
  let d;
  try{d=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return known('invalid');}
  if(!shape(d,['action','args'])||typeof d.action!=='string'||!Object.hasOwn(fields,d.action)||!shape(d.args,fields[d.action]))return known('invalid');
  const {action,args}=d;
  if(action!=='capabilities'&&(!uuid(args.thread)||!uuid(args.attachment)))return known('invalid');
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim())
   .find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return known('login');
  const cfg=settings(env);if(!cfg)return fail(503,'unavailable','照片服务暂不可用。');
  try{
   const actor=await identify(cfg,token,net);if(!actor)return known('login');
   if((env.BOWEN_CHAT_PHOTO_ACCOUNT_ENABLED??env.BOWEN_CHAT_PHOTO_RELAY_ENABLED)!=='1'){
    if(action==='capabilities')return res.status(200).json({status:'ok',enabled:false,version:2,protocol,owner_id:actor});
    return known('disabled');
   }
   let payload=args;
   if(action==='send'){
    const b=jpeg(args.data);if(!b)return known('invalid');
    let clean;
    try{clean=await sanitize(b);}catch{return known('invalid');}
    if(!Buffer.isBuffer(clean)||clean.length<64||clean.length>maxPhoto)return known('invalid');
    payload={thread:args.thread,attachment:args.attachment,data:clean.toString('base64url'),thumb:(await thumbnail(clean)).toString('base64url'),input_hash:createHash('sha256').update(b).digest('base64url')};
   }
   async function rpc(op){
    const r=await net(cfg.host+'/rest/v1/rpc/bowen_dm_photo_v2',{
     method:'POST',headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),'Content-Type':'application/json'},
     body:JSON.stringify({p_actor:actor,op,p:payload}),redirect:'error',cache:'no-store',signal:AbortSignal.timeout(12000)
    });
    if(!r.ok)throw Error('photo upstream unavailable');
    const raw=await r.text();if(Buffer.byteLength(raw)>maxBody)throw Error('oversize');
    return JSON.parse(raw);
   }
   let data=await rpc(action);
   // Additive rollout: an older database can answer get while the new RPC is not deployed yet.
   if(action==='thumb'&&data?.status==='invalid')data=await rpc('get');
   if(Object.hasOwn(statuses,data?.status??''))return known(data.status);
   if(data?.status!=='ok')throw Error('bad status');
   if(action==='capabilities'&&typeof data.enabled==='boolean')return res.status(200).json({status:'ok',enabled:data.enabled,version:2,protocol,owner_id:actor});
   if(data.attachment!==args.attachment.toLowerCase())throw Error('identity mismatch');
   if(action==='send'){
    if(data.relay_status==='already_anchored')return res.status(200).json({status:'ok',attachment:data.attachment,relay_status:data.relay_status});
    if(data.relay_status==='stored'&&date(data.expires_at))return res.status(200).json({status:'ok',attachment:data.attachment,relay_status:data.relay_status,expires_at:data.expires_at});
   }
   if(action==='get'||action==='thumb'){
    if(data.thread!==args.thread.toLowerCase()||!date(data.expires_at))throw Error('identity mismatch');
    if(Date.parse(data.expires_at)<=Date.now())return known('missing');
    const image=jpeg(data.data);if(!image)throw Error('invalid image');
    const payload=action==='thumb'&&data.variant!=='thumb'?await thumbnail(image):image;
    if(!Buffer.isBuffer(payload)||(action==='thumb'&&payload.length>=7200)||!jpeg(payload.toString('base64url')))throw Error('invalid variant');
    return res.status(200).json({status:'ok',attachment:data.attachment,thread:data.thread,mime:'image/jpeg',data:payload.toString('base64url'),expires_at:data.expires_at,protocol,...(action==='thumb'?{variant:'thumb'}:{})});
   }
   throw Error('unexpected photo response');
  }catch{return fail(503,'unavailable','照片暂时无法传送，请稍后再试。');}
 };
}
export default createChatPhotoAccount();

