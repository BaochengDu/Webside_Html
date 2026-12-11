import {createHmac, randomUUID, timingSafeEqual} from 'node:crypto';
import {cookieName, identify, settings, siteAllowed} from './credits.mjs';
import {beforeWebSession} from './web-session.mjs';

const ASK='请用一条消息描述你要投诉的问题，包括发生了什么、希望怎么处理。不要发送密码、验证码或私人资料。';
const PREFIX='投诉草稿（未提交）';
const FOOT='回复「确认提交」即可提交；改内容请发「修改投诉：新内容」，不提交可回复「取消投诉」。';
const CONFIRM=/^确认提交(?:投诉)?[。！! ]*$/u;
const CANCEL=/^取消(?:投诉|提交)[。！! ]*$/u;
const EDIT=/^修改投诉\s*[：:]\s*/u;
const STATUS=/^(?:查询|查看)投诉(?:进度)?(?:\s*[：:]?\s*([a-f0-9-]{36}))?[。 ]*$/iu;
const START=/^(?:(?:我(?:想|要|想要)|请(?:帮我)?|帮我|我要向你|可以帮我|我要找你|我想找你|发起|提交|我要发起|我想提交|如何|怎么|能不能|可以)?\s*投诉)(?:[。！？!? ]*$|[：:，,\s]+([\s\S]+)$|一下[：:，,\s]*([\s\S]*))$/u;
const UUID=/^[\da-f]{8}-[\da-f]{4}-[\da-f]{4}-[\da-f]{4}-[\da-f]{12}$/iu;
const TITLES={new:'待处理',in_review:'处理中',resolved:'已解决',closed:'已关闭'};
const DURATION=20*60*1000;
const limit=(s,n)=>s.slice(0,n).replace(/[\uD800-\uDBFF]$/u,'');
const oneLine=x=>x.replace(/[\s\u0000-\u001f\u007f]+/gu,' ').trim();
const hash=(key,...fields)=>createHmac('sha256',key).update(JSON.stringify(['tongchat-complaint-v1',...fields])).digest('base64url').slice(0,24);
function readDraft(input,account,key,now,hasSecret){
  const lines=(input||'').split('\n');
  if(lines.length!==5||lines[0]!==PREFIX||!lines[1].startsWith('标题：')||!lines[2].startsWith('内容：')||lines[4]!==FOOT)return null;
  const [,id,until,tag]=lines[3].match(/^确认码：([a-f0-9-]{36})\.([a-z0-9]{6,12})\.([\w-]{24})$/u)||[];
  if(!UUID.test(id||''))return null;
  const expiry=parseInt(until,36),subject=lines[1].slice(3),body=lines[2].slice(3);
  if(!subject||subject.length>40||!body||body.length>160||hasSecret(subject)||hasSecret(body)||!Number.isFinite(expiry)||expiry>now+DURATION||expiry<now)return null;
  const expected=hash(key,account,id,until,subject,body);
  return timingSafeEqual(Buffer.from(tag),Buffer.from(expected))?{id,subject,body}:null;
}
function draftText(summary,uid,key,now){
  const id=randomUUID(),until=(now+DURATION).toString(36),{subject,body}=summary;
  return [PREFIX,'标题：'+subject,'内容：'+body,'确认码：'+id+'.'+until+'.'+hash(key,uid,id,until,subject,body),FOOT].join('\n');
}

export function isComplaintTurn({question,history}){
  const last=history.at(-1);
  return (last?.role==='assistant'&&last.content===ASK)||START.test(question)||CONFIRM.test(question)||CANCEL.test(question)||EDIT.test(question)||STATUS.test(question);
}

export function routeComplaints({env,net,now,hasSecret,summarize}){
  return async function complaint(req,res,{question,history}){
    const last=history.at(-1);
    const previous=last?.role==='assistant'?last.content:null;
    const start=question.match(START);
    const confirm=CONFIRM.test(question),cancel=CANCEL.test(question),status=question.match(STATUS);
    const edit=EDIT.test(question),collecting=previous===ASK;
    if(!(start||confirm||cancel||status||edit||collecting))return null;
    if(cancel&&(collecting||previous?.startsWith(PREFIX)))return '已取消这份草稿，没有新建投诉。';
    if(cancel)return '当前没有正在编辑的投诉草稿。';
    const config=settings(env);
    if(!config||!siteAllowed(req,env))return '投诉功能暂不可用，你仍可以从账户中心的「意见反馈」提交。';
    const key=config.serviceKey;
    try {
      const refresh=beforeWebSession({req,res,cfg:config,net});
      const cookie=(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
      const token=refresh?await refresh:cookie;
      const uid=await identify(config,token,net);
      if(!uid)return '请先登录潼Chat，再在 AI 客服里发「我要投诉」。未提交任何投诉。';
      const headers={apikey:config.publicKey,Authorization:'Bearer '+token};
      const url=config.host+'/rest/v1/feedback';
      const read=async id=>{
        const query=new URLSearchParams({select:'id,status',reporter_id:'eq.'+uid,category:'eq.complaint',order:'created_at.desc,id.desc',limit:'1'});
        if(id)query.set('id','eq.'+id);
        const r=await net(url+'?'+query,{headers,redirect:'error',cache:'no-store',signal:AbortSignal.timeout(4500)});
        if(!r.ok)throw Error();
        const rows=await r.json();
        return Array.isArray(rows)&&UUID.test(rows[0]?.id||'')&&Object.hasOwn(TITLES,rows[0]?.status)?rows[0]:null;
      };
      if(status){
        // Status never returns a raw ticket body or account details. Replies remain in My Feedback.
        if(status[1]&&!UUID.test(status[1]))return '工单号格式不正确。也可以发「查询投诉」查看最近一单。';
        const item=await read(status[1]);
        if(!item)return '没有找到你账号下的这条投诉。';
        return '工单号：'+item.id+'。当前状态：'+TITLES[item.status]+'。处理说明可在「我的反馈」查看。';
      }
      const stamp=now();
      const prior=readDraft(previous,uid,key,stamp,hasSecret);
      if(confirm){
        if(!prior)return '没有找到有效的待确认草稿，或草稿已过期（20 分钟）。请发「我要投诉」重新整理。';
        // Only the server can supply an ID/reporter, to keep network retries idempotent.
        const reply=await net(url+'?on_conflict=id',{
          method:'POST',redirect:'error',cache:'no-store',signal:AbortSignal.timeout(5500),
          headers:{apikey:key,...(key.startsWith('eyJ')?{Authorization:'Bearer '+key}:{}),'Content-Type':'application/json',Prefer:'resolution=ignore-duplicates,return=minimal'},
          body:JSON.stringify({id:prior.id,reporter_id:uid,category:'complaint',subject:prior.subject,body:prior.body})
        });
        if(!reply.ok)throw Error();
        const item=await read(prior.id);
        if(!item)throw Error();
        return '投诉已提交。工单号：'+item.id+'。发「查询投诉」可查看进度，也可以到「我的反馈」查看。';
      }
      if(edit&&!prior)return '没有找到有效的投诉草稿。请发「我要投诉」重新开始。';
      const detail=oneLine(edit?question.replace(EDIT,''):start?start[1]||start[2]||'':question);
      if(detail.length<2)return ASK;
      const fallback={subject:'用户投诉',body:limit(detail.replace(/https?:\/\/[^\s]+/gu,'[链接略]').replace(/[<>]/gu,''),160).trim()};
      if(!fallback.body||hasSecret(fallback.body))return '请去掉私人资料或访问凭据，再描述要投诉的问题。';
      const value=await summarize(detail,edit?prior:null).catch(()=>null);
      const subject=typeof value?.subject==='string'?limit(oneLine(value.subject),40):'';
      const body=typeof value?.body==='string'?limit(oneLine(value.body),160):'';
      const prepared=subject&&body&&!hasSecret(subject)&&!hasSecret(body)&&!/[<>]/u.test(subject+body)
        ?{subject,body}:fallback;
      return draftText(prepared,uid,key,now());
    }catch{
      return confirm?'暂时无法确认是否提交成功。请先发「查询投诉」核对，避免重复提交。':'投诉服务暂时不可用。请稍后再试，或从账户中心的「意见反馈」提交。';
    }
  };
}
