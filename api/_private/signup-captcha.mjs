import { createHash, createHmac, randomBytes, randomInt, randomUUID } from 'node:crypto';
import { isIP } from 'node:net';
import { settings, siteAllowed } from './credits.mjs';
import { referralSignupValid,referralSignupEnabled } from './referral-rewards.mjs';

const DIGITS=[
 'M5 3 Q0 12 4 28 Q7 37 17 31 Q25 25 22 9 Q20 -2 12 1 Z',
 'M5 10 L13 2 L13 33 M5 33 H22',
 'M4 9 Q6 0 17 3 Q25 8 18 17 L4 33 H24',
 'M4 4 Q24 -3 22 10 Q20 16 12 17 Q24 16 23 26 Q22 36 3 31',
 'M19 32 V2 L2 23 H25',
 'M23 3 H6 L4 16 Q11 11 19 16 Q28 23 20 31 Q13 36 3 31',
 'M22 3 Q2 1 3 22 Q4 37 18 32 Q30 24 19 17 Q11 13 4 21',
 'M3 3 H24 L9 34',
 'M8 17 Q0 10 6 3 Q13 -3 21 4 Q28 11 16 17 Q0 23 5 31 Q16 39 23 29 Q27 22 8 17 Z',
 'M22 17 Q12 24 5 16 Q-2 6 8 2 Q22 -3 23 12 Q27 34 6 33',
];
const rand=(a,b)=>randomInt(a,b+1);
function svg(code){
 const glyphs=[...code].map((digit,i)=>{
  const x=12+32*i+rand(-2,2), y=12+rand(-4,5);
  return '<path transform="translate('+x+' '+y+') rotate('+rand(-16,16)+' 12 17) skewX('+rand(-10,10)+')" stroke="'+['#342258','#69244f','#214956'][rand(0,2)]+'" stroke-width="'+rand(3,4)+'" d="'+DIGITS[Number(digit)]+'"/>';
 });
 const dots=Array.from({length:45},()=>'<circle cx="'+rand(2,216)+'" cy="'+rand(2,58)+'" r="'+(rand(5,13)/10)+'"/>');
 const lines=Array.from({length:3},()=>'<path d="M0 '+rand(7,55)+' Q108 '+rand(-18,78)+' 218 '+rand(5,55)+'"/>');
 return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 218 60" width="218" height="60"><rect width="218" height="60" rx="8" fill="#f4ebff"/><g fill="#755d9b" opacity=".4">'+dots.join('')+'</g><g fill="none" stroke-linecap="round" stroke-linejoin="round">'+glyphs.join('')+'</g><g fill="none" stroke="#805692" opacity=".48">'+lines.join('')+'</g></svg>';
}
const digest=s=>createHash('sha256').update(s).digest('hex');
const mac=(secret,purpose,value)=>createHmac('sha256',secret).update('bowen-signup/v1/'+purpose+'\n'+value).digest('hex');
const uuid=/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/;
const drop = (res,status,error)=>res.status(status).json({error});
export function signupCaptcha({env=process.env,net=fetch,number=()=>randomInt(1000000).toString().padStart(6,'0')}={}){
 return async function(req,res){
  res.setHeader('Cache-Control','no-store, private');
  res.setHeader('X-Content-Type-Options','nosniff');
  if(req.method!=='POST'){res.setHeader('Allow','POST');return drop(res,405,'请求方式无效。');}
  if(!siteAllowed(req,env))return drop(res,403,'请从本站注册页继续。');
  const cfg=settings(env), secret=env.BOWEN_SIGNUP_CAPTCHA_SECRET||cfg?.serviceKey;
  if(!cfg||!secret||env.BOWEN_SIGNUP_CAPTCHA!=='1')return drop(res,503,'图形验证暂不可用。');
  const ip=req.headers['x-vercel-forwarded-for']||req.headers['x-forwarded-for'];
  if(typeof ip!=='string'||!isIP(ip.trim()))return drop(res,503,'图形验证暂不可用。');
  const p_client=mac(secret,'client',ip.trim());
  let input=req.body;
  if(typeof input==='string'){if(input.length>1536)return drop(res,400,'请求无效。');try{input=JSON.parse(input);}catch{return drop(res,400,'请求无效。');}}
  if(!input||typeof input!=='object'||Array.isArray(input))return drop(res,400,'请求无效。');
  const rpc=async(name,args)=>{
   const r=await net(cfg.host+'/rest/v1/rpc/'+name,{method:'POST',headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),'Content-Type':'application/json'},body:JSON.stringify(args),cache:'no-store',signal:AbortSignal.timeout(6500)});
   if(!r.ok)throw Error('registration challenge unavailable');
   return r.json();
  };
  try{
   if(input.action==='challenge'){
    const id=randomUUID(),code=number();
    if(!await rpc('bowen_issue_signup_challenge',{p_id:id,p_client,p_answer:mac(secret,'answer',id+':'+code)}))return drop(res,429,'操作太频繁，请稍后再试。');
    return res.status(200).json({id,image:'data:image/svg+xml;base64,'+Buffer.from(svg(code)).toString('base64')});
   }
   if(input.action!=='verify'||typeof input.id!=='string'||!uuid.test(input.id)||typeof input.code!=='string'||!/^\d{6}$/.test(input.code))return drop(res,400,'请输入图片中的六位数字。');
   const r=input.referral;
   if(r!==undefined&&!referralSignupValid(r))return drop(res,400,'邀请链接格式无效。');
   const ticket=randomBytes(32).toString('hex'),ticketDigest=digest(ticket);
   const ok=await rpc('bowen_verify_signup_challenge',{p_id:input.id,p_client,p_answer:mac(secret,'answer',input.id+':'+input.code),p_ticket:ticketDigest});
   if(ok!==true)return drop(res,400,'图片数字不对或已过期，请换一张重试。');
   let referral_status;
   if(r){
    referral_status=referralSignupEnabled(env,r.type)?await rpc('bowen_referral_attach_signup_ticket',
      {p_digest:ticketDigest,p_channel:r.type,p_token:r.token}):'disabled';
    if(!['bound','disabled','missing'].includes(referral_status))throw Error('unexpected referral status');
   }
   return res.status(200).json({ticket,...(r?{referral_status}:{})});
  }catch{return drop(res,503,'图形验证暂不可用，请稍后再试。');}
 };
}
export default signupCaptcha();
