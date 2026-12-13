import {cookieName,identify,settings,siteAllowed} from './credits.mjs';
import {beforeWebSession} from './web-session.mjs';
import {calendarDB} from './calendar-bridge.mjs';

export async function calendarSnooze(req,res,question,{env=process.env,net=fetch}={}){
  // Native reply-to wraps the quoted text above the user's actual reply.
  if(/^(?:【引用消息】|引用（聊天原文）：)/u.test(question))
    question=question.split('\n').at(-1).replace(/^回复：/u,'');
  if(!/^(?:请\s*)?不再提醒[。！!\s]*$/u.test(question))return null;
  const fail='暂时没有改动提醒设置，请稍后重试。';
  const login='请先登录潼Chat，再回复「不再提醒」。';
  if(!siteAllowed(req,env))return fail;
  const cfg=settings(env);
  if(!cfg)return fail;
  try{
    const refresh=beforeWebSession({req,res,cfg,net});
    const cookie=(req.headers.cookie||'').split(';').map(x=>x.trim())
      .find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
    const token=refresh?await refresh:cookie;
    if(typeof token!=='string'||token.length>3800||!/^[-.\w]+$/.test(token))return login;
    const actor=await identify(cfg,token,net);
    if(!actor)return login;
    const d=await calendarDB(cfg,actor,{op:'snooze_reminders',p:{}},net);
    if(d?.status==='login')return login;
    if(d?.status==='no_period')return '当前没有需要跳过的本期日历到期提醒。自动续费设置没有改动。';
    return d?.status==='ok'?'已跳过本期剩余到期提醒，下期恢复。自动续费设置没有改动。':fail;
  }catch{return fail;}
}
