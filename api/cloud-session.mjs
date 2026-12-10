import {cookieName,identify,settings,siteAllowed} from './_private/credits.mjs';

const tokenValid=s=>typeof s==='string'&&s.length>0&&s.length<=3800&&/^[-.\w]+$/.test(s);
const cookie=(token,age)=>cookieName+'='+token+'; Path=/; Secure; HttpOnly; SameSite=Strict; Max-Age='+age;
const plain=o=>o!==null&&typeof o==='object'&&!Array.isArray(o);
const uuid=/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const feedback='/rest/v1/feedback';
const rpc='/rest/v1/rpc/';
function operation(action,args){
  if(action==='feedback_list'&&['auto','mine'].includes(args.scope??'auto'))
    return [rpc+'bowen_feedback_list','POST',{p_scope:args.scope??'auto'}];
  if(action==='feedback_create'&&typeof args.category==='string'&&typeof args.subject==='string'&&typeof args.body==='string')
    return [feedback,'POST',{category:args.category,subject:args.subject,body:args.body},'return=minimal'];
  if(action==='feedback_status'&&typeof args.id==='string'&&uuid.test(args.id)&&['new','in_review','resolved','closed'].includes(args.status)){
    const reply=typeof args.reply==='string'?args.reply.trim():null;
    if(args.status==='resolved'){
      if(!reply||Array.from(reply).length>3000)return null;
    }else if(args.reply!=null)return null;
    return [rpc+'bowen_feedback_status','POST',{p_id:args.id,p_status:args.status,p_reply:reply}];
  }
  if(action==='nickname_save'&&typeof args.nickname==='string'&&Array.from(args.nickname.trim()).length>=1&&Array.from(args.nickname.trim()).length<=40)
    return [rpc+'bowen_save_nickname','POST',{p_nickname:args.nickname.trim()}];
  if(action==='bowen_account')return [rpc+action,'POST',{}];
  if(action==='bowen_staff_accounts'&&typeof args.p_search==='string'&&args.p_search.length<=40)
    return [rpc+action,'POST',{p_search:args.p_search}];
  if(action==='bowen_owner_set_role'&&uuid.test(args.p_user||'')&&['user','admin'].includes(args.p_role))
    return [rpc+action,'POST',{p_user:args.p_user,p_role:args.p_role}];
  if(action==='bowen_owner_set_balance'&&uuid.test(args.p_user||'')&&Number.isSafeInteger(args.p_balance)&&args.p_balance>=0&&args.p_balance<=1e12&&typeof args.p_reason==='string'&&args.p_reason.trim()&&args.p_reason.length<=120)
    return [rpc+action,'POST',{p_user:args.p_user,p_balance:args.p_balance,p_reason:args.p_reason}];
  return null;
}
export function createCloudSession({env=process.env,net=fetch}={}){
  return async function(req,res){
    res.setHeader('Cache-Control','private, no-store');
    res.setHeader('Vary','Origin, Cookie');
    if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host)return res.status(403).json({error:'只允许本站操作'});
    const cfg=settings(env,{requireServer:false});
    const prior=(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
    const headers=t=>({apikey:cfg.publicKey,Authorization:'Bearer '+t});
    if(req.method==='DELETE'){
      res.setHeader('Set-Cookie',cookie('',0));
      if(!tokenValid(prior))return res.status(204).end();
      if(!cfg)return res.status(503).end();
      try{
        const r=await net(cfg.host+'/auth/v1/logout?scope=local',{method:'POST',headers:headers(prior),cache:'no-store',signal:AbortSignal.timeout(8000)});
        return res.status(r.ok||r.status===401||r.status===403?204:503).end();
      }catch{return res.status(503).end();}
    }
    if(req.method==='POST'){
      const token=req.headers.authorization?.match(/^Bearer ([-.\w]+)$/)?.[1];
      if(!cfg)return res.status(503).end();
      if(!tokenValid(token))return res.status(401).end();
      try{
        if(!await identify(cfg,token,net))return res.status(401).end();
        res.setHeader('Set-Cookie',cookie(token,3600));
        return res.status(204).end();
      }catch{return res.status(503).end();}
    }
    if(req.method!=='PUT'){res.setHeader('Allow','POST, PUT, DELETE');return res.status(405).end();}
    if(!tokenValid(prior))return res.status(401).end();
    if(!cfg)return res.status(503).end();
    if(!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return res.status(415).end();
    if(Number(req.headers['content-length'])>18000)return res.status(413).end();
    try{
      const body=typeof req.body==='string'?JSON.parse(req.body):req.body;
      if(!plain(body)||!plain(body.args??{})||typeof body.action!=='string')return res.status(400).end();
      const op=operation(body.action,body.args??{});
      if(!op)return res.status(400).end();
      const [path,method,payload,prefer]=op;
      const upstream=await net(cfg.host+path,{method,headers:{...headers(prior),...(payload===undefined?{}:{'Content-Type':'application/json'}),...(prefer?{Prefer:prefer}:{})},body:payload===undefined?undefined:JSON.stringify(payload),cache:'no-store',signal:AbortSignal.timeout(12000)});
      if(upstream.status===401)res.setHeader('Set-Cookie',cookie('',0));
      if(!upstream.ok)return res.status(upstream.status>=500?503:upstream.status).end();
      const raw=await upstream.text();
      return raw?res.status(upstream.status).json(JSON.parse(raw)):res.status(upstream.status).end();
    }catch{return res.status(503).end();}
  };
}
export default createCloudSession();
