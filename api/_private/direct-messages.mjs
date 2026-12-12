import {cookieName,settings,siteAllowed} from './credits.mjs';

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
const handle=v=>typeof v==='string'&&/^@?[a-z0-9_]{3,32}$/i.test(v);
const actions=new Set(['request','friend_open','accept','decline','read','block','unblock','send','presence','edit','recall']);
const thread=({id,username,nickname,status,direction,updated_at,unread,can_send,blocked_by_me,online})=>({id,username,nickname,status,direction,updated_at,unread,can_send,blocked_by_me,online:online===true});

export function createDirectMessages({env=process.env,net=fetch}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const out=(status,data)=>res.status(status).json(data);
  const fail=(status,error)=>out(status,{error});
  const signIn=()=>fail(401,'登录后才能使用私信。');
  let op,p={};
  if(req.method==='GET'){
   const q=req.query||{},before=q.before,prior=q.prior;
   if((before===undefined)!==(prior===undefined)||before!==undefined&&(!date(before)||!id(prior)))
    return fail(400,'私信列表位置不正确。');
   if(before!==undefined){p.before=before;p.prior=prior;}
   if(q.thread!==undefined){
    if(!id(q.thread)||q.summary!==undefined)return fail(400,'私信会话不正确。');
    op='thread';p.id=q.thread;
   }else if(q.summary!==undefined){
    if(q.summary!=='1'||before!==undefined)return fail(400,'私信请求不正确。');
    op='summary';
   }else op='list';
  }else if(req.method==='POST'){
   if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host
    ||!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return fail(403,'请从个人中心操作。');
   if(Number(req.headers['content-length'])>16000)return fail(413,'私信内容过长。');
   let b;
   try{b=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return fail(400,'私信请求不正确。');}
   if(!b||!actions.has(b.action))return fail(400,'私信请求不正确。');
   op=b.action;
   if(op==='request'||op==='friend_open'){
    if(!handle(b.handle))return fail(400,'请填正确的账号 ID。');
    p.handle=b.handle;
   }else if(op!=='presence'){
    if(!id(b.id))return fail(400,'私信会话不正确。');
    p.id=b.id;
    if(op==='send'){
     if(!id(b.message)||typeof b.body!=='string')return fail(400,'私信请求不正确。');
     const body=b.body.trim();if(!body||Array.from(body).length>1000||body.includes('\u0000'))return fail(400,'私信需填写 1–1000 字的文字。');
     p.message=b.message;p.body=body;
     if(b.reply_to_id!=null){
      if(!id(b.reply_to_id)||b.reply_to_id===b.message)return fail(400,'引用消息不正确。');
      p.reply_to_id=b.reply_to_id;
     }
    }else if(op==='edit'||op==='recall'){
     if(!id(b.message_id))return fail(400,'消息位置不正确。');
     p.message_id=b.message_id;
     if(op==='edit'){
      if(!plain(b.body,1000)||b.body.trim().startsWith('[['))return fail(400,'只能修改为 1–1000 字的文字。');
      p.body=b.body.trim();
     }
    }else if(op==='read'&&b.message!==undefined&&b.message!==null){
     if(!id(b.message))return fail(400,'私信位置不正确。');
     p.message=b.message;
    }
   }
  }else{
   res.setHeader('Allow','GET, POST');
   return fail(405,'不支持该请求方式。');
  }
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim())
   .find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!token||token.length>3800||!/^[-.\w]+$/.test(token))return signIn();
  const config=settings(env,{requireServer:false});
  if(!config)return fail(503,'私信暂时无法连接。');
  try{
   const isPresence=op==='presence';
   const revised=['send','thread','edit','recall'].includes(op);
   const r=await net(config.host+'/rest/v1/rpc/'+(isPresence?'bowen_direct_message_presence':revised?'bowen_direct_message_actions':'bowen_direct_message_op'),{
    method:'POST',headers:{apikey:config.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify(isPresence?{}:{op,p}),cache:'no-store',signal:AbortSignal.timeout(8000)
   });
   if(r.status===401||r.status===403)return signIn();
   if(!r.ok)throw Error();
   const data=await r.json();
   if(data?.status==='login')return signIn();
   if(data?.status==='denied')return fail(403,'现在不能进行这项私信操作。');
   if(data?.status==='missing')return fail(404,'找不到这条私信或会话。');
   if(data?.status==='limited')return fail(429,op==='request'?'今天的私信申请次数已用完。':'发送太快了，请稍后再试。');
   if(data?.status==='invalid')return fail(400,'私信请求不正确。');
   if(data?.status!=='ok')throw Error();
   if(isPresence)return out(200,{status:'ok'});
   if(op==='summary'||op==='list'){
    if(!Number.isSafeInteger(data.unread)||data.unread<0)throw Error();
    if(op==='summary')return out(200,{unread:data.unread});
    if(!Array.isArray(data.items))throw Error();
    return out(200,{unread:data.unread,items:data.items.slice(0,20).map(thread),has_more:data.has_more===true});
   }
   if(op==='thread'){
    if(!data.thread||!Array.isArray(data.messages))throw Error();
    return out(200,{thread:thread(data.thread),messages:data.messages.slice(0,30).map(canonical),
      ...(Array.isArray(data.changes)?{changes:data.changes.slice(0,60).map(canonical)}:{}),has_more:data.has_more===true});
   }
   if(!id(data.id))throw Error();
   return out(200,{status:'ok',id:data.id,...(data.message&&revised?{message:canonical(data.message)}:{})});
  }catch{return fail(503,'私信暂时无法连接，请稍后重试。');}
 };
}
export default createDirectMessages();

