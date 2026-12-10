import {cookieName,settings,siteAllowed} from './credits.mjs';

const peers=new Set(['help','avatar']);
const id=v=>typeof v==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v);
const date=v=>typeof v==='string'&&v.length<=40&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(v)&&Number.isFinite(Date.parse(v));
const allowedFields=['peer','id','body','mine'];
const allowedType=/^application\/json(?:\s*;|$)/i;

export function createAiHistory({env=process.env,net=fetch}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=(status,error)=>res.status(status).json({error});
  const invalid=()=>fail(400,'AI 聊天记录请求不正确。');
  const notReady=()=>fail(503,'暂时无法同步 AI 聊天记录。');
  const signIn=()=>fail(401,'登录后才能同步 AI 聊天记录。');
  const q=req.query||{};
  let p={},op;
  if(req.method==='GET'){
   if(!peers.has(q.peer)||(q.before===undefined)!==(q.prior===undefined))return invalid();
   if(q.before!==undefined&&(!date(q.before)||!id(q.prior)))return invalid();
   p={peer:q.peer};
   if(q.before!==undefined){p.before=q.before;p.prior=q.prior;}
   op='list';
  }else if(req.method==='POST'){
   if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!allowedType.test(req.headers['content-type']||''))
    return fail(403,'请从工具箱聊天页操作。');
   if(Number(req.headers['content-length'])>160000)return fail(413,'AI 聊天记录内容过长。');
   if(q.before!==undefined||q.prior!==undefined)return invalid();
   let b;
   try{b=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return invalid();}
   if(!b||typeof b!=='object'||Array.isArray(b)||Object.keys(b).length!==allowedFields.length||
     !Object.keys(b).every(k=>allowedFields.includes(k))||!peers.has(b.peer)||
     q.peer!==undefined&&q.peer!==b.peer||!id(b.id)||typeof b.mine!=='boolean'||typeof b.body!=='string')
    return invalid();
   const body=b.body.trim();
   if(!body||Array.from(body).length>12000||body.includes('\u0000'))return invalid();
   p={peer:b.peer,id:b.id,body,mine:b.mine};
   op='append';
  }else{
   res.setHeader('Allow','GET, POST');
   return fail(405,'不支持该请求方式。');
  }
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim())
   .find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return signIn();
  const cfg=settings(env,{requireServer:false});
  if(!cfg)return notReady();
  try{
   const r=await net(cfg.host+'/rest/v1/rpc/bowen_ai_history_op',{
    method:'POST',headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify({op,p}),cache:'no-store',signal:AbortSignal.timeout(8000)
   });
   if(r.status===401||r.status===403)return signIn();
   if(!r.ok)return notReady();
   const d=await r.json();
   if(d?.status==='login')return signIn();
   if(d?.status==='invalid')return invalid();
   if(d?.status!=='ok')return notReady();
   if(op==='append'){
    if(!id(d.id)||!date(d.created_at))return notReady();
    return res.status(200).json({id:d.id,created_at:d.created_at});
   }
   if(!Array.isArray(d.messages))return notReady();
   const messages=d.messages.slice(0,30).map(m=>{
    if(!id(m.id)||!date(m.created_at)||typeof m.body!=='string'||typeof m.mine!=='boolean')throw Error();
    return {id:m.id,body:m.body,mine:m.mine,created_at:m.created_at};
   });
   return res.status(200).json({messages,has_more:d.has_more===true});
  }catch{return notReady();}
 };
}
export default createAiHistory();
