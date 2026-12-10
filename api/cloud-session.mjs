import {cookieName,identify,settings,siteAllowed} from './_private/credits.mjs';
export default async function(req,res){
  res.setHeader('Cache-Control','no-store');
  if(!siteAllowed(req,process.env))return res.status(403).json({error:'只允许本站操作'});
  if(req.method==='DELETE'){
    res.setHeader('Set-Cookie',cookieName+'=; Path=/; Secure; HttpOnly; SameSite=Strict; Max-Age=0');
    return res.status(204).end();
  }
  if(req.method!=='POST')return res.status(405).end();
  const cfg=settings(process.env,{requireServer:false}),token=req.headers.authorization?.match(/^Bearer ([-.\w]+)$/)?.[1];
  if(!cfg)return res.status(503).end();
  try{
    if(!await identify(cfg,token))return res.status(401).end();
    res.setHeader('Set-Cookie',cookieName+'='+token+'; Path=/; Secure; HttpOnly; SameSite=Strict; Max-Age=3600');
    return res.status(204).end();
  }catch{return res.status(503).end();}
}
