import {cookieName,identify,settings,siteAllowed} from './credits.mjs';
import {beforeWebSession} from './web-session.mjs';

const PRIVATE='【本人查询】';
const ZONE='Asia/Shanghai';
const TRIP_ASK='你想查哪一天的旅行行程？可以说「明天」或「12月20日」。';
const LOGIN='请先登录潼Chat，再查询自己账号下的潼币或旅行行程。';
const FAIL='暂时查不到账号数据，请稍后再试。';
const THIRD=/(?:别人|他人|其他人|其他用户|别的账号|对方|他的|她的|@\w+)/u;
const MODIFY=/(?:修改|更改|改成|调整|添加|新增|新建|删除|取消|生成|规划|制作|转账|代扣|扣除|分享给|充值)/u;
const EXPLAIN=/(?:怎么(?:看|查|找|打开|获取|获得)|如何(?:查|看|获得|获取)|在哪里|在哪看|怎么用|功能介绍)/u;
const ASK=/(?:查|看|列|显示|告诉我|有什么|有哪些|多少|安排了什么|去哪|是什么)/u;
const WALLET=/(?:潼币|站内余额|钱包)/u;
const LEDGER=/(?:流水|明细|记录|账单|交易|入账|支出|收入|扣了|花了)/u;
const TRIP=/(?:旅行|行程|去哪|出游)/u;
const MUTIPLE=/(?:这[几两三四五六七]天|[一二两三四五六七八九十\d]+天内|一周|这周|本周|上周|下周|前两天|近期|最近|整个月|这个月|本月|上月|到哪天|(?:到|至).{0,7}\d{1,2}[月日号])/u;
const DAY=86400000;

function dayAt(timestamp){
 const p=new Intl.DateTimeFormat('en-CA',{timeZone:ZONE,year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(timestamp);
 const field=k=>p.find(x=>x.type===k).value;
 return field('year')+'-'+field('month')+'-'+field('day');
}
function iso(y,m,d){
 if(y<1900||y>2200||m<1||m>12||d<1||d>31)return null;
 const out=new Date(Date.UTC(y,m-1,d)).toISOString().slice(0,10);
 return Number(out.slice(5,7))===m&&Number(out.slice(8))===d?out:null;
}
const validDay=s=>typeof s==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(s)&&iso(+s.slice(0,4),+s.slice(5,7),+s.slice(8))===s;
function dateChoice(q,stamp){
 const today=dayAt(stamp);
 const found=new Set();
 let invalid=false;
 for(const m of q.matchAll(/(?:(\d{4})[年./-])?(\d{1,2})月(\d{1,2})[日号]?|(?<!\d)(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)/gu)){
  const day=m[4]?iso(+m[4],+m[5],+m[6]):iso(+(m[1]||today.slice(0,4)),+m[2],+m[3]);
  if(day)found.add(day);else invalid=true;
 }
 const rel={大前天:-3,大后天:3,前天:-2,昨天:-1,昨日:-1,今天:0,今日:0,明天:1,明日:1,后天:2};
 for(const m of q.matchAll(/大前天|大后天|前天|昨天|昨日|今天|今日|明天|明日|后天/gu))
  found.add(new Date(Date.parse(today)+rel[m[0]]*DAY).toISOString().slice(0,10));
 return !invalid&&found.size===1?[...found][0]:null;
}
const quoted=/^(?:【引用消息】|引用（聊天原文）：)/u;
const actual=q=>quoted.test(q)?q.split('\n').at(-1).replace(/^回复：\s*/u,''):q;
export function redactPrivateHistory({question,history,page}){
 return {question:actual(question),page,history:history.filter(x=>!x.content.includes(PRIVATE))};
}
export function parseAccountQuery({question,history=[]},stamp=Date.now()){
 const q=actual(question);
 if(!q||EXPLAIN.test(q))return null;
 const day=dateChoice(q,stamp);
 const wallet=WALLET.test(q)||/^(?:帮我|请|给我|我想)?(?:查|看|列).{0,4}(?:我的)?(?:流水|账单)|^我(?:还有|还剩)多少(?:币|点数)/u.test(q);
 const ledger=LEDGER.test(q);
 const travel=TRIP.test(q)&&!/(?:潼币|流水|奖励|怎么|如何|费用|扣费|收费|计费|链接|分享码|邀请码|功能)/u.test(q);
 const follow=history.at(-1)?.role==='assistant'&&history.at(-1)?.content===TRIP_ASK&&
  /^(?:查|看|就|我要查|帮我查)?\s*(?:\d{1,4}|大?[前后]天|今[天日]|昨[天日]|明[天日])/u.test(q);
 const ledgerIntent=wallet&&(ledger||/余额|多少|剩/.test(q)||ASK.test(q)&&/我的|给我|帮我/.test(q));
 const tripIntent=(travel&&(day||ASK.test(q)||/我的|哪天|某[一]?天/.test(q)))||follow;
 if(!ledgerIntent&&!tripIntent)return null;
 if(THIRD.test(q))return {reply:'只能查询当前登录账号自己的潼币和「我的旅行」，不能按别人的账号查询。'};
 if(MODIFY.test(q))return null;
 if(ledgerIntent&&tripIntent)return {reply:'你想先查潼币流水，还是查某一天的旅行行程？'};
 if(ledgerIntent){
  if(ledger&&!day&&MUTIPLE.test(q)&&!/^(?:(?:查|看|帮我查|给我看|查询)\s*)?(?:我(?:的)?)?\s*最近(?:几笔|的|\s|潼币)/u.test(q))
   return {reply:'流水可查最近记录，或按一天筛选。你想看哪一天？也可以说「查最近潼币流水」。'};
  return {kind:'wallet',ledger,day};
 }
 return day&&!MUTIPLE.test(q)?{kind:'trip',day}:{reply:TRIP_ASK};
}

const LABELS=Object.freeze({
 welcome:'注册赠送',welcome_gift:'注册赠送',admin_adjustment:'站长调整',staff_adjust:'站长调整',
 owner_set:'站长调整',owner_adjust:'站长调整',owner_adjustment:'站长调整',credit_transfer_out:'转给好友',credit_transfer_in:'好友转入',
 transfer_out:'转给好友',transfer_in:'好友转入',daily_checkin:'每日签到',daily_checkin_bonus:'连续签到奖励',
 checkin_daily:'每日签到',checkin_streak:'连续签到奖励',calendar_sync:'日历备忘云同步',calendar_cloud:'日历云备份',
 calendar_cloud_activation:'日历云备份开通',calendar_cloud_renewal:'日历云备份续费',
 referral_verified_visit:'分享访问奖励',referral_share_proof:'分享截图奖励',
 referral_registration_inviter:'邀请奖励',referral_registration_new:'受邀奖励',travel_share_save:'好友保存分享行程',
 cloud_asr:'云端语音识别',cloud_translation:'云端翻译',refund:'用量退回',pdf_word:'PDF 转 Word',travel_generation:'一键生成行程',travel_generate:'AI 生成行程',subtitle_audio:'字幕转写',
 subtitle_asr:'字幕转写',subtitle_translate:'字幕翻译',meeting_asr:'会议转写',meeting_summary:'会议纪要'
});
function amount(quanta,cents,positive=false){
 let q;
 if(typeof quanta==='string'&&/^-?\d{1,25}$/.test(quanta))q=BigInt(quanta);
 else if(Number.isSafeInteger(cents))q=BigInt(cents)*360000000000n;
 else throw Error('bad amount');
 const abs=q<0n?-q:q;
 const units=(abs+(positive?3599999999n:0n))/3600000000n;
 const fraction=(units%10000n).toString().padStart(4,'0').replace(/0+$/u,'');
 return (q<0n?'-':q>0n&&positive?'+':'')+(units/10000n).toLocaleString('zh-CN')+(fraction?'.'+fraction:'');
}
const label=k=>Object.hasOwn(LABELS,k)?LABELS[k]:'潼币变动';
const safeText=(s,n)=>typeof s==='string'?Array.from(s.replace(/[\p{Cc}\p{Cf}<>]/gu,' ').replace(/https?:\/\/\S+/giu,'').replaceAll(PRIVATE,'').replace(/\s+/gu,' ').trim()).slice(0,n).join(''):'';
const clock=t=>new Intl.DateTimeFormat('zh-CN',{timeZone:ZONE,hour:'2-digit',minute:'2-digit',hourCycle:'h23'}).format(t);
const titled=(title,lines)=>[PRIVATE+title,...lines].join('\n');

async function walletReply(rpc,intent){
 const w=await rpc('bowen_account',{});
 if(w===null||w?.status==='login')return LOGIN;
 const balance='余额：'+amount(w.balance_quanta,w.balance_cents)+' 潼币。';
 if(!intent.ledger)return titled('潼币余额',[balance]);
 const wallet=Array.isArray(w.wallet_history)?w.wallet_history:w.history;
 if(!Array.isArray(wallet))throw Error('missing ledger');
 const entries=wallet.map(x=>{
  const stamp=Date.parse(x.created_at);
  if(!Number.isFinite(stamp))throw Error('bad time');
  return {day:dayAt(stamp),stamp,line:label(x.kind)+' '+amount(x.delta_quanta,x.delta,true)+' 潼币'};
 }).sort((a,b)=>b.stamp-a.stamp);
 const matches=entries.filter(x=>!intent.day||x.day===intent.day);
 const rows=matches.slice(0,6).map(x=>(intent.day?'':x.day+' ')+clock(x.stamp)+' '+x.line);
 if(!rows.length)rows.push('最近的流水里'+(intent.day?'没有这一天的记录。':'没有记录。'));
 if(matches.length>6)rows.push('只列前 6 笔；其余最近记录可在钱包查看。');
 if(intent.day&&wallet.length>=25&&entries.at(-1)?.day>=intent.day)rows.push('只查最近 25 笔，可能未覆盖这一天的全部流水。');
 return titled(intent.day?intent.day+' 潼币流水（北京时间）':'最近潼币流水（北京时间）',[balance,...rows]);
}
const uuid=/^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i;
async function tripReply(rpc,{day}){
 const list=await rpc('bowen_travel_op',{op:'list',p:{}});
 if(list?.status==='login')return LOGIN;
 if(list?.status!=='ok'||!Array.isArray(list.items))throw Error('bad trip list');
 const summaries=list.items.filter(t=>typeof t.id==='string'&&uuid.test(t.id)&&validDay(t.start)&&validDay(t.end)&&t.start<=day&&t.end>=day);
 const found=await Promise.all(summaries.slice(0,8).map(x=>rpc('bowen_travel_op',{op:'get',p:{id:x.id}})));
 if(found.some(x=>x?.status==='login'))return LOGIN;
 const rows=[],empty=[];
 for(let i=0;i<found.length;i++){
  const trip=found[i];
  if(['missing','denied'].includes(trip?.status))continue;
  if(trip?.status!=='ok'||trip.id!==summaries[i].id||!Array.isArray(trip.events))throw Error('bad trip detail');
  const name=safeText(trip.title,24)||'未命名行程';
  const events=trip.events.filter(e=>e?.day===day&&typeof e.at==='string'&&/^([01]\d|2[0-3]):[0-5]\d(?::[0-5]\d)?$/.test(e.at));
  if(!events.length)empty.push(name);
  for(const e of events)rows.push({at:e.at.slice(0,5),name,place:safeText(e.place,35),note:safeText(e.note,28)});
 }
 rows.sort((a,b)=>a.at.localeCompare(b.at)||a.name.localeCompare(b.name,'zh-CN'));
 const lines=rows.slice(0,6).map(r=>r.at+' '+(r.place||'未填写地点')+' · '+r.name+(r.note?'（'+r.note+'）':''));
 if(!lines.length)lines.push(empty.length?'「'+empty.slice(0,3).join('」「')+'」涵盖这一天，但没有已保存的安排。':'在「我的旅行」里没找到这一天的安排。');
 if(rows.length>6||summaries.length>8||list.items.length>=150)lines.push('这里仅显示部分结果，完整安排请到「我的旅行」查看。');
 return titled(day+' 旅行行程',lines);
}
export async function replyAccountQuery(req,res,data,{env,net,now=Date.now}){
 const intent=parseAccountQuery(data,now());
 if(!intent)return null;
 if(intent.reply)return intent.reply;
 if(!siteAllowed(req,env))return LOGIN;
 res.setHeader('Cache-Control','private, no-store');
 res.setHeader('Vary','Origin, Cookie');
 try{
  const cfg=settings(env,{requireServer:false});
  if(!cfg)return FAIL;
  const refresh=beforeWebSession({req,res,cfg:()=>settings(env),net});
  const token=refresh?await refresh:(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  if(!await identify(cfg,token,net))return LOGIN;
  const rpc=async(name,body)=>{
   const r=await net(cfg.host+'/rest/v1/rpc/'+name,{method:'POST',headers:{apikey:cfg.publicKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:JSON.stringify(body),redirect:'error',cache:'no-store',signal:AbortSignal.timeout(4200)});
   if([401,403].includes(r.status))return {status:'login'};
   if(!r.ok)throw Error('query unavailable');
   return r.json();
  };
  return intent.kind==='wallet'?await walletReply(rpc,intent):await tripReply(rpc,intent);
 }catch{return FAIL;}
}
