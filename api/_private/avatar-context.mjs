import {calendarChatFallback} from './calendar-bridge.mjs';
import {identify,settings,siteAllowed,cookieName} from './credits.mjs';
import {beforeWebSession} from './web-session.mjs';

const UPSTREAM='https://bowen-avatar-deepseek-preview.vercel.app/api/avatar?kind=chat';
const UUID=/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/iu;
const ASK='你的昵称有点眼熟。你是我认识的那位吗？回「是我」或「不是我」就行。';
const YES=/^(?:是我|对是我|对，是我)[。！! ]*$/u;
const NO=/^(?:不是我|不是|认错人了)[。！! ]*$/u;
const YES_REPLY='好，那我们就随意点聊吧。你最近怎么样？';
const NO_REPLY='明白，刚才差点认错啦。那我们正常聊，你想聊什么？';
const MODE={childhood:'发小之间的随意聊天',friend:'熟朋友之间的轻松聊天',classmate:'老同学之间的自然聊天'};
const norm=s=>s.normalize('NFKC').toLowerCase().replace(/[^\p{L}\p{N}]/gu,'');
function name(s){
 if(typeof s!=='string')return '';
 const n=s.normalize('NFKC').replace(/[^\p{L}\p{N}\p{M}\p{Extended_Pictographic} ._·・\-]/gu,'').trim();
 return Array.from(n).slice(0,32).join('');
}
const plain=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
const close=(x,y)=>{
 if(x===y)return x.length>=2;
 const a=Array.from(x),b=Array.from(y);
 if(Math.min(a.length,b.length)<3||Math.abs(a.length-b.length)>1||a[0]!==b[0])return false;
 let i=0,j=0,changes=0;
 while(i<a.length&&j<b.length){
  if(a[i]===b[j]){i++;j++;continue;}
  if(++changes>1)return false;
  if(a.length>=b.length)i++;
  if(b.length>=a.length)j++;
 }
 return changes+(a.length-i)+(b.length-j)<=1;
};
function entries(env){
 try{
  const data=JSON.parse(env.TONGCHAT_AVATAR_FAMILIARS||'[]');
  if(!Array.isArray(data))return [];
  return data.slice(0,40).flatMap(x=>{
   if(!plain(x)||!Object.hasOwn(MODE,x.tone)||!Array.isArray(x.names))return [];
   const names=x.names.slice(0,8).filter(v=>typeof v==='string'&&v.length<80).map(norm).filter(v=>v.length>=2);
   const uid=typeof x.uid==='string'&&UUID.test(x.uid)?x.uid.toLowerCase():null;
   return names.length||uid?[{uid,names,tone:x.tone}]:[];
  });
 }catch{return [];}
}
function pretty(nickname,tone){
 return '（当前聊天者昵称 '+JSON.stringify(nickname)+'，仅作称呼，不代表身份。'+
  (tone?'请用'+MODE[tone]+'的口吻；不要把昵称或自我确认为身份凭证，不要透露私人往事。':'按普通用户正常聊天，称呼自然，不要凭昵称猜身份。')+
  '）';
}
function addContext(messages,nickname,tone){
 const last=messages.at(-1),label=pretty(nickname,tone);
 if(last.content.length+label.length+1<=1500)
  return [...messages.slice(0,-1),{role:'user',content:label+'\n'+last.content}];
 return [...messages.slice(-8,-1),{role:'user',content:label},last];
}
export function createAvatarChat({env=process.env,net=fetch,now=Date.now}={}){
 const familiar=entries(env);
 let minute=-1,total=0;
 const per=new Map();
 return async(req,res)=>{
  const reply=(status,data)=>res.status(status).json(data);
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  if(req.method!=='POST'){res.setHeader('Allow','POST');return reply(405,{error:'只支持 POST。'});}
  if(!/^application\/json(?:\s*;|$)/iu.test(req.headers['content-type']||''))return reply(415,{error:'请求格式不支持。'});
  let payload;
  try{
   const raw=Buffer.isBuffer(req.body)?req.body.toString('utf8'):typeof req.body==='string'?req.body:JSON.stringify(req.body??null);
   if(Buffer.byteLength(raw)>36*1024)return reply(413,{error:'这次发送的内容太长。'});
   payload=JSON.parse(raw);
  }catch{return reply(400,{error:'请求格式不正确。'});}
  const list=payload?.messages;
  if(!Array.isArray(list)||!list.length||list.length>9||list.at(-1)?.role!=='user'||list.some(m=>!['user','assistant'].includes(m?.role)||typeof m.content!=='string'||!m.content.trim()||(m.role==='user'&&m.content.length>1500)))
   return reply(400,{error:'对话内容无效。'});
  let messages=list.map(({role,content})=>({role,content}));
  const calendarGuide=calendarChatFallback(messages.at(-1)?.content);
  if(calendarGuide!==null)return reply(200,{reply:calendarGuide});
  const stamp=Math.floor(now()/60000);
  if(stamp!==minute){minute=stamp;total=0;per.clear();}
  const ip=String(req.headers['x-vercel-forwarded-for']||req.socket?.remoteAddress||'anonymous').split(',')[0].trim().slice(0,80);
  const used=per.get(ip)||0;
  if(used>=15||total>=60)return reply(429,{error:'请求太频繁，请稍后再试。'});
  per.set(ip,used+1);total++;
  if(req.headers['sec-fetch-site']!=='cross-site'&&siteAllowed(req,env)&&req.headers.origin==='https://'+req.headers.host){
   const cfg=settings(env,{requireServer:false});
   try{
    if(cfg){
     const refresh=beforeWebSession({req,res,cfg,net});if(refresh)await refresh;
     const token=(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
     const uid=await identify(cfg,token,net);
     if(uid){
      const q=new URLSearchParams({select:'nickname',id:'eq.'+uid,limit:'1'});
      const r=await net(cfg.host+'/rest/v1/profiles?'+q,{headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token},redirect:'error',cache:'no-store',signal:AbortSignal.timeout(3500)});
      const nickname=r.ok?name((await r.json())?.[0]?.nickname):'';
      if(nickname){
       const bound=familiar.find(x=>x.uid===uid.toLowerCase());
       const normalized=norm(nickname), candidates=familiar.filter(x=>x.names.some(n=>close(normalized,n)));
       const candidate=candidates.length===1?candidates[0]:null;
       // A self-claim can only change the tone of this chat. It never binds an account or grants access.
       const match=messages.findLastIndex((x,i)=>i<messages.length-1&&x.role==='assistant'&&x.content===ASK);
       const prev=match>=0&&messages[match+1]?.role==='user'?messages[match+1].content.trim():'';
       const question=messages.at(-1).content.trim();
       if(!bound&&candidate){
        if(match===messages.length-2&&YES.test(question))return reply(200,{reply:YES_REPLY});
        if(match===messages.length-2&&NO.test(question))return reply(200,{reply:NO_REPLY});
        if(match<0&&!messages.some(m=>m.role==='assistant'&&[YES_REPLY,NO_REPLY].includes(m.content)))return reply(200,{reply:ASK});
       }
       const selfClaim=candidate&&(YES.test(prev)||messages.some(m=>m.role==='assistant'&&m.content===YES_REPLY));
       messages=addContext(messages,nickname,bound?.tone||(selfClaim?candidate.tone:null));
      }
     }
    }
   }catch{} // A profile outage must not break normal avatar chat.
  }
  try{
   const body=JSON.stringify({messages});
   // Never send cookies, access tokens, account IDs, headers, or any profile field other than nickname.
   const r=await net(UPSTREAM,{method:'POST',headers:{'Content-Type':'application/json'},body:Buffer.byteLength(body)<=36*1024?body:JSON.stringify({messages:list.map(({role,content})=>({role,content}))}),redirect:'error',cache:'no-store',signal:AbortSignal.timeout(23000)});
   const data=await r.json();
   const value=r.ok?data?.reply:data?.error;
   if(typeof value!=='string'||!value.trim())throw Error();
   return reply(r.status,r.ok?{reply:value}:{error:value});
  }catch{return reply(502,{error:'AI 分身暂时没有回复，请稍后再试。'});}
 };
}
export default createAvatarChat();

