import {identify} from './credits.mjs';

const prefix=/^提醒(?:我)?(?:[：:\s]+|(?=今天|明天|后天|[0-9]))/u;
export function calendarChatFallback(text){
  if(typeof text!=='string')return null;
  if(/^(?:\[引用：|【引用消息】|引用（聊天原文）：)/u.test(text))
    text=text.split('\n').at(-1).replace(/^回复：/u,'');
  if(!prefix.test(text.trim()))return null;
  return '请下载或更新到最新版潼Chat客户端并登录，再发送「提醒：明天 9 点交接」。网页版只能看已上传的云端备忘，不会代写。';
}

const browserHeaders=['sec-fetch-site','sec-fetch-mode','sec-fetch-dest','sec-fetch-user'];
export function calendarMayWrite(headers={}){
  // Browser requests remain read-only, independent of User-Agent and cookies.
  if(browserHeaders.some(key=>headers[key]!==undefined))return false;
  const windowsUA=typeof headers['user-agent']==='string'&&/^TongChat-Windows\/[0-9]+\.[0-9]+\.[0-9]+$/.test(headers['user-agent']);
  const marker=headers['x-bowen-calendar-client'];
  if(marker!==undefined&&!(marker==='windows'&&windowsUA))return false;
  // Windows native HTTP has historically received the renewable web cookie set.
  // Accept that session only for the native protocol; a verified login remains required.
  if(/(^|;\s*)__Host-bowen-web(?:-generation)?=/.test(headers.cookie||''))return windowsUA;
  return true;
}

export async function calendarDB(cfg,actor,args,net){
  if(!cfg?.serviceKey)throw Error('calendar disabled');
  const rpc=['sync_pull','sync_push'].includes(args.op)?'bowen_calendar_auto':'bowen_calendar_cloud';
  const r=await net(cfg.host+'/rest/v1/rpc/'+rpc,{
    method:'POST',headers:{apikey:cfg.serviceKey,
      ...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{}),
      'Content-Type':'application/json'},
    body:JSON.stringify({p_actor:actor,...args}),
    cache:'no-store',redirect:'error',signal:AbortSignal.timeout(7500)
  });
  if(!r.ok)throw Error('calendar unavailable');
  return r.json();
}
export async function calendarRpc(req,res,cfg,session,args,net){
  try{
    const actor=await identify(cfg,session,net);
    if(!actor)return res.status(401).json({status:'login',error:'登录已过期，请重新登录潼Chat。'});
    const result=await calendarDB(cfg,actor,args,net);
    return res.status(200).json(result);
  }catch{return res.status(503).json({status:'service_unavailable',error:'暂时无法确认云备份操作，请先刷新状态。本机记录不受影响。'});}
}

