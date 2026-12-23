import {createGamesHandler} from './_private/online-games.mjs';
import {handleReferral,referralAction,referralPublic,referralScreenshotBody,referralWireLimit} from './_private/referral-rewards.mjs';
import {randomUUID,randomBytes,createHash} from 'node:crypto';
import {travelGeneration} from './_private/travel-generation.mjs';
import {pdfWordWallet} from './_private/pdf-word-wallet.mjs';
import {calendarMayWrite,calendarRpc} from './_private/calendar-bridge.mjs';
import {normalizeTravelPhoto,travelPhotoSave,travelPhotoWireLimit} from './_private/travel-photo.mjs';
import {cookieName,identify,settings,siteAllowed} from './_private/credits.mjs';

import {acceptWebHandoff,beforeWebSession,clearWebSession,renewWebSession,refreshOK,clearWebMarkers} from './_private/web-session.mjs';

const tokenValid=s=>typeof s==='string'&&s.length>0&&s.length<=3800&&/^[-.\w]+$/.test(s);
const cookie=(token,age)=>cookieName+'='+token+'; Path=/; Secure; HttpOnly; SameSite=Strict; Max-Age='+age;
const plain=o=>o!==null&&typeof o==='object'&&!Array.isArray(o);
const uuid=/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const v4=/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const handle=/^[a-z0-9_]{3,32}$/;
const date=s=>typeof s==='string'&&s.length<=40&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(s)&&Number.isFinite(Date.parse(s));
const transferAction=a=>['credit_transfer','credit_transfer_status','credit_transfer_cards','credit_transfer_capabilities'].includes(a);
const keyset=(obj,expected)=>Object.keys(obj).length===expected.length&&expected.every(k=>Object.hasOwn(obj,k));
function positiveAmount(s){
  if(typeof s!=='string'||!/^(0|[1-9][0-9]{0,4})(\.[0-9]{1,2})?$/.test(s))return false;
  const [w,f='']=s.split('.');
  const value=BigInt(w)*100n+BigInt(f.padEnd(2,'0'));
  return value>=1n&&value<=1000000n;
}
const errors={
 invalid:[400,'invalid','请填写有效的好友账号及转账金额。'],
 self:[400,'self','不能给自己转潼币。'],
 login:[401,'login','请先登录。'],
 conflict:[409,'conflict','这个转账编号已用于另一笔操作。请先核对原转账。'],
 missing:[404,'missing','找不到这个会话。'],
 limited:[429,'limited','今天的转账尝试次数已用完，请稍后再试。'],
 disabled:[503,'disabled','好友转账暂未开放。']
};
const rejected={
 denied:'只能向互相关注且没有屏蔽关系的好友转潼币。',
 insufficient:'潼币余额不足。',
 capacity:'对方钱包暂时无法接收这笔潼币。'
};
const cents=x=>Number.isSafeInteger(x)&&x>=1&&x<=1000000;
function transferOutput(res,body,action){
  if(!plain(body)||typeof body.status!=='string')throw Error();
  const fail=Object.hasOwn(errors,body.status)&&!(body.status==='disabled'&&action==='credit_transfer_capabilities')?errors[body.status]:null;
  if(fail)return res.status(fail[0]).json({code:fail[1],error:fail[2]});
  if(action==='credit_transfer_capabilities'){
    return res.status(200).json(body.status==='ready'&&body.version===1?{enabled:true,version:1}:{enabled:false});
  }
  if(action==='credit_transfer_cards'){
    if(body.status!=='ok'||!Array.isArray(body.items)||body.items.length>30||typeof body.has_more!=='boolean')throw Error();
    const items=body.items.map(x=>{
      if(!plain(x)||typeof x.id!=='string'||!uuid.test(x.id)||!cents(x.amount_cents)||typeof x.mine!=='boolean'||!date(x.created_at))throw Error();
      return {id:x.id,amount_cents:x.amount_cents,mine:x.mine,created_at:x.created_at};
    });
    return res.status(200).json({status:'ok',items,has_more:body.has_more});
  }
  if(action==='credit_transfer_status'&&body.status==='not_found')return res.status(200).json({status:'not_found'});
  if(typeof body.request_id!=='string'||!v4.test(body.request_id)||typeof body.recipient!=='string'||!handle.test(body.recipient)||!cents(body.amount_cents))throw Error();
  const identity={request_id:body.request_id,recipient:body.recipient,amount_cents:body.amount_cents};
  if(body.status==='rejected'&&Object.hasOwn(rejected,body.code))
    return res.status(200).json({status:'rejected',...identity,code:body.code,error:rejected[body.code]});
  if(body.status!=='sent'||!Number.isSafeInteger(body.balance_cents)||body.balance_cents<0||body.balance_cents>1e12||typeof body.replayed!=='boolean'
    ||(body.thread_id!==null&&(typeof body.thread_id!=='string'||!uuid.test(body.thread_id))))throw Error();
  return res.status(200).json({status:'sent',...identity,balance_cents:body.balance_cents,thread_id:body.thread_id,replayed:body.replayed});
}
const feedback='/rest/v1/feedback';
const rpc='/rest/v1/rpc/';
const shareToken=s=>typeof s==='string'&&s.length===32&&/^[A-Za-z0-9_-]{32}$/.test(s);
const validPhotoId=x=>typeof x==='string'&&uuid.test(x);
const noPhoto={status:'missing'};
function travelPhotoOutput(res,data){
  if(['login','missing'].includes(data?.status))return res.status(200).json({status:data.status});
  if(data?.status!=='ok'||data.mime!=='image/jpeg'||typeof data.image_b64!=='string'
    ||data.image_b64.length>546136||!/^[A-Za-z0-9+/]+={0,2}$/.test(data.image_b64))return res.status(503).end();
  return res.status(200).json({status:'ok',mime:'image/jpeg',image_b64:data.image_b64});
}
async function travelPublicPhoto(args,cfg,net,res){
  if(!plain(args)||!keyset(args,['token','event','photo_id'])||!shareToken(args.token)
    ||!validPhotoId(args.event)||!validPhotoId(args.photo_id))return res.status(200).json(noPhoto);
  const r=await net(cfg.host+rpc+'bowen_travel_photo_link_read',{
    method:'POST',headers:{apikey:cfg.publicKey,'Content-Type':'application/json'},
    body:JSON.stringify({p_token:args.token,p_event:args.event,p_photo:args.photo_id}),
    redirect:'error',cache:'no-store',signal:AbortSignal.timeout(12000)
  });
  return r.ok?travelPhotoOutput(res,await r.json()):res.status(503).end();
}
async function travelPublic(args,cfg,net,res){
  if(!plain(args)||!keyset(args,['token'])||!shareToken(args.token))
    return res.status(200).json({status:'missing'});
  // This branch is intentionally anonymous, even when the browser has a session.
  const request=name=>net(cfg.host+rpc+name,{
    method:'POST',headers:{apikey:cfg.publicKey,'Content-Type':'application/json'},
    body:JSON.stringify({p_token:args.token}),redirect:'error',cache:'no-store',signal:AbortSignal.timeout(12000)
  });
  let upstream=await request('bowen_travel_photo_link_detail');
  if(upstream.status===404)upstream=await request('bowen_travel_link_read');
  if(!upstream.ok)return res.status(503).end();
  const data=await upstream.json();
  if(data?.status==='missing')return res.status(200).json({status:'missing'});
  if(data?.status!=='ok'||typeof data.id!=='string'||!uuid.test(data.id)
    ||![data.title,data.start,data.end].every(v=>typeof v==='string')
    ||!Array.isArray(data.events)||data.events.length>300)return res.status(503).end();
  const events=data.events.map(e=>{
    if(!plain(e)||typeof e.id!=='string'||!uuid.test(e.id)
      ||![e.day,e.at,e.place,e.map,e.note].every(v=>typeof v==='string'))throw Error();
    return {id:e.id,day:e.day,at:e.at,place:e.place,map:e.map,note:e.note,...(validPhotoId(e.photo_id)?{photo_id:e.photo_id}:{})};
  });
  return res.status(200).json({status:'ok',id:data.id,title:data.title,start:data.start,end:data.end,events});
}
function operation(action,args){
  if(action==='calendar'&&plain(args)&&keyset(args,['op','p'])&&plain(args.p)){
    const {op,p}=args;
    if((op==='sync_pull'&&keyset(p,['ids'])&&plain(p.ids))||
       (op==='sync_push'&&keyset(p,['rev','data','deleted'])&&Number.isSafeInteger(p.rev)&&p.rev>=0&&plain(p.data)&&plain(p.deleted)))
      return [rpc+'bowen_calendar_auto','POST',{op,p}];
    const activationKeys=['request','accepted','auto_renew','remind_expiry','data'];
    if(['status','get'].includes(op)&&keyset(p,[])||
      op==='activate'&&(keyset(p,activationKeys)||keyset(p,[...activationKeys,'expect_member'])&&p.expect_member===true&&p.auto_renew===false)&&typeof p.request==='string'&&v4.test(p.request)&&p.accepted===true&&typeof p.auto_renew==='boolean'&&typeof p.remind_expiry==='boolean'&&plain(p.data)||
      op==='renewal'&&keyset(p,['auto_renew'])&&typeof p.auto_renew==='boolean'||
      op==='reminders'&&keyset(p,['remind_expiry'])&&typeof p.remind_expiry==='boolean'||
      op==='put'&&keyset(p,['rev','data'])&&Number.isSafeInteger(p.rev)&&p.rev>=0&&plain(p.data))
        return [rpc+'bowen_calendar_cloud','POST',{op,p}];
    return null;
  }
  if(action==='travel_photo'&&plain(args)&&keyset(args,['id','event','photo_id'])&&
    [args.id,args.event,args.photo_id].every(validPhotoId))
      return [rpc+'bowen_travel_photo_read','POST',{p_trip:args.id,p_event:args.event,p_photo:args.photo_id}];

  if(action==='travel'&&plain(args)&&keyset(args,['op','p'])&&plain(args.p)){
    if(args.op==='save_draft'&&keyset(args.p,['job','title','start','end','events'])&&v4.test(args.p.job||'')&&
      Array.isArray(args.p.events)&&args.p.events.length>=1&&args.p.events.length<=84&&Buffer.byteLength(JSON.stringify(args.p))<=50000)
      return [rpc+'bowen_travel_save_draft','POST',{p:args.p}];
    if(args.op==='get'&&keyset(args.p,['id'])&&validPhotoId(args.p.id))
      return [rpc+'bowen_travel_photo_detail','POST',{p:args.p}];
    if(args.op==='link_create'&&keyset(args.p,['id','quota'])&&typeof args.p.id==='string'&&uuid.test(args.p.id)
      &&(args.p.quota===null||(Number.isInteger(args.p.quota)&&args.p.quota>=1&&args.p.quota<=10000)))
      return [rpc+'bowen_travel_link_create','POST',{p_id:args.p.id,p_quota:args.p.quota}];
    if(args.op==='link_create'&&keyset(args.p,['id'])&&typeof args.p.id==='string'&&uuid.test(args.p.id))
      return [rpc+'bowen_travel_link_create','POST',{p_id:args.p.id}];
    if(args.op==='link_join'&&keyset(args.p,['token'])&&shareToken(args.p.token))
      return [rpc+'bowen_travel_link_join','POST',{p_token:args.p.token}];
  }
  if(action==='travel'&&plain(args)&&args.op==='remove_trip'&&keyset(args,['op','p'])&&
    plain(args.p)&&keyset(args.p,['id'])&&typeof args.p.id==='string'&&uuid.test(args.p.id))
    return [rpc+'bowen_travel_remove_trip','POST',{p_id:args.p.id}];
  if(action==='travel'&&plain(args)&&typeof args.op==='string'&&
    ['list','create','get','save','delete','code','join','share','role','save_friend','preview_friend'].includes(args.op)&&
    plain(args.p)&&new TextEncoder().encode(JSON.stringify(args.p)).length<=9000&&keyset(args,['op','p']))
    return [rpc+'bowen_travel_op','POST',{op:args.op,p:args.p}];
  if(action==='credit_transfer_capabilities'&&keyset(args,[]))
    return [rpc+'bowen_credit_transfer_capabilities','POST',{}];
  if(action==='credit_transfer'&&keyset(args,['recipient','amount','request_id'])&&typeof args.recipient==='string'&&handle.test(args.recipient)
    &&positiveAmount(args.amount)&&typeof args.request_id==='string'&&v4.test(args.request_id))
    return [rpc+'bowen_credit_transfer','POST',{p_recipient:args.recipient,p_amount:args.amount,p_request:args.request_id}];
  if(action==='credit_transfer_status'&&keyset(args,['request_id'])&&typeof args.request_id==='string'&&v4.test(args.request_id))
    return [rpc+'bowen_credit_transfer_status','POST',{p_request:args.request_id}];
  if(action==='credit_transfer_cards'&&typeof args.thread==='string'&&uuid.test(args.thread)
    &&(keyset(args,['thread'])||(keyset(args,['thread','before','prior'])&&date(args.before)&&typeof args.prior==='string'&&uuid.test(args.prior))))
    return [rpc+'bowen_credit_transfer_cards','POST',{p_thread:args.thread,p_before:args.before??null,p_before_id:args.prior??null}];
  if(action==='complaint_results'&&keyset(args,[]))
    return [rpc+'bowen_feedback_list','POST',{p_scope:'mine'}];
  if(action==='feedback_list'&&['auto','mine'].includes(args.scope??'auto'))
    return [rpc+'bowen_feedback_list','POST',{p_scope:args.scope??'auto'}];
  if(action==='feedback_create'&&typeof args.category==='string'&&typeof args.subject==='string'&&typeof args.body==='string')
    return [feedback,'POST',{category:args.category,subject:args.subject,body:args.body},'return=minimal'];
  if(action==='feedback_status'&&typeof args.id==='string'&&uuid.test(args.id)&&['new','in_review','resolved','closed'].includes(args.status)){
    const reply=typeof args.reply==='string'?args.reply.trim():null;
    if(args.status==='resolved'){
      if(!reply||Array.from(reply).length>3000)return null;
    }else if(args.reply!=null)return null;
    return [rpc+'bowen_feedback_status','POST',{p_id:args.id,p_status:args.status,p_reply:reply}];
  }
  if(action==='nickname_save'&&typeof args.nickname==='string'&&Array.from(args.nickname.trim()).length>=1&&Array.from(args.nickname.trim()).length<=40)
    return [rpc+'bowen_save_nickname','POST',{p_nickname:args.nickname.trim()}];
  if(action==='bowen_daily_checkin'&&keyset(args,[]))return [rpc+action,'POST',{}];
  if(action==='bowen_account')return [rpc+action,'POST',{}];
  if(action==='bowen_staff_accounts'&&typeof args.p_search==='string'&&args.p_search.length<=40)
    return [rpc+action,'POST',{p_search:args.p_search}];
  if(action==='bowen_owner_set_role'&&uuid.test(args.p_user||'')&&['user','admin'].includes(args.p_role))
    return [rpc+action,'POST',{p_user:args.p_user,p_role:args.p_role}];
  if(action==='bowen_owner_membership_status'&&keyset(args,['p_user'])&&typeof args.p_user==='string'&&uuid.test(args.p_user))
    return [rpc+action,'POST',{p_user:args.p_user}];
  if(action==='bowen_owner_set_membership'&&keyset(args,['p_user','p_mode','p_valid_through','p_request'])&&
    typeof args.p_user==='string'&&uuid.test(args.p_user)&&typeof args.p_request==='string'&&v4.test(args.p_request)&&
    ['none','dated','permanent'].includes(args.p_mode)&&
    (args.p_mode==='dated'?typeof args.p_valid_through==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(args.p_valid_through):args.p_valid_through===null))
    return [rpc+action,'POST',{p_user:args.p_user,p_mode:args.p_mode,p_valid_through:args.p_valid_through,p_request:args.p_request}];
  if(action==='bowen_owner_account_details'&&keyset(args,['p_user'])&&uuid.test(args.p_user||''))
    return [rpc+action,'POST',{p_user:args.p_user}];
  if(action==='bowen_owner_edit_account'&&keyset(args,['p_user','p_nickname','p_email'])&&uuid.test(args.p_user||'')&&
    typeof args.p_nickname==='string'&&[...args.p_nickname.trim()].length>=1&&[...args.p_nickname.trim()].length<=40&&
    (args.p_email===null||(typeof args.p_email==='string'&&args.p_email.length<=254&&
      (args.p_email===''||/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(args.p_email)))))
    return [rpc+action,'POST',{p_user:args.p_user,p_nickname:args.p_nickname.trim(),p_email:args.p_email}];
  if(action==='bowen_owner_credit_delta'&&keyset(args,['p_user','p_delta','p_reason','p_request'])&&uuid.test(args.p_user||'')&&
    v4.test(args.p_request||'')&&Number.isSafeInteger(args.p_delta)&&args.p_delta!==0&&Math.abs(args.p_delta)<=1e12&&
    typeof args.p_reason==='string'&&args.p_reason.trim()&&args.p_reason.trim().length<=120)
    return [rpc+action,'POST',{p_user:args.p_user,p_delta:args.p_delta,p_request:args.p_request,p_reason:args.p_reason.trim()}];
  if(action==='bowen_owner_delete_account'&&keyset(args,['p_user','p_confirm'])&&uuid.test(args.p_user||'')&&
    typeof args.p_confirm==='string'&&(handle.test(args.p_confirm)||uuid.test(args.p_confirm)))
    return [rpc+action,'POST',{p_user:args.p_user,p_confirm:args.p_confirm}];
  return null;
}
export function createCloudSession({env=process.env,net=fetch,now=Date.now}={}){
  const serveOnlineGames=createGamesHandler({env,net});
  return async function(req,res){
    if(req.query?.__tong_games_route==='1'||(req.url||'').split('?')[0]==='/api/online-games')return serveOnlineGames(req,res);
    res.setHeader('Cache-Control','private, no-store');
    res.setHeader('Vary','Origin, Cookie');
    if(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host)return res.status(403).json({error:'只允许本站操作'});
    const cfg=settings(env,{requireServer:false});
    let prior=(req.headers.cookie||'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
    const headers=t=>({apikey:cfg.publicKey,Authorization:'Bearer '+t});
    if(req.method==='DELETE'){
      const hadWeb=/(^|;\s*)__Host-bowen-web(?:-generation)?=/.test(req.headers.cookie||'');
      if(hadWeb)clearWebSession(res,true);else res.setHeader('Set-Cookie',cookie('',0));
      if(!hadWeb&&!tokenValid(prior))return res.status(204).end();
      if(!cfg)return res.status(503).end();
      try{
        const token=hadWeb?await renewWebSession(req,res,cfg,net,{forLogout:true}):prior;
        if(!tokenValid(token))return res.status(204).end();
        const r=await net(cfg.host+'/auth/v1/logout?scope=local',{method:'POST',headers:headers(token),cache:'no-store',signal:AbortSignal.timeout(8000)});
        return res.status(r.ok||r.status===401||r.status===403?204:503).end();
      }catch{return res.status(503).end();}
    }
    if(req.method==='POST'){
      const token=req.headers.authorization?.match(/^Bearer ([-.\w]+)$/)?.[1];
      if(!cfg)return res.status(503).end();
      if(!tokenValid(token))return res.status(401).end();
      try{

        const hasJSON=/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||'');
        let body;
        if(hasJSON){
          if(Number(req.headers['content-length'])>2048)return res.status(413).end();
          try{body=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return res.status(400).end();}
        }
        if(!await identify(cfg,token,net))return res.status(401).end();
        if(hasJSON){
          if(!plain(body)||!keyset(body,['refresh_token'])||!refreshOK(body.refresh_token))return res.status(400).end();
          if(!await acceptWebHandoff(req,res,cfg,token,body.refresh_token,net))return res.status(401).end();
        }else if(/(^|;\s*)__Host-bowen-web(?:-generation)?=/.test(req.headers.cookie||'')){
          res.setHeader('Set-Cookie',[cookie(token,3600),...clearWebMarkers()]);
        }else res.setHeader('Set-Cookie',cookie(token,3600));
        return res.status(204).end();
      }catch{return res.status(503).end();}
    }
    if(req.method!=='PUT'){res.setHeader('Allow','POST, PUT, DELETE');return res.status(405).end();}
    if(!cfg)return res.status(503).end();
    if(!/^application\/json(?:\s*;|$)/i.test(req.headers['content-type']||''))return res.status(415).end();
    const declaredSize=Number(req.headers['content-length']);
    if(declaredSize>travelPhotoWireLimit)return res.status(413).end();
    try{
      let body;
      try{body=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return res.status(400).end();}
      if(!plain(body)||typeof body.action!=='string')return res.status(400).end();
      const actualSize=Buffer.byteLength(typeof req.body==='string'?req.body:JSON.stringify(body));
      const ceiling=travelPhotoSave(body)?travelPhotoWireLimit:
        referralScreenshotBody(body)?referralWireLimit:
        body.action==='travel'&&body.args?.op==='save_draft'?52000:
        body.action==='calendar'&&['sync_pull','sync_push'].includes(body.args?.op)?660000:
        body.action==='calendar'&&['put','activate'].includes(body.args?.op)?470000:18000;
      if(Math.max(declaredSize||0,actualSize)>ceiling)return res.status(413).end();
      if(body.action==='travel_photo_public')return await travelPublicPhoto(body.args,cfg,net,res);
      if(body.action==='travel_public')return await travelPublic(body.args,cfg,net,res);
      if(referralPublic(body.action)) return await handleReferral({req,res,env,net,body});
      const refresh=beforeWebSession({req,res,cfg,net});if(refresh)prior=await refresh;
      if(referralAction(body.action)) return await handleReferral({req,res,env,net,prior,body});
      if(!tokenValid(prior))return res.status(401).end();
      if(!plain(body.args??{}))return res.status(400).end();
      if(body.action==='travel_generate_quote'||body.action==='travel_generate'){
        if(!keyset(body,['action','args']))return res.status(400).json({status:'invalid'});
        return await travelGeneration({action:body.action,args:body.args,session:prior,res,env,net,now});
      }
      if(body.action==='pdf_word_charge'||body.action==='pdf_word_status'||body.action==='pdf_word_quote'||body.action==='pdf_word_web_charge'){
        if(!keyset(body,['action','args'])||(body.action==='pdf_word_status'&&!keyset(body.args??{},[])))
          return res.status(400).end();
        return await pdfWordWallet({action:body.action,args:body.args,session:prior,res,env,net});
      }
      if(body.action==='owner_create_account'){
        const a=body.args, server=settings(env);
        if(!keyset(body,['action','args'])||!plain(a)||!keyset(a,['username','nickname','password','contact_email'])||
          typeof a.username!=='string'||!handle.test(a.username)||
          typeof a.nickname!=='string'||[...a.nickname.trim()].length<1||[...a.nickname.trim()].length>40||
          typeof a.password!=='string'||[...a.password].length<12||Buffer.byteLength(a.password)>64||
          typeof a.contact_email!=='string'||a.contact_email.length>254||
          (a.contact_email!==''&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(a.contact_email)))
          return res.status(400).json({code:'invalid'});
        const actor=await identify(cfg,prior,net);
        if(!actor)return res.status(401).end();
        // The migration must be installed before Auth is allowed to create anything.
        const check=await net(cfg.host+rpc+'bowen_owner_create_ready',{method:'POST',
          headers:{...headers(prior),'Content-Type':'application/json'},body:JSON.stringify({p_username:a.username}),
          cache:'no-store',redirect:'error',signal:AbortSignal.timeout(6000)});
        if(!check.ok)return res.status(503).end();
        const state=await check.json();
        if(state==='denied')return res.status(403).end();
        if(state==='taken')return res.status(409).json({code:'username_taken'});
        if(state!=='ready')return res.status(503).end();
        if(!server)return res.status(503).end();
        // Never use the unverified contact address for login, account recovery, or sending mail.
        const address='owner-'+randomUUID().replaceAll('-','')+'@accounts.invalid';
        const proof=randomBytes(32).toString('hex');
        const issued=await net(cfg.host+rpc+'bowen_owner_create_ticket',{method:'POST',
          headers:{...headers(prior),'Content-Type':'application/json'},body:JSON.stringify({
            p_username:a.username,p_email:address,p_digest:createHash('sha256').update(proof).digest('hex')}),
          cache:'no-store',redirect:'error',signal:AbortSignal.timeout(6000)});
        if(!issued.ok)return res.status(503).json({code:'ticket_unavailable'});
        const ticketState=await issued.json();
        if(ticketState==='denied')return res.status(403).json({code:'owner_required'});
        if(ticketState==='taken')return res.status(409).json({code:'username_taken'});
        if(ticketState!=='ready')return res.status(503).json({code:'ticket_unavailable'});
        const adminHeaders={apikey:server.serviceKey,...(server.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+server.serviceKey}:{}),'Content-Type':'application/json'};
        const created=await net(server.host+'/auth/v1/admin/users',{method:'POST',headers:adminHeaders,
          redirect:'error',cache:'no-store',signal:AbortSignal.timeout(8000),body:JSON.stringify({
            email:address,password:a.password,email_confirm:true,user_metadata:{bowen_signup_ticket:proof},
            app_metadata:{bowen_owner_create_v1:{actor,username:a.username,nickname:a.nickname.trim(),contact_email:a.contact_email||null}}
          })});
        if(created.status===429)return res.status(429).json({code:'limited'});
        if(!created.ok){
          const detail=await created.json().catch(()=>null);
          const code=detail?.code||detail?.error_code||'';
          if(code==='weak_password')return res.status(400).json({code:'weak_password'});
          if(created.status===403)return res.status(503).json({code:'creation_authorization_failed'});
          return res.status(503).json({code:'unable_to_create'});
        }
        const identity=await created.json();
        if(!uuid.test(identity?.id||''))return res.status(503).end();
        return res.status(201).json({status:'created',username:a.username});
      }
      if(body.action==='owner_change_registration_email'){
        const a=body.args,server=settings(env);
        if(!keyset(body,['action','args'])||!plain(a)||!keyset(a,['p_user','p_expected','p_email','p_confirm'])||
           !uuid.test(a.p_user||'')||!(a.p_expected===null||typeof a.p_expected==='string'&&a.p_expected.length<=254)||
           typeof a.p_email!=='string'||a.p_email.length>254||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(a.p_email)||
           typeof a.p_confirm!=='string'||a.p_confirm.length>36)return res.status(400).json({status:'invalid'});
        const email=a.p_email.trim().toLowerCase();
        if(email.endsWith('@accounts.invalid'))return res.status(400).json({status:'invalid'});
        const actor=await identify(cfg,prior,net);
        if(!actor)return res.status(401).end();
        const ownerRpc=async(name,args)=>net(cfg.host+rpc+name,{method:'POST',headers:{...headers(prior),'Content-Type':'application/json'},
          body:JSON.stringify(args),cache:'no-store',redirect:'error',signal:AbortSignal.timeout(6000)});
        const check=await ownerRpc('bowen_owner_email_change_ready',{...a,p_email:email});
        if(check.status===401||check.status===403)return res.status(check.status).end();
        if(!check.ok||!server)return res.status(503).end();
        const state=await check.json();
        if(state?.status!=='ready')return res.status(200).json({status:state?.status||'invalid'});
        const adminHeaders={apikey:server.serviceKey,...(server.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+server.serviceKey}:{}),'Content-Type':'application/json'};
        // Explicitly confirmed by the authenticated owner. No password or user ID changes.
        const changed=await net(server.host+'/auth/v1/admin/users/'+a.p_user,{method:'PUT',headers:adminHeaders,
          redirect:'error',cache:'no-store',signal:AbortSignal.timeout(8000),body:JSON.stringify({email,email_confirm:true})});
        if(!changed.ok){
          const detail=await changed.json().catch(()=>null);
          if(['email_exists','user_already_exists'].includes(detail?.code||detail?.error_code))return res.status(200).json({status:'email_taken'});
          return res.status(changed.status===429?429:503).end();
        }
        const updated=await changed.json();
        if(updated?.id!==a.p_user||String(updated.email||'').toLowerCase()!==email)return res.status(503).end();
        const audit=await ownerRpc('bowen_owner_email_change_audit',{p_user:a.p_user,p_email:email});
        if(!audit.ok||await audit.json()!==true)return res.status(503).end();
        return res.status(200).json({status:'saved'});
      }
      if(body.action==='owner_reset_password'){
        const a=body.args, server=settings(env);
        if(!keyset(body,['action','args'])||!plain(a)||!keyset(a,['p_user','password'])||!uuid.test(a.p_user||'')||
          typeof a.password!=='string'||[...a.password].length<12||Buffer.byteLength(a.password)>64)
          return res.status(400).end();
        if(!await identify(cfg,prior,net))return res.status(401).end();
        // The authenticated owner RPC authorizes the exact target and never permits resetting the owner.
        const check=await net(cfg.host+rpc+'bowen_owner_account_details',{method:'POST',
          headers:{...headers(prior),'Content-Type':'application/json'},body:JSON.stringify({p_user:a.p_user}),
          cache:'no-store',redirect:'error',signal:AbortSignal.timeout(6000)});
        if(check.status===403||check.status===401)return res.status(check.status).end();
        if(!check.ok||!server)return res.status(503).end();
        const details=await check.json();
        if(details?.status==='not_found')return res.status(404).end();
        if(details?.status!=='ok'||details.password_reset_allowed!==true)return res.status(403).end();
        const adminHeaders={apikey:server.serviceKey,...(server.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+server.serviceKey}:{}),'Content-Type':'application/json'};
        const changed=await net(server.host+'/auth/v1/admin/users/'+a.p_user,{method:'PUT',headers:adminHeaders,
          redirect:'error',cache:'no-store',signal:AbortSignal.timeout(8000),body:JSON.stringify({password:a.password})});
        if(!changed.ok)return res.status(changed.status===429?429:503).end();
        return res.status(200).json({status:'saved'});
      }
      if(body.action==='travel_identity'){
        if(!keyset(body.args??{},[]))return res.status(400).end();
        const actor=await identify(cfg,prior,net);
        if(!actor)return res.status(401).end();
        return res.status(200).json({id:actor});
      }
      if(body.action==='membership_status'){
        if(!keyset(body.args??{},[]))return res.status(400).end();
        const actor=await identify(cfg,prior,net);
        if(!actor)return res.status(401).end();
        const asOf=new Date(now()).toISOString();
        const q=new URLSearchParams({select:'expires_at',user_id:'eq.'+actor,revoked_at:'is.null',
          active_from:'lte.'+asOf,expires_at:'gt.'+asOf,limit:'1'});
        const result=await net(cfg.host+'/rest/v1/memberships?'+q,{headers:headers(prior),
          redirect:'error',cache:'no-store',signal:AbortSignal.timeout(6000)});
        if(result.status===401||result.status===403)return res.status(401).end();
        if(!result.ok)return res.status(503).end();
        const items=await result.json();
        if(!Array.isArray(items)||items.length>1)return res.status(503).end();
        if(!items.length)return res.status(200).json({member:false,permanent_member:false,expires_at:null});
        const expires=items[0]?.expires_at;
        if(expires==='infinity')return res.status(200).json({member:true,permanent_member:true,expires_at:null});
        if(!date(expires)||Date.parse(expires)<=Date.parse(asOf))return res.status(503).end();
        return res.status(200).json({member:true,permanent_member:false,expires_at:new Date(expires).toISOString()});
      }
      if(body.action==='calendar'){
        const calendar=operation('calendar',body.args);
        if(!calendar)return res.status(400).json({status:'invalid',error:'云备份请求格式无效。'});
        // Browser product surfaces are read-only. Guest snooze is not exposed here.
        if(!['status','get'].includes(body.args.op)&&!calendarMayWrite(req.headers))
          return res.status(403).json({status:'read_only',error:'网页版只能查看备忘，请在最新版潼Chat客户端操作。'});
        return await calendarRpc(req,res,cfg,prior,calendar[2],net);
      }
      let op;
      const args=body.args;
      if(body.action==='travel'&&plain(args)&&args.op==='save'&&plain(args.p)&&
          (Object.hasOwn(args.p,'image_b64')||Object.hasOwn(args.p,'remove_image'))){
        const {image_b64,remove_image,...fields}=args.p, hasImage=Object.hasOwn(args.p,'image_b64');
        if(!keyset(args,['op','p'])||Buffer.byteLength(JSON.stringify(fields))>9000||
          !validPhotoId(fields.id)||hasImage===Object.hasOwn(args.p,'remove_image')||
          (!hasImage&&remove_image!==true))return res.status(200).json({status:'invalid'});
        if(!await identify(cfg,prior,net))return res.status(401).end();
        let photo=null;
        if(hasImage)try{photo=await normalizeTravelPhoto(image_b64);}
          catch{return res.status(200).json({status:'invalid',error:'图片无法读取或体积过大。'});}
        op=[rpc+'bowen_travel_photo_save','POST',{p:fields,p_image:photo,p_remove:!hasImage}];
      }else op=operation(body.action,body.args??{});

      if(!op)return transferAction(body.action)?res.status(400).json({code:'invalid',error:errors.invalid[2]}):res.status(400).end();
      const transferEnabled=env.BOWEN_TRANSFER_ENABLED==='1';
      const availability=body.action==='credit_transfer_capabilities';
      if(availability&&!transferEnabled){
        if(!await identify(cfg,prior,net)){
          if(!refresh)res.setHeader('Set-Cookie',cookie('',0));
          return res.status(401).json({code:'login',error:errors.login[2]});
        }
        return res.status(200).json({enabled:false});
      }
      if(body.action==='credit_transfer'&&!transferEnabled)
        return res.status(503).json({code:'disabled',error:'好友转账暂未开放。'});
      const [path,method,payload,prefer]=op;
      const fetchOp=(target,bodyPayload)=>net(cfg.host+target,{method,headers:{...headers(prior),...(bodyPayload===undefined?{}:{'Content-Type':'application/json'}),...(prefer?{Prefer:prefer}:{})},body:bodyPayload===undefined?undefined:JSON.stringify(bodyPayload),...(transferAction(body.action)||target.includes('bowen_travel_photo_')?{redirect:'error'}:{}),cache:'no-store',signal:AbortSignal.timeout(12000)});
      let upstream=await fetchOp(path,payload);
      if(upstream.status===404&&path===rpc+'bowen_travel_photo_detail')
        upstream=await fetchOp(rpc+'bowen_travel_op',{op:'get',p:payload.p});

      if(upstream.status===401&&!refresh)res.setHeader('Set-Cookie',cookie('',0));
      if(!upstream.ok){
        if(availability&&upstream.status!==401&&upstream.status!==403)
          return res.status(200).json({enabled:false});
        return res.status(upstream.status>=500?503:upstream.status).end();
      }
      const raw=await upstream.text();
      if(transferAction(body.action)){
        const data=raw?JSON.parse(raw):null;
        if(data?.status==='login'&&!refresh)res.setHeader('Set-Cookie',cookie('',0));
        return transferOutput(res,data,body.action);
      }
      if(body.action==='travel_photo')return travelPhotoOutput(res,raw?JSON.parse(raw):null);
      if(body.action==='complaint_results'){
        const rows=raw?JSON.parse(raw):null;
        if(!Array.isArray(rows)||rows.length>50)return res.status(503).end();
        const items=rows.filter(x=>plain(x)&&['complaint','appeal'].includes(x.category)).map(x=>{
          if(typeof x.id!=='string'||!uuid.test(x.id)||!['new','in_review','resolved','closed'].includes(x.status)
            ||typeof x.subject!=='string'||!date(x.created_at)
            ||x.resolution_reply!=null&&typeof x.resolution_reply!=='string'
            ||x.resolved_at!=null&&!date(x.resolved_at))throw Error();
          return {id:x.id,category:x.category,subject:x.subject,status:x.status,created_at:x.created_at,
            resolution_reply:x.resolution_reply??null,resolved_at:x.resolved_at??null};
        });
        return res.status(200).json({items});
      }
      return raw?res.status(upstream.status).json(JSON.parse(raw)):res.status(upstream.status).end();
    }catch{return res.status(503).end();}
  };
}
export default createCloudSession();
