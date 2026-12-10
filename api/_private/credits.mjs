import {beforeWebSession} from './web-session.mjs';
const UUID=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const data=(r,s,error)=>r.status(s).json({error});
export const cookieName='__Host-bowen-cloud';
export function settings(env,{requireServer=true}={}) {
  const host=env.BOWEN_SUPABASE_URL||env.SUPABASE_URL, publicKey=env.BOWEN_SUPABASE_ANON_KEY||env.SUPABASE_PUBLISHABLE_KEY||env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY||env.SUPABASE_ANON_KEY, serviceKey=env.BOWEN_SUPABASE_SERVICE_KEY||env.SUPABASE_SERVICE_ROLE_KEY||env.SUPABASE_SECRET_KEY;
  if(!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(host||'')||!publicKey||(requireServer&&!serviceKey))return null;
  return {host,publicKey,serviceKey};
}
export function siteAllowed(req,env){
  const origins=(env.BOWEN_WEB_ORIGIN||'https://dubaocheng.com,https://duyuetong.com').split(',').map(x=>x.trim());
  const origin=req.headers.origin;
  if(typeof origin!=='string')return false;
  if(origins.includes(origin))return true;
  // Accept only this deployment's exact Vercel address for protected release checks.
  const deployment=env.VERCEL_URL;
  return env.BOWEN_STAGED_CHECK==='1'&&/^[a-z0-9-]+\.vercel\.app$/.test(deployment||'')
    &&req.headers.host===deployment&&origin==='https://'+deployment;
}
export async function identify(config,token,net=fetch){
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return null;
  const r=await net(config.host+'/auth/v1/user',{headers:{apikey:config.publicKey,Authorization:'Bearer '+token},cache:'no-store',signal:AbortSignal.timeout(5000)});
  if(r.status===401||r.status===403)return null;
  if(!r.ok)throw new Error('identity unavailable');
  const u=await r.json();
  return UUID.test(u?.id||'')&&u.email_confirmed_at?u.id:null;
}
export function creditGuard({env=process.env,net=fetch}={}){
  return async function begin(req,res,kind,cost){
    const cfg=settings(env),requestID=req.headers['x-bowen-request'];
    if(env.BOWEN_CREDIT_RELEASE!=='1'||!cfg||!siteAllowed(req,env)){data(res,503,'云端额度暂不可用。');return null;}
    if(typeof requestID!=='string'||!UUID.test(requestID)){data(res,400,'请求缺少有效的任务编号。');return null;}
    const rpc=async(fn,body)=>{
      const r=await net(cfg.host+'/rest/v1/rpc/'+fn,{method:'POST',headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),'Content-Type':'application/json'},body:JSON.stringify(body),cache:'no-store',signal:AbortSignal.timeout(7000)});
      if(!r.ok)throw new Error('credit operation failed');
      return r.json();
    };
    try{
      const refresh=beforeWebSession({req,res,cfg,net});if(refresh)await refresh;
      const token=(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
      const u=await identify(cfg,token,net);
      if(!u){data(res,401,'请先登录账户，再使用云端功能。');return null;}
      const p={p_user:u,p_request:requestID};
      const result=await rpc('bowen_reserve_credit',{...p,p_kind:kind,p_cost:cost});
      if(result==='insufficient'){data(res,402,'潼币不足，可以换用免费工具。');return null;}
      if(result==='daily_limit'){data(res,429,'本站今天的云端试用额度已用完，可以继续用免费工具。');return null;}
      if(result==='duplicate'){data(res,409,'这笔任务已处理，请勿重复提交。');return null;}
      if(result!=='reserved'){data(res,403,'请先完成邮箱验证。');return null;}
      return async success=>{
        const result=await rpc('bowen_finish_credit',{...p,p_success:success});
        if(result!==(success?'paid':'refunded'))throw new Error('unexpected credit status');
        if(success)res.setHeader('X-Bowen-Credit-Cents',String(cost));
      };
    }catch{data(res,503,'暂时无法核对潼币，请稍后再试。');return null;}
  };
}
