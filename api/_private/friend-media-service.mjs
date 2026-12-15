import {cookieName,identify,settings} from './credits.mjs';

export const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v);
export function mediaServices(req,env,net=fetch){
 const cfg=settings(env);
 if(!cfg)throw Error('unconfigured');
 const headers={apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{})};
 const call=(path,opt={})=>net(cfg.host+path,{...opt,headers:{...headers,...opt.headers},cache:'no-store',signal:AbortSignal.timeout(9000)});
 const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(s=>s.trim()).find(s=>s.startsWith(cookieName+'='))?.slice(cookieName.length+1);
 return {
  actor:()=>identify(cfg,token,net),
  async op(op,actor,p={}){
   const r=await call('/rest/v1/rpc/bowen_friend_media_op',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({op,actor,p})});
   if(!r.ok)throw Error('friends media datastore unavailable');
   return r.json();
  },
  async ownerEdit(op,actor,p={}){
   const r=await call('/rest/v1/rpc/bowen_moments_owner_edit',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({op,actor,p})});
   if(!r.ok)throw Error('moments edit unavailable');
   return r.json();
  },
  async moderation(op,actor,p={}){
   const r=await call('/rest/v1/rpc/bowen_moments_moderation',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({op,actor,p})});
   if(!r.ok)throw Error('moments moderation unavailable');
   return r.json();
  },
  async person(actor,p){
   const r=await call('/rest/v1/rpc/bowen_personal_moments',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({actor,p})});
   if(!r.ok)throw Error('personal moments unavailable');
   return r.json();
  },
  object:(key,read=false,opt={})=>call('/storage/v1/object/'+(read?'authenticated/':'')+'bowen-album/'+key,opt),
  remove:keys=>call('/storage/v1/object/bowen-album',{method:'DELETE',headers:{'Content-Type':'application/json'},body:JSON.stringify({prefixes:keys})})
 };
}
