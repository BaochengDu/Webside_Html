import accountConfigRoute from './_private/account-config-route.mjs';
import {createHmac} from 'node:crypto';
import {isIP} from 'node:net';
import {cookieName,settings,siteAllowed} from './_private/credits.mjs';

import {issueWebSession,sessionCookie,clearWebMarkers} from './_private/web-session.mjs';

const bad='账号 ID 或密码不正确。';
const signInPath='/auth/v1/token?grant_type=password';
const nativeHeader='x-bowen-native-session';
const refreshOK=t=>typeof t==='string'&&/^[-.A-Za-z0-9_]{1,2048}$/.test(t);
const sleep=ms=>new Promise(resolve=>setTimeout(resolve,ms));
export function createAccountLogin({env=process.env,net=fetch,now=Date.now,pause=sleep}={}){
  return async function(req,res){
    if(req.query?.__bowen_account_config==='1'||(req.url||'').split('?')[0]==='/api/account-config')return accountConfigRoute(req,res);
    res.setHeader('Cache-Control','private, no-store');
    const reply=(status,error)=>res.status(status).json({error});
    if(req.method!=='POST'){res.setHeader('Allow','POST');return reply(405,'请在登录页操作。');}
    if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return reply(403,'请在登录页操作。');
    res.setHeader('Vary','Origin, X-Bowen-Native-Session');
    const opt=req.headers[nativeHeader], native=opt==='1';
    // Native opt-in is just content negotiation. Only successful password authentication
    // grants this user's refresh credential. Do not expose it to browser fetch clients.
    if(opt!==undefined&&(!native||req.headers['sec-fetch-mode']!==undefined||req.headers['sec-fetch-site']!==undefined
      ||req.headers['sec-fetch-dest']!==undefined||req.headers['sec-fetch-user']!==undefined))return reply(403,'请从安卓版登录。');
    if(Number(req.headers['content-length'])>2048)return reply(400,bad);
    let body;
    try{body=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return reply(400,bad);}
    const name=typeof body?.username==='string'?body.username.trim().replace(/^@/,'').toLowerCase():'';
    const password=body?.password;
    if(!/^[a-z0-9_]{3,32}$/.test(name)||typeof password!=='string'||!password||Buffer.byteLength(password)>256)return reply(400,bad);
    const cfg=settings(env);
    if(!cfg)return reply(503,'账号 ID 登录暂不可用，可以切换到邮箱登录。');
    const received=env.VERCEL==='1'?req.headers['x-vercel-forwarded-for']:req.socket?.remoteAddress;
    const raw=typeof received==='string'?received.split(',')[0].trim():'';
    const ip=isIP(raw)?raw:'unavailable';
    const key=field=>createHmac('sha256',cfg.serviceKey).update('bowen-id-login/v1|'+field).digest('hex');
    const entered=now(), ipKey=key('ip|'+ip), pairKey=key('pair|'+ip+'|'+name);
    try{
      const result=await net(cfg.host+'/rest/v1/rpc/bowen_resolve_account_login',{method:'POST',headers:{apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),'Content-Type':'application/json'},
        body:JSON.stringify({p_name:name,p_ip:ipKey,p_pair:pairKey}),cache:'no-store',signal:AbortSignal.timeout(6000)});
      if(!result.ok)throw Error();
      const resolver=await result.json();
      if(!resolver?.allowed){res.setHeader('Retry-After','600');return reply(429,'尝试次数过多，请稍后再试。');}
      // Always use the same Auth password endpoint and response shape, including unknown IDs.
      const matches=typeof resolver.email==='string'&&resolver.email.length>0;
      const auth=await net(cfg.host+signInPath,{method:'POST',headers:{apikey:cfg.publicKey,'Content-Type':'application/json'},
        body:JSON.stringify({email:matches?resolver.email:'unknown-'+key('missing|'+name).slice(0,20)+'@example.invalid',password}),
        cache:'no-store',signal:AbortSignal.timeout(8000)});
      if(!matches||!auth.ok){
        const remaining=420-(now()-entered);
        if(remaining>0)await pause(remaining);
        if(auth.status===429){res.setHeader('Retry-After','600');return reply(429,'尝试次数过多，请稍后再试。');}
        if(auth.status>=500)throw Error();
        return reply(401,bad);
      }
      const data=await auth.json(), token=data?.access_token;
      if(typeof token!=='string'||token.length>3800||!/^[-.\w]+$/.test(token)||!data.user?.email_confirmed_at)return reply(401,bad);
      const seconds=Math.max(1,Math.min(3600,Number.isSafeInteger(data.expires_in)?data.expires_in:3600));
      if(native&&!refreshOK(data.refresh_token))return reply(503,'暂时无法建立安卓登录，请重试。');
      if(native){
        const access=sessionCookie(cookieName,token,seconds);
        const hadWeb=/(^|;\s*)__Host-bowen-web(?:-generation)?=/.test(req.headers.cookie||'');
        res.setHeader('Set-Cookie',hadWeb?[access,...clearWebMarkers()]:access);
        return res.status(200).json({refresh_token:data.refresh_token});
      }
      if(!issueWebSession(req,res,cfg,token,data.refresh_token))return reply(503,'暂时无法建立网页登录，请重试。');
      return res.status(204).end();
    }catch{return reply(503,'账号 ID 登录暂不可用，可以切换到邮箱登录。');}
  };
}
export default createAccountLogin();
