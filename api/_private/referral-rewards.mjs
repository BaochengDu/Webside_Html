import {createHash,createHmac,randomBytes,timingSafeEqual} from 'node:crypto';
import {settings,identify} from './credits.mjs';
import {normalizeTravelPhoto,travelPhotoWireLimit} from './travel-photo.mjs';

const argsMatch=(o,keys)=>o!==null&&typeof o==='object'&&!Array.isArray(o)&&Object.keys(o).length===keys.length&&keys.every(k=>Object.hasOwn(o,k));
const genericToken=s=>typeof s==='string'&&/^[a-f0-9]{32}$/.test(s);
const actions=new Set(['referral_link','referral_preview','referral_screenshot','referral_registration_status','referral_visit']);
const allowedStatus=new Set(['awarded','already','already_proof','capacity','disabled','missing','not_eligible','awaiting_travel_save']);
export const referralAction=a=>actions.has(a);
export const referralPublic=a=>a==='referral_preview';
export const referralScreenshotBody=b=>b?.action==='referral_screenshot'&&b?.args&&Object.hasOwn(b.args,'image_b64');
export const referralWireLimit=travelPhotoWireLimit;
export const referralSignupValid=b=>argsMatch(b,['type','token'])&&(
 b.type==='generic'&&genericToken(b.token)||
 b.type==='travel'&&typeof b.token==='string'&&/^[A-Za-z0-9_-]{32}$/.test(b.token));
export const referralSignupEnabled=(env,type)=>env.BOWEN_SIGNUP_CAPTCHA==='1'&&
 (type==='generic'?env.BOWEN_REFERRAL_RELEASE==='1':env.BOWEN_TRAVEL_REFERRAL_RELEASE==='1');

const browserCookie='__Host-tongchat-referral-browser';
const browserMac=(key,id)=>createHmac('sha256',key).update('tongchat-referral-browser/v1:'+id).digest('hex');
function readBrowser(req,key){
 const m=req?.headers?.cookie?.match(/(?:^|; *)__Host-tongchat-referral-browser=([a-f0-9]{64})\.([a-f0-9]{64})(?:;|$)/);
 if(!m||!timingSafeEqual(Buffer.from(m[2]),Buffer.from(browserMac(key,m[1]))))return null;
 return m[1];
}
function ensureBrowser(req,res,key){
 const existing=readBrowser(req,key);if(existing)return existing;
 const id=randomBytes(32).toString('hex');
 const cookie=browserCookie+'='+id+'.'+browserMac(key,id)+'; Path=/; Max-Age=31536000; Secure; HttpOnly; SameSite=Lax';
 const prior=res.getHeader?.('Set-Cookie');
 res.setHeader('Set-Cookie',prior?[...([prior].flat()),cookie]:cookie);
 return id;
}
export async function handleReferral({req,res,env,net,prior,body,normalize=normalizeTravelPhoto}){
 const {action,args={}}=body;
 if(action==='referral_visit'&&env.BOWEN_REFERRAL_VISIT_RELEASE!=='1')return res.status(200).json({status:'disabled'});
 const enabled=env.BOWEN_REFERRAL_RELEASE==='1';
 const travelReceipt=action==='referral_registration_status'&&env.BOWEN_TRAVEL_REFERRAL_RELEASE==='1';
 if(!enabled&&!travelReceipt)return res.status(200).json({status:'disabled'});
 const cfg=settings(env);
 if(!cfg)return res.status(503).json({status:'unavailable'});
 const rpc=async(name,payload)=>{
   const r=await net(cfg.host+'/rest/v1/rpc/'+name,{method:'POST',headers:{
    apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),
    'Content-Type':'application/json'},body:JSON.stringify(payload),cache:'no-store',redirect:'error',signal:AbortSignal.timeout(8500)});
   if(!r.ok)throw Error('referral unavailable');
   return r.json();
 };
 const visitKey=env.BOWEN_REFERRAL_VISIT_SECRET;
 const visitOn=async()=>env.BOWEN_REFERRAL_VISIT_RELEASE==='1'&&env.BOWEN_SIGNUP_CAPTCHA==='1'&&
  typeof visitKey==='string'&&visitKey.length>=32&&await rpc('bowen_referral_visit_enabled',{})===true;
 if(action==='referral_visit'){
   if(req.headers?.host!=='duyuetong.com')return res.status(400).json({status:'invalid'});
   if(!argsMatch(args,['token','ticket'])||!genericToken(args.token)||typeof args.ticket!=='string'||!/^[a-f0-9]{64}$/.test(args.ticket))return res.status(400).json({status:'invalid'});
   if(!await visitOn())return res.status(200).json({status:'disabled'});
   const id=readBrowser(req,visitKey);
   if(!id)return res.status(400).json({status:'invalid'});
   const actor=prior?await identify(cfg,prior,net):null;
   const digest=v=>createHash('sha256').update(v).digest('hex');
   const status=await rpc('bowen_referral_verified_visit',{p_token:args.token,p_browser:digest(id),p_ticket:digest(args.ticket),p_visitor:actor||null});
   if(!['awarded','already','invalid','missing','not_eligible','disabled','limited','capacity'].includes(status))throw Error('unexpected visit response');
   return res.status(200).json({status});
 }
 if(action==='referral_preview'){
  if(!argsMatch(args,['token'])||!genericToken(args.token))return res.status(200).json({status:'missing'});
  const p=await rpc('bowen_referral_preview',{p_token:args.token});
  const visit=p?.status==='ok'&&req?.headers?.host==='duyuetong.com'&&await visitOn();
  if(visit)ensureBrowser(req,res,visitKey);
  return res.status(200).json(p?.status==='ok'?{status:'ok',registration_enabled:referralSignupEnabled(env,'generic')&&p.registration_enabled===true,visit_enabled:Boolean(visit)}:{status:'missing'});
 }
 const inputOK=action==='referral_screenshot'?
  argsMatch(args,['image_b64','shared'])&&args.shared===true&&typeof args.image_b64==='string':
  argsMatch(args,[]);
 if(!inputOK)return res.status(400).json({status:'invalid'});
 const actor=await identify(cfg,prior,net);
 if(!actor)return res.status(401).json({status:'login'});
 if(action==='referral_link'){
  const p=await rpc('bowen_referral_link',{p_actor:actor});
  if(p?.status==='ok'&&genericToken(p.token)){
   // Keep a single official host regardless of caller origin; never echo
   // appointment data, email, or owner identity in a referral URL.
   const url='https://duyuetong.com/referral.html?r='+p.token;
   return res.status(200).json({status:'ok',url,screenshot_enabled:p.screenshot_enabled===true,
    screenshot_claimed:p.screenshot_claimed===true,registration_enabled:referralSignupEnabled(env,'generic')&&p.registration_enabled===true,visit_enabled:Boolean(await visitOn())});
  }
  if(allowedStatus.has(p?.status))return res.status(200).json({status:p.status});
  throw Error('unexpected link response');
 }
 if(action==='referral_screenshot'){
  // Decode/re-encode an actual image; only its digest goes to storage. No
  // screenshot, filename, EXIF, third-party HTTP fetch, or logs are retained.
  let digest;
  try{digest=createHash('sha256').update(Buffer.from(await normalize(args.image_b64),'base64')).digest('hex');}
  catch{return res.status(400).json({status:'invalid',error:'图片无法读取或体积过大。'});}
  const status=await rpc('bowen_referral_proof',{p_actor:actor,p_digest:digest});
  if(!allowedStatus.has(status))throw Error('unexpected proof response');
  return res.status(200).json({status,...(status==='awarded'?{coins:1}:{})});
 }
 if(action==='referral_registration_status'){
  const p=await rpc('bowen_referral_registration_status',{p_actor:actor});
  if(!allowedStatus.has(p?.status))throw Error('unexpected receipt response');
  return res.status(200).json({status:p.status,...(p.status==='awarded'?{coins:5}:{})});
 }
 return res.status(400).json({status:'invalid'});
}
