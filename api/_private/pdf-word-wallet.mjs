import {identify,settings} from './credits.mjs';

const shapes=['job','pages','many_images','structured','expected_cents'];
const v4=/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const integer=(x,a,b)=>Number.isInteger(x)&&x>=a&&x<=b;
export async function pdfWordWallet({action,args,session,res,env,net}){
  const cfg=settings(env);
  if(env.BOWEN_PDF_WORD_RELEASE!=='1'||!cfg)
    return res.status(200).json({status:'disabled'});
  if(action==='pdf_word_status')return res.status(200).json({status:'ready'});
  const isWeb=action==='pdf_word_web_charge';
  const a=args;
  if(!a||Object.keys(a).length!==shapes.length+Number(isWeb)||!shapes.every(k=>Object.hasOwn(a,k))
    ||typeof a.job!=='string'||!v4.test(a.job)||!integer(a.pages,1,100)
    ||typeof a.many_images!=='boolean'||typeof a.structured!=='boolean'
    ||!integer(a.expected_cents,20,240)||a.expected_cents%20)
    return res.status(400).json({status:'invalid'});
  const actor=await identify(cfg,session,net);
  if(!actor)return res.status(401).json({status:'login'});
  if(isWeb&&a.actor!==actor)return res.status(409).json({status:'account_changed'});
  if(action==='pdf_word_quote')return res.status(200).json({status:'quoted',actor,cost_cents:20*(Math.ceil(a.pages/10)+Number(a.structured)+Number(a.many_images))});
  const r=await net(cfg.host+'/rest/v1/rpc/bowen_pdf_word_charge',{method:'POST',headers:{
    apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),
    'Content-Type':'application/json'
  },body:JSON.stringify({p_user:actor,p_request:a.job,p_pages:a.pages,p_many_images:a.many_images,
    p_structured:a.structured,p_expected:a.expected_cents}),cache:'no-store',redirect:'error',
    signal:AbortSignal.timeout(6500)});
  if(!r.ok)return res.status(503).json({status:'unknown'});
  const b=await r.json();
  if(b?.status==='paid'&&b.cost_cents===a.expected_cents)
    return res.status(200).json({status:'paid',cost_cents:b.cost_cents,replayed:b.replayed===true});
  if(b?.status==='quote_changed'&&integer(b.cost_cents,20,240)&&b.cost_cents%20===0)
    return res.status(200).json({status:'quote_changed',cost_cents:b.cost_cents});
  if(['insufficient','conflict','invalid'].includes(b?.status))return res.status(200).json({status:b.status});
  return res.status(503).json({status:'unknown'});
}
