import {createHash} from 'node:crypto';
import {beforeWebSession} from './web-session.mjs';
import {cookieName,identify,settings,siteAllowed} from './credits.mjs';

const SHA='1df8aaa069e61772f3d6dad13e3b067dad0c4ee32c9b0fff27a68e9945148e46';
const SIZE=698480;
const bodyMax=950000;
const clean=s=>typeof s==='string'?s.replace(/[\u0000-\u001f\u007f]/g,' ').trim():'';
const allowedHost=(host,env)=>(env.BOWEN_WEB_ORIGIN||'https://dubaocheng.com,https://duyuetong.com').split(',').some(x=>x.trim()==='https://'+host);
export function createOwnerVoice({env=process.env,net=fetch,now=Date.now,render=async(text,reference)=>(await import('./owner-zipvoice.mjs')).synthesize(text,reference)}={}){
 let busy=false,last=0;
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=(s,error)=>res.status(s).json({error});
  if(!['GET','POST'].includes(req.method)){res.setHeader('Allow','GET, POST');return fail(405,'请求方式不支持。');}
  const headers=req.headers;
  if(headers['x-bowen-voice-test']!=='1'||!allowedHost(headers.host,env)||
    (headers['sec-fetch-site']&&headers['sec-fetch-site']!=='same-origin')||
    (headers.origin&&headers.origin!=='https://'+headers.host)||
    (req.method==='POST'&&(!siteAllowed(req,env)||headers.origin!=='https://'+headers.host)))return fail(403,'请在潼Chat内打开测试页。');
  const cfg=settings(env,{requireServer:false});
  if(!cfg||env.BOWEN_OWNER_VOICE_DISABLED==='1')return fail(503,'语音测试暂未开放。');
  try{
   const refresh=beforeWebSession({req,res,cfg,net});if(refresh)await refresh;
   const token=(headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
   const actor=await identify(cfg,token,net);
   if(!actor)return fail(401,'请先登录潼Chat。');
   const q=new URLSearchParams({select:'username,role',id:'eq.'+actor,limit:'1'});
   const verify=await net(cfg.host+'/rest/v1/profiles?'+q,{headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token},
    redirect:'error',cache:'no-store',signal:AbortSignal.timeout(5000)});
   if(!verify.ok)return fail(503,'暂时无法核对测试资格。');
   const accounts=await verify.json();
   if(!Array.isArray(accounts)||accounts.length!==1||accounts[0]?.username!=='bowen'||accounts[0]?.role!=='owner')
    return fail(403,'语音测试仅对 @bowen 开放。');
  }catch{return fail(503,'暂时无法核对测试资格。');}
  if(req.method==='GET')return res.status(200).json({enabled:true,maxChars:52});
  if(!/^application\/json(?:\s*;|$)/i.test(headers['content-type']||''))return fail(415,'格式不支持。');
  if(Number(headers['content-length'])>bodyMax)return fail(413,'文件太大。');
  let body;
  try{if(typeof req.body==='string'&&Buffer.byteLength(req.body)>bodyMax)return fail(413,'文件太大。');
   body=typeof req.body==='string'?JSON.parse(req.body):req.body;
  }catch{return fail(400,'请求格式不正确。');}
  const text=clean(body?.text),b64=body?.reference;
  if(!text||Array.from(text).length>52||typeof b64!=='string'||b64.length!==Math.ceil(SIZE/3)*4||
   !/^[A-Za-z0-9+/]+={0,2}$/.test(b64))return fail(400,'请选用这次内测的音色文件。');
  const sample=Buffer.from(b64,'base64');
  if(sample.length!==SIZE||createHash('sha256').update(sample).digest('hex')!==SHA)
   return fail(400,'录音不是这次约定的内测文件。');
  if(busy||(last&&now()-last<10000))return fail(429,'上一条语音还在处理，请稍后重试。');
  busy=true;last=now();
  try{
   const a=await render(text,sample);
   if(!Buffer.isBuffer(a)||a.length<1200||a.length>1_500_000)return fail(503,'语音暂未生成，文字已保留。');
   res.setHeader('Content-Type','audio/wav');
   return res.status(200).send(a);
  }catch(e){
   console.warn('Owner voice synthesis unavailable',e?.code==='VOICE_ASSET'?'asset':'render');
   return fail(503,'语音暂未生成，文字已保留。');
  }finally{busy=false;}
 };
}
export default createOwnerVoice();
