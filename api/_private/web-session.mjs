import {createCipheriv,createDecipheriv,createHash,createHmac,hkdfSync,randomBytes,timingSafeEqual} from 'node:crypto';
export const WEB_SESSION_SECONDS=4*24*60*60;
const accessName='__Host-bowen-cloud',webName='__Host-bowen-web',logoutName='__Host-bowen-web-logout',generationName='__Host-bowen-web-generation';
const b64=/^[A-Za-z0-9_-]+$/;
const generationOK=g=>typeof g==='string'&&/^[A-Za-z0-9_-]{24}$/.test(g);
const safe=t=>typeof t==='string'&&t.length>0&&t.length<=3800&&/^[-.\w]+$/.test(t);
export const refreshOK=t=>typeof t==='string'&&t.length>0&&t.length<=1024&&/^[-.\w]+$/.test(t);
const uuid=/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i;
const secs=()=>Math.floor(Date.now()/1000);
const attrs='; Path=/; Secure; HttpOnly; SameSite=Strict; Max-Age=';
export const sessionCookie=(name,value,age)=>name+'='+value+attrs+age;
const get=(req,name)=>typeof req.headers.cookie==='string'?req.headers.cookie.split(';').map(s=>s.trim()).find(s=>s.startsWith(name+'='))?.slice(name.length+1):undefined;
function claims(jwt){
 try{const c=JSON.parse(Buffer.from(jwt.split('.')[1],'base64url').toString('utf8'));
 return Number.isSafeInteger(c.exp)&&uuid.test(c.session_id||'')&&uuid.test(c.sub||'')?c:null;}catch{return null;}
}
const key=(cfg,info='v1/aes-256-gcm')=>cfg?.serviceKey?Buffer.from(hkdfSync('sha256',cfg.serviceKey,'bowen-web-session',info,32)):null;
const aad=req=>Buffer.from('bowen-web-4day/v1|'+String(req.headers.host||'').toLowerCase(),'utf8');
const marker=(req,cfg,state)=>createHmac('sha256',key(cfg,'v1/generation-hmac')).update(aad(req)).update('|'+state.gen+'|'+state.sid+'|'+state.sub).digest('base64url');
const hasMarker=(req,cfg,state,value)=>typeof value==='string'&&value.length===43&&b64.test(value)&&timingSafeEqual(Buffer.from(marker(req,cfg,state)),Buffer.from(value));
function seal(req,cfg,data){
 const k=key(cfg);if(!k)throw Error('web session configuration missing');
 const iv=randomBytes(12),c=createCipheriv('aes-256-gcm',k,iv);c.setAAD(aad(req));
 return Buffer.concat([iv,c.update(JSON.stringify(data),'utf8'),c.final(),c.getAuthTag()]).toString('base64url');
}
function open(req,cfg,value){
 const k=key(cfg);if(!k)throw Error('web session configuration missing');
 if(value.length>2800||!b64.test(value))return null;
 try{
  const raw=Buffer.from(value,'base64url');if(raw.length<29)return null;
  const d=createDecipheriv('aes-256-gcm',k,raw.subarray(0,12));d.setAAD(aad(req));d.setAuthTag(raw.subarray(-16));
  const p=JSON.parse(Buffer.concat([d.update(raw.subarray(12,-16)),d.final()]).toString('utf8'));
  return refreshOK(p.r)&&generationOK(p.gen)&&Number.isSafeInteger(p.until)&&uuid.test(p.sid||'')&&uuid.test(p.sub||'')?p:null;
 }catch{return null;}
}
function write(req,res,cfg,token,state,now=secs(),login=false){
 const c=claims(token);
 if(!c||c.sub!==state.sub||c.session_id!==state.sid||c.exp<=now||state.until<=now)throw Error('web session mismatch');
 res.setHeader('Set-Cookie',[sessionCookie(accessName,token,Math.min(3600,c.exp-now,state.until-now)),sessionCookie(webName,seal(req,cfg,state),state.until-now),...(login?[sessionCookie(logoutName,'',0),sessionCookie(generationName,marker(req,cfg,state),state.until-now)]:[])]);
}
export function issueWebSession(req,res,cfg,access,refresh,now=secs()){
 const c=safe(access)?claims(access):null;
 if(!c||!refreshOK(refresh))return false;
 write(req,res,cfg,access,{r:refresh,gen:randomBytes(18).toString('base64url'),until:now+WEB_SESSION_SECONDS,sid:c.session_id,sub:c.sub},now,true);
 return true;
}
export const clearWebMarkers=()=>[sessionCookie(webName,'',0),sessionCookie(logoutName,'',0),sessionCookie(generationName,'',0)];
export const clearWebSession=(res,logout=false)=>res.setHeader('Set-Cookie',[sessionCookie(accessName,'',0),sessionCookie(webName,'',0),...(logout?[sessionCookie(logoutName,'1',WEB_SESSION_SECONDS),sessionCookie(generationName,'',0)]:[])]);
function replaceAccess(req,token){
 const rest=String(req.headers.cookie||'').split(';').map(s=>s.trim()).filter(s=>s&&!s.startsWith(accessName+'='));
 if(token)rest.unshift(accessName+'='+token);
 req.headers.cookie=rest.join('; ');
}
const flights=new Map();
async function exchange(cfg,refresh,net){
 const identity=createHash('sha256').update(cfg.host+'|'+refresh).digest('base64url');
 if(flights.has(identity))return flights.get(identity);
 const task=(async()=>{
  const r=await net(cfg.host+'/auth/v1/token?grant_type=refresh_token',{method:'POST',headers:{apikey:cfg.publicKey,'Content-Type':'application/json'},
     body:JSON.stringify({refresh_token:refresh}),redirect:'error',cache:'no-store',signal:AbortSignal.timeout(6500)});
  if([400,401,403].includes(r.status))return null;
  if(!r.ok)throw Error('auth temporarily unavailable');
  const t=await r.json();
  const c=safe(t?.access_token)?claims(t.access_token):null;
  if(!c||!refreshOK(t?.refresh_token))throw Error('auth response invalid');
  return {access:t.access_token,refresh:t.refresh_token,claims:c};
 })();
 flights.set(identity,task);
 try{return await task;}finally{flights.delete(identity);}
}
export async function acceptWebHandoff(req,res,cfg,access,refresh,net){
 const prior=safe(access)?claims(access):null;
 if(!prior||!refreshOK(refresh))return false;
 const next=await exchange(cfg,refresh,net);
 if(!next||next.claims.sub!==prior.sub||next.claims.session_id!==prior.session_id)return false;
 return issueWebSession(req,res,cfg,next.access,next.refresh);
}
function mayRefresh(req){
 const origin=req.headers.origin, site=req.headers['sec-fetch-site'];
 return (!origin||origin==='https://'+req.headers.host)&&(!site||site==='same-origin'||site==='none');
}
export async function renewWebSession(req,res,cfg,net=fetch,{forLogout=false,now=secs()}={}){
 const value=get(req,webName), prior=get(req,accessName);
 const generation=get(req,generationName);
 if(!mayRefresh(req))return prior;
 if(!value){if(!generation)return prior;if(!forLogout){clearWebSession(res);replaceAccess(req,null);}return null;}
 if(!forLogout&&get(req,logoutName)==='1'){clearWebSession(res);replaceAccess(req,null);return null;}
 const state=open(req,cfg,value);
 if(!state||state.until<=now||!hasMarker(req,cfg,state,generation)){
  if(!forLogout){clearWebSession(res);replaceAccess(req,null);}
  return null;
 }
 const old=safe(prior)?claims(prior):null;
 if(old&&old.exp>now&&old.sub===state.sub&&old.session_id===state.sid)return prior;
 const next=await exchange(cfg,state.r,net);
 if(!next||next.claims.sub!==state.sub||next.claims.session_id!==state.sid){
  if(!forLogout){clearWebSession(res);replaceAccess(req,null);}
  return null;
 }
 if(!forLogout){write(req,res,cfg,next.access,{...state,r:next.refresh},now);replaceAccess(req,next.access);}
 return next.access;
}
export function beforeWebSession({req,res,cfg,net}){
 if((!get(req,webName)&&!get(req,generationName))||!mayRefresh(req))return null;
 return renewWebSession(req,res,typeof cfg==='function'?cfg():cfg,net);
}
