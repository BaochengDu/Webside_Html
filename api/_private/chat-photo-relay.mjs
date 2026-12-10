import {createPublicKey} from 'node:crypto';
import {cookieName,settings,siteAllowed} from './credits.mjs';
const protocol='p256-hkdf-sha256-aes256gcm-v1';
const uuid=v=>typeof v==='string'&&/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(v);
const shape=(x,keys)=>x&&typeof x==='object'&&!Array.isArray(x)&&Object.keys(x).length===keys.length&&keys.every(k=>Object.hasOwn(x,k));
const date=v=>typeof v==='string'&&v.length<=42&&Number.isFinite(Date.parse(v));
function bytes(value,min,max=min){
 if(typeof value!=='string'||value.length>Math.ceil(max*4/3)||!/^[a-zA-Z0-9_-]+$/.test(value))return null;
 const raw=Buffer.from(value,'base64url');
 return raw.length>=min&&raw.length<=max&&raw.toString('base64url')===value?raw:null;
}
function publicSpki(value){
 const raw=bytes(value,91);
 if(!raw)return false;
 try{
  const key=createPublicKey({key:raw,format:'der',type:'spki'});
  return key.asymmetricKeyType==='ec'&&key.asymmetricKeyDetails?.namedCurve==='prime256v1'
   &&key.export({format:'der',type:'spki'}).equals(raw);
 }catch{return false;}
}
const definitions={
 capabilities:[],
 key_register:['key_id','spki'],
 key_lookup:['thread'],
 send:['thread','attachment','recipient_key_id','ephemeral_spki','iv','ciphertext','ack_sha256'],
 list:['thread','key_id'],
 get:['thread','attachment','key_id'],
 ack:['thread','attachment','key_id','ack_token']
};
function input(x){
 if(!shape(x,['action','args'])||typeof x.action!=='string'||!Object.hasOwn(definitions,x.action))return false;
 const p=x.args;
 if(!shape(p,definitions[x.action])&&!(x.action==='key_register'&&shape(p,['key_id','spki','owner_id'])&&uuid(p.owner_id)))return false;
 for(const k of ['attachment','thread','key_id','recipient_key_id'])if(Object.hasOwn(p,k)&&!uuid(p[k]))return false;
 if(x.action==='key_register'&&!publicSpki(p.spki))return false;
 if(x.action==='send'&&(!publicSpki(p.ephemeral_spki)||!bytes(p.iv,12)||!bytes(p.ciphertext,48,1048576)||!bytes(p.ack_sha256,32)))return false;
 if(x.action==='ack'&&!bytes(p.ack_token,32))return false;
 return true;
}
const status={
 login:[401,'请先登录。'],
 invalid:[400,'照片请求格式不正确。'],
 denied:[403,'当前会话不允许传送这张照片。'],
 missing:[404,'照片不存在、已接收或已过期。'],
 key_missing:[409,'对方还没选定接收照片的设备。'],
 key_changed:[409,'对方的接收设备已更新，请重新准备这张照片。'],
 conflict:[409,'这张照片的消息编号与现有记录冲突。'],
 limited:[429,'发送太频繁，请稍后再试。'],
 capacity:[429,'暂存空间已满，请稍后再发送。'],
 disabled:[503,'照片传送暂未开放。']
};
function allowedOutput(op,d){
 if(op==='capabilities'&&uuid(d.owner_id)&&(d.active_key_id===null||uuid(d.active_key_id)))
  return {enabled:d.enabled===true&&d.version===1,version:1,protocol,owner_id:d.owner_id,active_key_id:d.active_key_id};
 if(op==='key_register'&&uuid(d.key_id)&&uuid(d.owner_id))return {key_id:d.key_id,owner_id:d.owner_id};
 if(op==='key_lookup'&&uuid(d.sender_id)&&uuid(d.recipient_id)&&uuid(d.recipient_key_id)&&publicSpki(d.recipient_spki))
  return {sender_id:d.sender_id,recipient_id:d.recipient_id,recipient_key_id:d.recipient_key_id,recipient_spki:d.recipient_spki};
 if(op==='list'&&Array.isArray(d.items)&&d.items.length<=8){
  return {items:d.items.map(row=>{
   if(!uuid(row?.attachment)||!date(row.expires_at))throw Error();
   return {attachment:row.attachment,expires_at:row.expires_at};
  })};
 }
 if(op==='send'&&uuid(d.attachment)){
  if(d.relay_status==='queued'&&date(d.expires_at))return {attachment:d.attachment,relay_status:'queued',expires_at:d.expires_at};
  if(d.relay_status==='already_anchored')return {attachment:d.attachment,relay_status:'already_anchored'};
 }
 if(op==='get'&&['attachment','thread','sender_id','recipient_id','recipient_key_id'].every(k=>uuid(d[k]))&&date(d.expires_at)
  &&publicSpki(d.ephemeral_spki)&&bytes(d.iv,12)&&bytes(d.ciphertext,48,1048576)){
  return {attachment:d.attachment,thread:d.thread,sender_id:d.sender_id,recipient_id:d.recipient_id,recipient_key_id:d.recipient_key_id,
   ephemeral_spki:d.ephemeral_spki,iv:d.iv,ciphertext:d.ciphertext,expires_at:d.expires_at,protocol};
 }
 if(op==='ack'&&uuid(d.attachment))return {attachment:d.attachment};
 throw Error();
}
export function createChatPhotoRelay({env=process.env,net=fetch}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=(code,name,msg)=>res.status(code).json({code:name,error:msg});
  if(req.method!=='POST'){res.setHeader('Allow','POST');return fail(405,'method','请在小站私信中操作。');}
  if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host
     ||!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))
   return fail(403,'origin','请在小站私信中操作。');
  if(Number(req.headers['content-length'])>1415000)return fail(413,'size','照片加密后大小超出限制。');
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim())
   .find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return fail(401,'login',status.login[1]);
  const cfg=settings(env,{requireServer:false});
  if(!cfg)return fail(503,'unavailable','照片服务暂不可用。');
  try{
   let body;
   try{body=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return fail(400,'invalid',status.invalid[1]);}
   if(!input(body))return fail(400,'invalid',status.invalid[1]);
   if(Buffer.byteLength(JSON.stringify(body))>(body.action==='send'?1415000:2048))return fail(413,'size','照片请求太大。');
   if(env.BOWEN_CHAT_PHOTO_RELAY_ENABLED!=='1'){
    if(body.action==='capabilities')return res.status(200).json({status:'ok',enabled:false,version:1,protocol});
    return fail(503,'disabled',status.disabled[1]);
   }
   const r=await net(cfg.host+'/rest/v1/rpc/bowen_chat_photo_relay',{
    method:'POST',headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify({op:body.action,p:body.args}),redirect:'error',cache:'no-store',signal:AbortSignal.timeout(12000)
   });
   if(r.status===401||r.status===403)return fail(401,'login',status.login[1]);
   if(!r.ok)throw Error();
   const text=await r.text();if(Buffer.byteLength(text)>1415000)throw Error();
   const d=JSON.parse(text);
   const err=Object.hasOwn(status,d?.status??'')?status[d.status]:null;
   if(err)return fail(err[0],d.status,err[1]);
   if(d?.status!=='ok')throw Error();
   return res.status(200).json({status:'ok',...allowedOutput(body.action,d)});
  }catch{return fail(503,'unavailable','照片暂时无法传送，请稍后再试。');}
 };
}
export default createChatPhotoRelay();
