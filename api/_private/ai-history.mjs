import {cookieName,settings,siteAllowed} from './credits.mjs';

const peers=new Set(['help','avatar']);
const id=v=>typeof v==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v);
const date=v=>typeof v==='string'&&v.length<=40&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(v)&&Number.isFinite(Date.parse(v));
const plain=(v,max)=>typeof v==='string'&&v.trim()&&!v.includes('\u0000')&&Array.from(v.trim()).length<=max;
const canonical=m=>{
 if(!m||!id(m.id)||typeof m.body!=='string'||typeof m.mine!=='boolean'||!date(m.created_at))throw Error('Invalid chat row');
 const {id:mid,body,mine,created_at,reply_to_id,reply_preview,edited_at,recalled_at}=m;
 const row={id:mid,body,mine,created_at};
 if(reply_to_id!=null&&id(reply_to_id)){row.reply_to_id=reply_to_id;row.reply_preview=typeof reply_preview==='string'?reply_preview.slice(0,240):null;}
 if(date(edited_at))row.edited_at=edited_at;
 if(date(recalled_at)){row.recalled_at=recalled_at;row.body='消息已撤回';delete row.reply_to_id;delete row.reply_preview;}
 return row;
};
const allowedFields=['peer','id','body','mine','reply_to_id'];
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
   if(!b||typeof b!=='object'||Array.isArray(b)||!peers.has(b.peer)||q.peer!==undefined&&q.peer!==b.peer)
    return invalid();
   if(b.action==='edit'||b.action==='recall'){
    if(!id(b.message_id)||!Object.keys(b).every(k=>['action','peer','message_id','body'].includes(k)))return invalid();
    op=b.action;
    p={peer:b.peer,message_id:b.message_id};
    if(op==='edit'){
     if(!plain(b.body,12000)||b.body.trim().startsWith('[['))return invalid();
     p.body=b.body.trim();
    }
   }else{
    if(!Object.keys(b).every(k=>allowedFields.includes(k))||!id(b.id)||typeof b.mine!=='boolean'||!plain(b.body,12000))return invalid();
    p={peer:b.peer,id:b.id,body:b.body.trim(),mine:b.mine};
    if(b.reply_to_id!=null){
     if(!b.mine||!id(b.reply_to_id)||b.reply_to_id===b.id)return invalid();
     p.reply_to_id=b.reply_to_id;
    }
    op='append';
   }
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
   const r=await net(cfg.host+'/rest/v1/rpc/bowen_ai_message_actions',{
    method:'POST',headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify({op,p}),cache:'no-store',signal:AbortSignal.timeout(8000)
   });
   if(r.status===401||r.status===403)return signIn();
   if(!r.ok)return notReady();
   const d=await r.json();
   if(d?.status==='login')return signIn();
   if(d?.status==='invalid')return invalid();
   if(d?.status==='missing')return fail(404,'找不到这条消息。');
   if(d?.status==='denied')return fail(403,'不能修改或撤回这条消息。');
   if(d?.status!=='ok')return notReady();
   if(op==='append'){
    if(!id(d.id)||!date(d.created_at))return notReady();
    return res.status(200).json({id:d.id,created_at:d.created_at,...(d.message?{message:canonical(d.message)}:{})});
   }
   if(op==='edit'||op==='recall'){
    if(!id(d.id)||!d.message)return notReady();
    return res.status(200).json({status:'ok',id:d.id,message:canonical(d.message)});
   }
   if(!Array.isArray(d.messages))return notReady();
   return res.status(200).json({messages:d.messages.slice(0,30).map(canonical),has_more:d.has_more===true,
      ...(Array.isArray(d.changes)?{changes:d.changes.slice(0,60).map(canonical)}:{})});
  }catch{return notReady();}
 };
}
export default createAiHistory();

