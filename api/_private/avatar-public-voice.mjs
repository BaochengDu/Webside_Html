import {createHash} from 'node:crypto';
import {cookieName,identify,settings,siteAllowed} from './credits.mjs';
import {beforeWebSession} from './web-session.mjs';

const bucket='bowen-avatar-voice', catalogFile='avatar-voice-v1/catalog.json';
const LIMIT=270000;
const templates={
 egg:['哎，对了，你那边今天天气怎么样？','我突然想起来，你最近累不累啊？','说个别的，你最近有听到什么好听的歌吗？','哎，你今天有吃到什么好吃的吗？'],
 requested:['对了，你刚说想听我声音来着。为啥突然想听啊？','行啊，给你发一条。哎，你最近过得怎么样？']
};
const packSHA='b596b9f4b3d7c5775aa571583eade5cf9fb844a213a6a7b76e596385200068e8';

function cleanCatalogue(raw){
 if(typeof raw!=='string'||Buffer.byteLength(raw)>LIMIT)return null;
 if(createHash('sha256').update(raw).digest('hex')!==packSHA)return null;
 let d;try{d=JSON.parse(raw);}catch{return null;}
 if(d?.version!==1||!Array.isArray(d.clips)||d.clips.length!==6)return null;
 const grouped={egg:[],requested:[]};
 for(const x of d.clips){
  if(!['egg','requested'].includes(x?.kind)||!templates[x.kind].includes(x.transcript)||x.mime!=='audio/mpeg'||
   !Number.isInteger(x.duration_ms)||x.duration_ms<650||x.duration_ms>12000||typeof x.audio_b64!=='string'||
   x.audio_b64.length<1200||x.audio_b64.length>55000||!/^[A-Za-z0-9+/]+={0,2}$/.test(x.audio_b64)||
   grouped[x.kind].some(y=>y.transcript===x.transcript))return null;
  const audio=Buffer.from(x.audio_b64,'base64');
  if(audio.length<1000||audio.length>40000||
   !(audio.toString('ascii',0,3)==='ID3'||audio[0]===0xff&&(audio[1]&0xe0)===0xe0))return null;
  grouped[x.kind].push({audio_b64:x.audio_b64,mime:x.mime,duration_ms:x.duration_ms,transcript:x.transcript});
 }
 return grouped.egg.length===templates.egg.length&&grouped.requested.length===templates.requested.length?grouped:null;
}

export function createPublicAvatarVoice({env=process.env,net=fetch,now=Date.now}={}){
 let cache=null,until=0,minute=-1,counts=new Map();
 const bad=(res,code,error)=>res.status(code).json({error});
 const hostAllowed=h=>(env.BOWEN_WEB_ORIGIN||'https://dubaocheng.com,https://duyuetong.com').split(',').some(x=>x.trim()==='https://'+h);
 const call=(cfg,path,opts={})=>net(cfg.host+path,{...opts,
  headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),...opts.headers},
  signal:AbortSignal.timeout(6500),cache:'no-store',redirect:'error'});
 async function data(cfg){
  if(cache&&now()<until)return cache;
  const r=await call(cfg,'/storage/v1/object/authenticated/'+bucket+'/'+catalogFile);
  if(!r.ok)return null;
  const raw=await r.text();
  cache=cleanCatalogue(raw);
  if(cache)until=now()+90_000;
  return cache;
 }
 async function verifyBucket(cfg,create){
  const path='/storage/v1/bucket/'+bucket;
  let r=await call(cfg,path);
  if(r.ok)return (await r.json())?.public===false;
  if(!create||![400,404].includes(r.status))return false;
  const post=await call(cfg,'/storage/v1/bucket',{method:'POST',headers:{'Content-Type':'application/json'},
   body:JSON.stringify({id:bucket,name:bucket,public:false,allowed_mime_types:['application/json'],file_size_limit:LIMIT})});
  if(!post.ok&&post.status!==409&&post.status!==400)return false;
  r=await call(cfg,path);
  return r.ok&&(await r.json())?.public===false;
 }
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Authorization, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const h=req.headers||{}, setup=req.query?.setup==='1';
  if(!hostAllowed(h.host)||h['sec-fetch-site']==='cross-site'||(h.origin&&h.origin!=='https://'+h.host))return bad(res,403,'请从潼Chat打开。');
  if(!['GET','POST'].includes(req.method)||req.method==='POST'&&!setup){res.setHeader('Allow','GET');return bad(res,405,'请求方式不支持。');}
  if(setup&&h['x-bowen-owner-voice']!=='1')return bad(res,403,'仅接受站长设置页的请求。');
  const cfg=settings(env);
  if(!cfg||env.BOWEN_PUBLIC_VOICE_DISABLED==='1')return bad(res,503,'语音暂未开放。');
  try{
   const cookie=(h.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
   const bearer=typeof h.authorization==='string'?h.authorization.match(/^Bearer ([-.\w]{1,3800})$/)?.[1]:null;
   let token=cookie||(!setup?bearer:null);
   if(cookie||h.cookie){
    const refresh=beforeWebSession({req,res,cfg,net});if(refresh)token=(await refresh)||token;
   }
   const actor=await identify(cfg,token,net);
   if(!actor)return bad(res,401,'请先登录潼Chat。');
   if(setup){
    const q=new URLSearchParams({select:'username,role',id:'eq.'+actor,limit:'1'});
    const r=await net(cfg.host+'/rest/v1/profiles?'+q,{headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token},
     signal:AbortSignal.timeout(4500),cache:'no-store',redirect:'error'});
    if(!r.ok)return bad(res,503,'暂时无法核对站长身份。');
    const a=await r.json();
    if(!Array.isArray(a)||a.length!==1||a[0]?.username!=='bowen'||a[0]?.role!=='owner')return bad(res,403,'只有 @bowen 可以配置。');
    if(req.method==='GET')return res.status(200).json({owner:true,ready:!!await data(cfg)});
    if(h.origin!=='https://'+h.host||!siteAllowed(req,env))return bad(res,403,'请从站长设置页提交。');
    if(!/^application\/json(?:\s*;|$)/i.test(h['content-type']||''))return bad(res,415,'需要 JSON 文件。');
    if(Number(h['content-length'])>LIMIT)return bad(res,413,'语音包过大。');
    const raw=typeof req.body==='string'?req.body:JSON.stringify(req.body??null);
    const compiled=cleanCatalogue(raw);
    if(!compiled)return bad(res,400,'请上传这次发给你的合成语音包。');
    if(!await verifyBucket(cfg,true))return bad(res,503,'无法建立或确认私有语音存储。');
    const write=await call(cfg,'/storage/v1/object/'+bucket+'/'+catalogFile,{method:'POST',headers:{'Content-Type':'application/json','x-upsert':'true'},body:raw});
    if(!write.ok)return bad(res,503,'写入语音包失败，请重试。');
    cache=null;until=0;
    if(!await data(cfg))return bad(res,503,'语音包写入后读取核验未通过。');
    return res.status(200).json({owner:true,ready:true});
   }
   const kind=req.query?.kind,pick=req.query?.pick??'0';
   if(!['egg','requested'].includes(kind)||typeof pick!=='string'||!/^\d{1,7}$/.test(pick))
    return bad(res,400,'无效的语音请求。');
   const m=Math.floor(now()/60000);
   if(m!==minute){minute=m;counts.clear();}
   if(counts.size>2048||((counts.get(actor)||0)>=8))return bad(res,429,'请晚一点再试语音。');
   counts.set(actor,(counts.get(actor)||0)+1);
   const all=await data(cfg);if(!all)return bad(res,404,'合成语音暂未准备好，文字聊天照常。');
   return res.status(200).json(all[kind][Number(pick)%all[kind].length]);
  }catch{return bad(res,503,'语音暂时无法播放，文字聊天照常。');}
 };
}
export default createPublicAvatarVoice();
