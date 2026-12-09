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
 const cap=Number(env.SUBTITLE_TRIAL_CAP_SECONDS);
 if(env.SUBTITLE_BAIDU_ENABLED!=='1'||!Number.isInteger(cap)||cap<100||cap>36000||
    !/^[a-zA-Z0-9_-]{8,40}$/.test(env.SUBTITLE_TRIAL_ID||'')||
    !env.SUBTITLE_BAIDU_QIANFAN_KEY||!env.KV_REST_API_URL||!env.KV_REST_API_TOKEN) return null;
 return {cap,id:env.SUBTITLE_TRIAL_ID,key:env.SUBTITLE_BAIDU_QIANFAN_KEY,redis:env.KV_REST_API_URL,token:env.KV_REST_API_TOKEN};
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
 return async function subtitleBaidu(req,res){
  res.setHeader('Cache-Control','no-store');
  const cfg=config(env);
  if(req.method==='GET')return json(res,200,{available:!!cfg});
  if(req.method!=='POST'){res.setHeader('Allow','GET, POST');return json(res,405,{error:'只支持提交音频。'})}
  if(!cfg)return json(res,503,{error:'百度试用暂未开放，请使用本地模型。'});
  if(!allowed(req)||req.headers['content-type']!=='application/octet-stream')return json(res,403,{error:'请从字幕工作台提交。'});
  const length=Number(req.headers['content-length']);if(length>MAX_BODY)return json(res,413,{error:'单段音频太大。'});
  let pcm;try{pcm=await body(req)}catch{return json(res,400,{error:'音频数据格式或大小不正确。'})}
  if(pcm.length<2||pcm.length%2)return json(res,400,{error:'音频格式不正确。'});
  const duration=pcm.length/(RATE*2);
  try{
   // Reserve before upstream call. Do not retry or refund the reservation on unknown upstream outcomes.
   const ip=String(req.headers['x-vercel-forwarded-for']||req.socket?.remoteAddress||'unknown').split(',')[0].trim();
   // Sum per-call seconds conservatively rather than rounding down.
   if(!await trialBudget(cfg,ip,Math.max(1,Math.ceil(duration)),fetchImpl))return json(res,429,{error:'百度限量试用额度已用完，请改用本地识别。'});
   const reply=await fetchImpl(ASR_URL,{method:'POST',headers:{Authorization:'Bearer '+cfg.key,'Content-Type':'application/json'},
      body:JSON.stringify({rate:RATE,cuid:randomUUID(),model:'qianfan-asr-v1',speech:wave(pcm).toString('base64'),enable_detail:1,enable_subtitle:1,subtitle_punc:1}),
      signal:AbortSignal.timeout(52000)});
   const r=await reply.json().catch(()=>({}));
   if(!reply.ok||r.error_code!==0)return json(res,502,{error:'百度暂未返回转写结果，请改用本地识别。'});
   const cues=normalize(r,duration);
   if(!cues.length&&Array.isArray(r.result)&&r.result.some(x=>typeof x==='string'&&x.trim()))
      return json(res,502,{error:'百度没有返回字幕时间轴，请改用本地识别。'});
   return json(res,200,{cues});
  }catch{return json(res,503,{error:'百度试用暂不可用，请改用本地识别。'})}
 };
}
export default createBaiduHandler();
