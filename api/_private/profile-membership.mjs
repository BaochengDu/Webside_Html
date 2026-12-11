// Membership date is returned only in the signed-in profile endpoint.
const handle=/^[a-z0-9_]{3,32}$/;
const stamp=/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/;
export async function readProfileMembership(cfg,net,username,now=Date.now()){
 if(typeof username!=='string'||!handle.test(username)||!cfg.serviceKey)return null;
 const q=new URLSearchParams({select:'username,memberships(active_from,expires_at,revoked_at)',username:'eq.'+username,limit:'1'});
 const headers={apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{})};
 try{
  const r=await net(cfg.host+'/rest/v1/profiles?'+q,{headers,signal:AbortSignal.timeout(2200),cache:'no-store',redirect:'error'});
  if(!r.ok)return null;
  const a=await r.json();
  if(!Array.isArray(a)||a.length!==1||a[0]?.username!==username)return null;
  const relation=a[0].memberships;
  const m=Array.isArray(relation)?(relation.length===1?relation[0]:null):relation;
  if(!m||m.revoked_at!==null||typeof m.active_from!=='string'||!stamp.test(m.active_from))return null;
  const active=Date.parse(m.active_from);
  if(!Number.isFinite(active)||active>now)return null;
  if(m.expires_at==='infinity')return {permanent:true,expires_on:null};
  if(typeof m.expires_at!=='string'||!stamp.test(m.expires_at))return null;
  const expires=Date.parse(m.expires_at);
  if(!Number.isFinite(expires)||expires<=now)return null;
  return {permanent:false,expires_on:new Date(expires+8*60*60*1000).toISOString().slice(0,10)};
 }catch{return null;}
}
