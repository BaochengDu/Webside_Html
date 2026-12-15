import subtitleTranslateRoute from './_private/subtitle-translate-route.mjs';
import {createPreciseSubtitle} from './_private/precise-subtitle.mjs';
import {creditGuard} from './_private/credits.mjs';
import {asrCents} from '../credit-prices.mjs';
import {createHash, randomUUID} from 'node:crypto';

const ASR_URL='https://aip.baidubce.com/rest/2.0/speech/publiccloudspeech/v1/asr/topspeed';
const RATE=16000, MAX_BODY=RATE*2*100;
const QUOTA=`local total=tonumber(redis.call('GET',KEYS[1]) or '0')
local client=tonumber(redis.call('GET',KEYS[2]) or '0')
local count=tonumber(ARGV[1])
if total+count>tonumber(ARGV[2]) or client+count>tonumber(ARGV[3]) then return 0 end
redis.call('INCRBY',KEYS[1],count)
redis.call('INCRBY',KEYS[2],count)
redis.call('EXPIRE',KEYS[2],86400)
return 1`;

function config(env) {
 if(env.SUBTITLE_BAIDU_ENABLED!=='1')return null;
 const bearer=env.SUBTITLE_BAIDU_QIANFAN_KEY;
 const app=env.SUBTITLE_BAIDU_APP_KEY, secret=env.SUBTITLE_BAIDU_APP_SECRET;
 if(!bearer&&!(app&&secret))return null;
 // Independent guard when an optional trial counter is provisioned.
 const cap=Number(env.SUBTITLE_TRIAL_CAP_SECONDS);
 const quota=Number.isInteger(cap)&&cap>=100&&cap<=36000&&
    /^[a-zA-Z0-9_-]{8,40}$/.test(env.SUBTITLE_TRIAL_ID||'')&&env.KV_REST_API_URL&&env.KV_REST_API_TOKEN;
 // FREE_ONLY is allowed solely while the exact upstream product's postpaid service is off.
 if(!quota&&env.SUBTITLE_BAIDU_FREE_ONLY!=='1')return null;
 return {bearer,app,secret,quota,cap,id:env.SUBTITLE_TRIAL_ID,redis:env.KV_REST_API_URL,token:env.KV_REST_API_TOKEN};
}
const json=(response,status,value)=>response.status(status).json(value);
async function body(req) {
 if(Buffer.isBuffer(req.body)){if(req.body.length>MAX_BODY)throw new RangeError();return req.body}
 if(req.body!=null)throw new TypeError();
 let count=0;const chunks=[];for await(const bin of req){const b=Buffer.from(bin);count+=b.length;if(count>MAX_BODY)throw new RangeError();chunks.push(b)}
 return Buffer.concat(chunks);
}
function wave(pcm){
 const h=Buffer.alloc(44);
 h.write('RIFF',0);h.writeUInt32LE(pcm.length+36,4);h.write('WAVEfmt ',8);
 h.writeUInt32LE(16,16); h.writeUInt16LE(1,20);h.writeUInt16LE(1,22);
 h.writeUInt32LE(RATE,24);h.writeUInt32LE(RATE*2,28);h.writeUInt16LE(2,32);h.writeUInt16LE(16,34);
 h.write('data',36);h.writeUInt32LE(pcm.length,40);return Buffer.concat([h,pcm]);
}
function allowed(r){
 const origin=r.headers.origin;if(typeof origin!=='string')return false;
 try{return new URL(origin).host===r.headers.host&&new URL(origin).protocol==='https:'}catch{return false}
}
function normalize(result,duration){
 return (Array.isArray(result.detailed_result)?result.detailed_result:[]).slice(0,2000).map(x=>{
  const start=Math.max(0,Math.min(duration,Number(x?.begin_time)/1000));
  const end=Math.max(0,Math.min(duration,Number(x?.end_time)/1000));
  return {start,end,text:typeof x?.res?.[0]==='string'?x.res[0].trim().slice(0,4000):''};
 }).filter(x=>x.text&&Number.isFinite(x.start)&&Number.isFinite(x.end)&&x.start<x.end);
}
async function trialBudget(cfg,ip,secs,fetchImpl) {
 const iphash=createHash('sha256').update(cfg.id+'|'+ip).digest('hex').slice(0,32);
 const day=new Date().toISOString().slice(0,10);
 const r=await fetchImpl(cfg.redis,{method:'POST',headers:{Authorization:'Bearer '+cfg.token,'Content-Type':'application/json'},
 body:JSON.stringify(['EVAL',QUOTA,2,'subtitle:trial:'+cfg.id,'subtitle:visitor:'+cfg.id+':'+day+':'+iphash,secs,cfg.cap,3600]),signal:AbortSignal.timeout(6000)});
 if(!r.ok)throw new Error('quota unavailable');
 const j=await r.json();if(j.result!==0&&j.result!==1)throw new Error('quota unavailable');return j.result===1;
}
export function createBaiduHandler({env=process.env,fetchImpl=fetch}={}) {
 let credentials=null, inFlight;
 async function authorize(cfg) {
  if(cfg.bearer)return {bearer:cfg.bearer};
  if(credentials&&credentials.until>Date.now())return credentials;
  inFlight??=(async()=>{
   try {
    const reply=await fetchImpl('https://aip.baidubce.com/oauth/2.0/token',{method:'POST',
     headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({grant_type:'client_credentials',client_id:cfg.app,client_secret:cfg.secret}),
     signal:AbortSignal.timeout(8000)});
    const j=await reply.json();
    if(!reply.ok||typeof j.access_token!=='string'||!j.access_token)throw new Error('Baidu authorization failed');
    credentials={access_token:j.access_token,until:Date.now()+Math.max(0,Number(j.expires_in||0)-120)*1000};
    return credentials;
   }finally{inFlight=null}
  })();
  return await inFlight;
 }
 const begin=creditGuard({env,net:fetchImpl});
 return async function subtitleBaidu(req,res){
  res.setHeader('Cache-Control','no-store');
  const cfg=config(env);
  if(req.method==='GET')return json(res,200,{available:!!cfg&&env.BOWEN_CREDIT_RELEASE==='1'});
  if(req.method!=='POST'){res.setHeader('Allow','GET, POST');return json(res,405,{error:'只支持提交音频。'})}
  if(!cfg)return json(res,503,{error:'百度试用暂未开放，请使用本地模型。'});
  if(!allowed(req)||req.headers['content-type']!=='application/octet-stream')return json(res,403,{error:'请从字幕工作台提交。'});
  const length=Number(req.headers['content-length']);if(length>MAX_BODY)return json(res,413,{error:'单段音频太大。'});
  let pcm;try{pcm=await body(req)}catch{return json(res,400,{error:'音频数据格式或大小不正确。'})}
  if(pcm.length<2||pcm.length%2)return json(res,400,{error:'音频格式不正确。'});
  const duration=pcm.length/(RATE*2);
  const finish=await begin(req,res,'cloud_asr',asrCents(pcm.length));if(!finish)return;
  let cues;
  try{
   const ip=String(req.headers['x-vercel-forwarded-for']||req.socket?.remoteAddress||'unknown').split(',')[0].trim();
   if(cfg.quota&&!await trialBudget(cfg,ip,Math.max(1,Math.ceil(duration)),fetchImpl))throw new Error('provider quota');
   const auth=await authorize(cfg);const headers={'Content-Type':'application/json'};
   if(auth.bearer)headers.Authorization='Bearer '+auth.bearer;
   const reply=await fetchImpl(ASR_URL,{method:'POST',headers,
      body:JSON.stringify({...(auth.access_token?{access_token:auth.access_token}:{}),rate:RATE,cuid:randomUUID(),model:'qianfan-asr-v1',speech:wave(pcm).toString('base64'),enable_detail:1,enable_subtitle:1,subtitle_punc:1}),
      signal:AbortSignal.timeout(52000)});
   const r=await reply.json().catch(()=>({}));
   if(!reply.ok||r.error_code!==0)throw new Error('provider failed');
   cues=normalize(r,duration);
   if(!cues.length&&Array.isArray(r.result)&&r.result.some(x=>typeof x==='string'&&x.trim()))throw new Error('no timestamps');
  }catch{
   try{await finish(false);}catch{return json(res,503,{error:'识别未完成，额度状态暂无法确认。'});}
   return json(res,503,{error:'云端识别未完成，本段额度已退回。'});
  }
  try{await finish(true);}catch{return json(res,503,{error:'识别额度状态暂无法确认。'});}
  return json(res,200,{cues});
 };
}
const precise=createPreciseSubtitle('baidu');
const legacy=createBaiduHandler();
export default function route(req,res){
 if(req.query?.__bowen_subtitle_translate==='1'||(req.url||'').split('?')[0]==='/api/subtitle-translate')return subtitleTranslateRoute(req,res);
 if(req.query?.billing==='precise')return precise(req,res);
 if(process.env.BOWEN_PRECISE_CUTOVER==='1'){
  res.setHeader('Cache-Control','private, no-store');
  if(req.method==='GET')return res.status(200).json({available:false,requires_quote:true});
  return res.status(409).json({error:'此云端功能需要先确认价格，请更新到最新版。'});
 }
 return legacy(req,res);
}
