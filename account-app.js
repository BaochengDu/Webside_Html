import {walletAccountBalance,walletHistoryRows} from '/wallet-balance.mjs?v=2';
import {initReferralWallet,referralToken} from '/referral-wallet.js?v=2';
import {enterSubmits,submitForm} from '/form-enter.js?v=1';
import {clearProfileAvatar,showProfileAvatar} from './profile-avatar.js?v=2';
const $=id=>document.getElementById(id);
if(/BowenToolkit(?:Toolbar|NativeASR)/i.test(navigator.userAgent))document.documentElement.dataset.accountShell='toolkit';
if(/BowenToolkitNativeLogout\/1/.test(navigator.userAgent))document.documentElement.dataset.accountLogout='native';
const login=$('login'),form=$('feedback');
const states={new:'待处理',in_review:'处理中',resolved:'已解决',closed:'已关闭'};
const categories={suggestion:'功能建议',bug:'功能故障',complaint:'投诉'};
const feedbackTime=new Intl.DateTimeFormat('zh-CN',{timeZone:'Asia/Shanghai',year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',hourCycle:'h23'});
const when=value=>value&&Number.isFinite(Date.parse(value))?feedbackTime.format(new Date(value)):'时间未知';
const resolutionDialog=$('feedback-resolution-dialog'),resolutionForm=$('feedback-resolve'),replyField=$('feedback-reply');
let resolution=null;
let session=null,profile=null,refreshSerial=0,busy=false,pending=null,provisional=null,provisionalRefresh=null,currentPanel='login-card',loginMode='email';
async function sessionCall(action,args={},timeout=15000){
  const response=await fetch('/api/cloud-session',{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({action,args}),cache:'no-store',signal:AbortSignal.timeout(timeout)});
  if(!response.ok){const e=new Error('account request failed');e.http=response.status;const detail=await response.json().catch(()=>null);if(typeof detail?.code==='string')e.code=detail.code;throw e;}
  const raw=await response.text();return raw?JSON.parse(raw):null;
}
const authPanels=['signup-card','recover-card','verify-card','profile-card','password-card'];
function note(message){$('notice').textContent=message;}
function returnAfterLogin(){
 if(launchReferralWallet&&profile){launchReferralWallet=false;openReferralWallet();return;}
 const p=new URLSearchParams(location.search),target=p.get('return'),peer=p.get('peer'),thread=p.get('thread');
 const handle=typeof peer==='string'&&/^[a-z0-9_]{3,32}$/i.test(peer);
 if(target==='profile'){location.assign('/profile.html'+(handle?'?user='+encodeURIComponent(peer):''));return;}
 if(target==='travel-share'){
  const token=/^#share=([A-Za-z0-9_-]{32})$/.exec(location.hash)?.[1];
  location.assign('/travel.html'+(token?'#share='+token:''));return;
 }
 if(target==='travel'){
  const id=p.get('trip');
  location.assign('/travel.html'+(/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(id??'')?'?trip='+id:''));return;
 }
 if(target==='chat'){location.assign('/chat.html');return;}
 if(target==='direct-messages'){
  const valid=typeof thread==='string'&&/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(thread);
  const q=new URLSearchParams();if(valid)q.set('thread',thread);else if(handle)q.set('peer',peer);if(p.get('app')==='1'&&/Android|Bowen/i.test(navigator.userAgent))q.set('app','1');
  location.assign('/direct-messages.html'+(q.size?'?'+q:''));return;
 }
 if(target==='friends'||target==='album'||target==='meeting-minutes'||target==='video-subtitles'||target==='calendar')location.assign('/'+target+'.html');
}
let config=null;
async function getAccountConfig(){
 if(config)return config;
 const r=await fetch('/api/account-config',{cache:'no-store',signal:AbortSignal.timeout(10000)});
 if(!r.ok)throw Error('account service not configured');
 const data=await r.json();
 if(typeof data?.host!=='string'||!data.host.startsWith('https://')||typeof data.key!=='string'||!data.key)throw Error('account service not configured');
 return config=data;
}
function enabled(next){
  busy=!next;document.querySelectorAll('form button[type=submit],#logout,#refresh,#list select,#staff-feedback-list select,#staff-feedback-refresh,[data-panel],#resend-code,#staff-open,#staff-close,#account-refresh,#staff-users button,[data-login-mode]').forEach(b=>{b.disabled=busy;});
}
async function request(path,{method='GET',body,token,headers={}}={}){
  const {host,key}=await getAccountConfig();
  const response=await fetch(host+path,{method,headers:{apikey:key,...(token?{Authorization:'Bearer '+token}:{}),...(body===undefined?{}:{'Content-Type':'application/json'}),...headers},body:body===undefined?undefined:JSON.stringify(body),cache:'no-store',referrerPolicy:'no-referrer',signal:AbortSignal.timeout(15000)});
  if(!response.ok){const e=new Error('request failed');e.http=response.status;throw e;}
  const raw=await response.text();return raw?JSON.parse(raw):null;
}
function showLogin(){
  $('account-check').hidden=true;clearProfileAvatar();
  refreshSerial++;profile=null;session=null;pending=null;provisional=null;provisionalRefresh=null;form.reset();login.reset();$('list').replaceChildren();$('staff-feedback-list').replaceChildren();$('staff-feedback').hidden=true;$('feedback-card').open=false;if(resolutionDialog.open)resolutionDialog.close();
  authPanels.forEach(id=>{$(id).hidden=true;$(id).querySelector('form')?.reset();});currentPanel='login-card';
  $('login-card').hidden=false;$('feedback-card').hidden=true;$('inbox').hidden=true;$('logout').hidden=true;
  for(const id of ['account-home','staff-home','staff-open']) $(id).hidden=true;
  closeStaffDialog();$('staff-users').replaceChildren();$('coin-history').replaceChildren();
  login.elements.password.type='password';$('show').setAttribute('aria-pressed','false');$('show').textContent='显示';
}
function showAccount(){
  $('account-check').hidden=true;
  $('login-card').hidden=true;authPanels.forEach(id=>{$(id).hidden=true;});$('feedback-card').hidden=false;$('inbox').hidden=false;$('logout').hidden=false;
  $('greeting').textContent='你好，'+profile.nickname+' · '+(roleNames[profile.role]||'用户');
  $('staff-feedback').hidden=!isStaff();
  $('account-home').hidden=false;$('staff-home').hidden=true;$('staff-open').hidden=!isStaff();
}
function feedbackRow(row,staff,opened){
  const li=elem('li'),details=elem('details'),summary=elem('summary'),meta=elem('small');
  li.className='feedback-entry';li.dataset.feedbackId=row.id;details.open=opened.has(row.id);
  const label=elem('div');label.className='feedback-summary-label';label.append(elem('strong',row.subject),meta);
  summary.append(label,elem('span',(categories[row.category]||'反馈')+' · '+(states[row.status]||'未知状态')));
  meta.className='feedback-meta';
  meta.textContent=(row.reporter_username?'@'+row.reporter_username:'未设置账号 ID')+' · '+when(row.created_at);
  const body=elem('p',row.body);body.className='feedback-body';
  details.append(summary,body);
  if(row.resolution_reply){
    const reply=elem('div');reply.className='feedback-reply';
    const h=elem('strong','处理回复'),at=elem('small',when(row.resolved_at)),content=elem('p',row.resolution_reply);
    at.className='feedback-meta';content.className='feedback-body';reply.append(h,at,content);details.append(reply);
  }
  if(staff){
    const toolbar=elem('div'),select=elem('select');toolbar.className='account-actions';
    select.setAttribute('aria-label','状态：'+row.subject);
    for(const [value,label] of Object.entries(states))select.add(new Option(label,value));
    select.value=row.status;select.disabled=busy;
    select.onchange=()=>{
      const status=select.value;select.value=row.status;
      if(status==='resolved'){openResolution(row);return;}
      void task(async()=>{
        const changed=await sessionCall('feedback_status',{id:row.id,status});
        if(changed?.length!==1)throw new Error('not updated');
        await loadFeedback();note('已更新处理状态。');window.dispatchEvent(new Event('bowen:notices-refresh'));
      },'状态未保存，请刷新重试。');
    };
    toolbar.append(select);
    if(row.status==='resolved'){
      const edit=elem('button',row.resolution_reply?'更新处理回复':'补充处理回复');edit.type='button';edit.onclick=()=>openResolution(row);toolbar.append(edit);
    }
    details.append(toolbar);
  }
  li.append(details);return li;
}
function openResolution(row){
 if(busy)return;
 resolution=row;replyField.value=row.resolution_reply||'';
 $('feedback-resolve-subject').textContent=row.subject;$('feedback-reply-status').textContent='';
 resolutionDialog.showModal();replyField.focus();
}
$('feedback-resolve-cancel').onclick=()=>{if(!busy)resolutionDialog.close();};
resolutionDialog.addEventListener('close',()=>{resolution=null;resolutionForm.reset();$('feedback-reply-status').textContent='';});
resolutionDialog.addEventListener('cancel',e=>{if(busy)e.preventDefault();});
resolutionForm.onsubmit=async e=>{
 e.preventDefault();const row=resolution,reply=replyField.value.trim();
 if(!row||busy)return;
 if(!reply||Array.from(reply).length>3000){$('feedback-reply-status').textContent='请填写 1–3000 字的处理说明。';return;}
 enabled(false);$('feedback-reply-status').textContent='正在发送…';
 try{
   const changed=await sessionCall('feedback_status',{id:row.id,status:'resolved',reply});
   if(changed?.length!==1)throw Error('not updated');
   resolutionDialog.close();note('处理回复已保存，反馈者可以查看。');
   await loadFeedback().catch(()=>{});
   window.dispatchEvent(new Event('bowen:notices-refresh'));
 }catch(err){
   if(err.http===401){showLogin();note('登录已过期，请重新登录。');}
   else $('feedback-reply-status').textContent='没有保存成功，请重试。';
 }finally{enabled(true);}
};
async function loadFeedback(){
  const active=session;if(!active)return;
  const ticket=++refreshSerial,staff=isStaff();
  const [own,all]=await Promise.all([sessionCall('feedback_list',{scope:'mine'}),staff?sessionCall('feedback_list',{scope:'auto'}):[]]);
  if(ticket!==refreshSerial||active!==session)return;
  for(const [list,rows,canManage] of [[$('list'),own,false],[$('staff-feedback-list'),all,staff]]){
    const open=new Set([...list.querySelectorAll('li[data-feedback-id] details[open]')].map(x=>x.parentElement.dataset.feedbackId));
    list.replaceChildren(...(rows?.length?rows.map(row=>feedbackRow(row,canManage,open)):[elem('li','还没有反馈。')]));
  }
}
async function task(fn,message){if(busy)return;enabled(false);note('');try{await fn();}catch(e){
  if(e.http===401&&session){showLogin();note('登录已过期，请重新登录。');}else note(message);
}finally{enabled(true);}}
function chooseLogin(mode){
  loginMode=mode;
  for(const [name,id] of [['email','login-email'],['username','login-username']]){
    const use=mode===name;
    $(id).hidden=!use;login.elements[name].disabled=!use;login.elements[name].required=use;
  }
  for(const button of document.querySelectorAll('[data-login-mode]')){
    button.setAttribute('aria-pressed',String(button.dataset.loginMode===mode));
  }
}
for(const button of document.querySelectorAll('[data-login-mode]')){
  button.onclick=()=>{if(!busy){chooseLogin(button.dataset.loginMode);note('');login.elements[loginMode].focus();}};
}
login.onsubmit=e=>{e.preventDefault();task(async()=>{
  if(loginMode==='username'){
    const username=login.elements.username.value.trim().replace(/^@/,'').toLowerCase(),password=login.elements.password.value;
    if(!/^[a-z0-9_]{3,32}$/.test(username)){note('请输入注册时设置的账号 ID，不是昵称。');return;}
    let response;
    try{response=await fetch('/api/account-login',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({username,password}),cache:'no-store',signal:AbortSignal.timeout(15000)});}
    finally{login.elements.password.value='';}
    if(response.status===429){note('尝试次数过多，请稍后再试。');return;}
    if(response.status!==204)throw new Error('username sign-in failed');
    await restoreAccount();returnAfterLogin();return;
  }
  const credential={email:login.elements.email.value.trim(),password:login.elements.password.value};
  let result;try{result=await request('/auth/v1/token?grant_type=password',{method:'POST',body:credential});}finally{login.elements.password.value='';}
  if(!result?.access_token)throw new Error('missing session');
  const id=result.user?.id;
  if(!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(id||''))throw new Error('missing account id');
  const who=await request('/rest/v1/profiles?id=eq.'+id+'&select=username,nickname,role&limit=1',{token:result.access_token});
  if(who?.length!==1)throw new Error('missing profile');
  if(!who[0].username&&who[0].nickname==='新用户'){provisional=result.access_token;provisionalRefresh=result.refresh_token;panel('profile-card');note('请先完成账号资料。');return;}
  await openCloudSession(result.access_token,result.refresh_token);await restoreAccount();returnAfterLogin();
},loginMode==='username'?'登录没成功，请检查账号 ID 和密码，或切换邮箱登录。':'登录没成功，请检查邮箱及密码，或稍后再试。');};
$('show').onclick=()=>{const next=login.elements.password.type==='password';login.elements.password.type=next?'text':'password';$('show').setAttribute('aria-pressed',String(next));$('show').textContent=next?'隐藏':'显示';};
form.onsubmit=e=>{e.preventDefault();task(async()=>{
  if(!session)return;const vals=new FormData(form);
  const subject=String(vals.get('subject')).trim(),body=String(vals.get('body')).trim();
  if(!subject||!body){note('请填写标题和内容。');return;}
  await sessionCall('feedback_create',{category:vals.get('category'),subject,body});
  form.reset();note('已提交，这条反馈不会公开。');
  try{await loadFeedback();}catch{note('已提交，但列表刷新失败。请点刷新，不要重复提交。');}
},'未确认提交成功。请先刷新列表，确认是否已提交。');};
$('refresh').onclick=()=>task(loadFeedback,'暂时无法刷新，请稍后再试。');
$('staff-feedback-refresh').onclick=$('refresh').onclick;
$('logout').onclick=()=>task(async()=>{
  const response=await fetch('/api/cloud-session',{method:'DELETE',cache:'no-store',signal:AbortSignal.timeout(12000)});
  if(response.status!==204&&response.status!==503)throw Error('logout failed');
  try{for(const key of Object.keys(localStorage))if(key.startsWith('bowen:travel:v1:'))localStorage.removeItem(key);localStorage.setItem('bowen:travel:logout',String(Date.now()));}catch{}
  showLogin();note(response.ok?'已退出登录。':'本机已退出，服务器端退出未确认。');
},'退出失败，请稍后再试。');

function panel(id){
  currentPanel=id;
  for(const x of ['login-card',...authPanels])$(x).hidden=x!==id;
  $(id).querySelector('h1')?.scrollIntoView({block:'nearest'});
}
for(const b of document.querySelectorAll('[data-panel]'))b.onclick=()=>{if(busy)return;note('');if(b.dataset.panel==='login-card')showLogin();else panel(b.dataset.panel);};
function passwordLengthValid(p){return new TextEncoder().encode(p).length<=64;}
const signupPicture=$('signup-captcha-dialog'), pictureForm=$('signup-picture-form');
const pictureCode=$('signup-picture-code'), pictureMessage=$('signup-picture-status');
let pictureId=null, pictureBusy=false;
function pictureButtons() {
  $('signup-picture-ok').disabled=pictureBusy||!pictureId;
  $('signup-picture-reload').disabled=pictureBusy;
}
async function pictureRequest(body) {
  const r=await fetch('/api/account-config',{method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify(body),cache:'no-store',signal:AbortSignal.timeout(10000)});
  const j=await r.json().catch(()=>null);
  if(!r.ok||!j){const e=new Error(j?.error||'暂时无法载入图形验证。');e.http=r.status;throw e;}
  return j;
}
async function reloadPicture(focus=true) {
  pictureBusy=true;pictureId=null;pictureButtons();
  pictureCode.value=''; $('signup-picture-fields').hidden=true;$('signup-picture').removeAttribute('src');
  pictureMessage.textContent='正在加载图片…';
  try {
    const data=await pictureRequest({action:'challenge'});
    if(!signupPicture.open)return;
    if(typeof data.id!=='string'||!/^data:image\/svg\+xml;base64,[A-Za-z0-9+/]+=*$/.test(data.image||''))throw new Error('图片暂时无法显示。');
    $('signup-picture').src=data.image; $('signup-picture-fields').hidden=false;pictureId=data.id;
    pictureMessage.textContent='';
    if(focus)pictureCode.focus();
  }catch(e){pictureMessage.textContent=e.message||'图片暂时无法显示，请点「换一张」。';}
  finally{pictureBusy=false;pictureButtons();}
}
async function sendSignup(form,ticket) {
  const email=form.elements.email.value.trim().toLowerCase(),password=form.elements.password.value;
  const username=form.elements.username.value.trim(),nickname=form.elements.nickname.value.trim();
  try{await request('/auth/v1/signup',{method:'POST',body:{email,password,...(ticket?{data:{bowen_signup_ticket:ticket}}:{})}});}
  finally{form.elements.password.value='';}
  pending={email,type:'email',username,nickname,requestedAt:Date.now()};prepareVerify();
}
$('signup').onsubmit=e=>{
  e.preventDefault(); if(busy||pictureBusy||signupPicture.open)return;
  const form=e.currentTarget;
  if(!form.elements.nickname.value.trim()){note('请填写昵称。');return;}
  if(!passwordLengthValid(form.elements.password.value)){note('密码过长，请使用 12 至 64 个英文字母、数字或符号。');return;}
  task(async()=>{
    const cfg=await getAccountConfig();
    if(cfg.signupImageCaptcha!==true){await sendSignup(form);return;}
    signupPicture.showModal(); await reloadPicture();
  },'暂时无法继续注册，请稍后重试。');
};
$('signup-picture-reload').onclick=()=>{if(!pictureBusy)reloadPicture();};
$('signup-picture-cancel').onclick=()=>{if(!busy&&!pictureBusy)signupPicture.close();};
signupPicture.addEventListener('cancel',e=>{if(busy||pictureBusy)e.preventDefault();});
signupPicture.addEventListener('close',()=>{pictureId=null;pictureCode.value='';$('signup-picture-fields').hidden=true;pictureButtons();});
pictureForm.onsubmit=async e=>{
  e.preventDefault();
  if(busy||pictureBusy||!pictureId)return;
  const form=$('signup'),code=pictureCode.value,id=pictureId;
  if(!/^[0-9]{6}$/.test(code))return;
  pictureBusy=true;pictureButtons();pictureMessage.textContent='正在验证…';
  let ticket;
  try {
    const params=new URLSearchParams(location.search);
    const travel=params.get('return')==='travel-share'?/^#share=([A-Za-z0-9_-]{32})$/.exec(location.hash)?.[1]:null;
    const generic=referralToken();
    const referral=travel?{type:'travel',token:travel}:generic?{type:'generic',token:generic}:null;
    ticket=(await pictureRequest({action:'verify',id,code,...(referral?{referral}:{})})).ticket;
    if(typeof ticket!=='string'||!/^[a-f0-9]{64}$/.test(ticket))throw new Error('图形验证未完成，请重试。');
  }catch(e){
    const message=e.message||'图形验证未完成，请重试。';
    await reloadPicture();
    if(pictureId)pictureMessage.textContent=message;
    return;
  }
  signupPicture.close();pictureBusy=false;
  task(()=>sendSignup(form,ticket),'未能发送邮箱验证码。请确认邮箱有效，或稍后重试。');
};
$('recover').onsubmit=e=>{e.preventDefault();task(async()=>{
  const email=$('recover').elements.email.value.trim().toLowerCase();
  await request('/auth/v1/recover',{method:'POST',body:{email}});
  pending={email,type:'recovery',requestedAt:Date.now()};prepareVerify();
},'暂时无法请求重置验证码，请稍后重试。');};
function prepareVerify(){
  $('verify').reset();
  $('verify-email').textContent='如果邮箱符合条件，请到 '+pending.email+' 查收验证码。';
  panel('verify-card');note('请查收邮箱。也可以看看垃圾邮件。');
}
$('resend-code').onclick=()=>task(async()=>{
  if(!pending||currentPanel!=='verify-card')return;
  if(Date.now()-pending.requestedAt<60000){note('请等 60 秒再重发。');return;}
  pending.requestedAt=Date.now();
  await request(pending.type==='recovery'?'/auth/v1/recover':'/auth/v1/resend',{method:'POST',body:pending.type==='recovery'?{email:pending.email}:{email:pending.email,type:'signup'}});
  prepareVerify();
},'暂时不能重发验证码，请稍后重试。');
$('verify').onsubmit=e=>{e.preventDefault();task(async()=>{
  if(!pending)return;
  const code=$('verify').elements.code.value.trim();
  const verified=await request('/auth/v1/verify',{method:'POST',body:{email:pending.email,token:code,type:pending.type}});
  if(!verified?.access_token)throw new Error('missing verification session');
  provisional=verified.access_token;provisionalRefresh=verified.refresh_token;$('verify').reset();
  if(pending.type==='recovery'){panel('password-card');note('验证通过，可以设置新密码。');return;}
  $('new-profile').elements.username.value=pending.username;
  $('new-profile').elements.nickname.value=pending.nickname;
  panel('profile-card');note('邮箱验证通过。');
  await saveNewProfile();
},'验证码不正确、已过期或无法验证，请检查或重发。');};
async function saveNewProfile(){
  if(!provisional){showLogin();note('请重新登录后填写资料。');return;}
  const nickname=$('new-profile').elements.nickname.value.trim(),username=$('new-profile').elements.username.value.trim();
  if(!nickname||!/^[a-z0-9_]{3,32}$/.test(username)){note('请检查账号名和昵称。');return;}
  let updated;try{
    const user=await request('/auth/v1/user',{token:provisional});
    if(!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(user?.id||''))throw new Error('missing user id');
    const query=new URLSearchParams({id:'eq.'+user.id,select:'username,nickname,role'});
    updated=await request('/rest/v1/profiles?'+query,{method:'PATCH',token:provisional,body:{username,nickname},headers:{Prefer:'return=representation'}});
  }
  catch(e){if(e.http===409){note('这个账号名已有人使用，请换一个。');return;}note('邮箱已验证，但资料未保存。请稍后重试。');return;}
  if(updated?.length!==1){note('资料未保存，请重新登录后再试。');return;}
  try{await openCloudSession(provisional,provisionalRefresh);await restoreAccount();provisional=null;provisionalRefresh=null;pending=null;note('注册完成，已登录网站。');
  if(referralToken())void sessionCall('referral_registration_status').then(receipt=>{
    if(receipt?.status==='awarded'&&receipt.coins===5){note('注册完成，你已获得 5 潼币邀请奖励。');void loadAccount().catch(()=>{});}
  }).catch(()=>{});
  returnAfterLogin();}catch{showLogin();note('账号已建立，请重新登录。');}
}
$('new-profile').onsubmit=e=>{e.preventDefault();task(saveNewProfile,'资料暂时无法保存。');};
$('new-password').onsubmit=e=>{e.preventDefault();task(async()=>{
  if(!provisional||pending?.type!=='recovery'){showLogin();return;}
  const p=$('new-password').elements.password.value;
  if(!passwordLengthValid(p)){note('密码过长，请使用 12 至 64 个英文字母、数字或符号。');return;}
  try{await request('/auth/v1/user',{method:'PUT',token:provisional,body:{password:p}});}finally{$('new-password').elements.password.value='';}
  const token=provisional;showLogin();
  try{await request('/auth/v1/logout?scope=global',{method:'POST',token});}catch{note('密码已更改，但其他会话是否退出尚未确认。');return;}
  note('密码已更改，请用新密码重新登录。');
},'暂时没能重置密码，请检查后重试。');};


const roleNames={owner:'站长',admin:'管理员',user:'用户'};
const isStaff=()=>['admin','owner'].includes(profile?.role);
const coins=n=>(Number(n)/100).toLocaleString('zh-CN',{maximumFractionDigits:2});
const labels={daily_checkin:'每日签到',welcome:'注册赠送',owner_set:'站长调整',cloud_asr:'云端语音识别',cloud_translation:'云端翻译',refund:'用量退回',calendar_sync:'日历备忘云同步',pdf_word:'PDF 转 Word',travel_generation:'一键生成行程'};
const rpc=(name,body={})=>sessionCall(name,body);
function elem(tag,text){const n=document.createElement(tag);if(text!==undefined)n.textContent=text;return n;}
async function openCloudSession(token,refresh){
  if(typeof refresh!=='string'||!refresh)throw Error('missing session refresh credential');
  const r=await fetch('/api/cloud-session',{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify({refresh_token:refresh}),cache:'no-store',signal:AbortSignal.timeout(18000)});
  if(!r.ok)throw new Error('cookie session unavailable');
}
async function checkinAward(active){
  try{
    const a=await sessionCall('bowen_daily_checkin',{},3500);
    if(active!==session || a?.status!=='claimed' || typeof a.day!=='string' || !/^20\d{2}-\d{2}-\d{2}$/.test(a.day) ||
      !Number.isSafeInteger(a.streak) || a.streak<1 || a.base_cents!==(a.streak<7?5:100) ||
      ![0,1000].includes(a.bonus_cents) || Boolean(a.bonus_cents && a.streak!==30) || a.award_cents!==a.base_cents+a.bonus_cents)
      return;
    const dialog=elem('dialog');
    dialog.className='daily-checkin-award';
    dialog.setAttribute('aria-label','今日签到成功');
    const mark=elem('span','✓');
    mark.className='daily-checkin-mark';
    mark.setAttribute('aria-hidden','true');
    const done=elem('button','知道了');
    done.type='button';done.className='primary';
    dialog.append(mark,elem('h2','今日签到成功'),elem('p','+'+coins(a.award_cents)+' 潼币 · 连续 '+a.streak+' 天'+(a.bonus_cents?' · 含额外 '+coins(a.bonus_cents)+' 潼币':'')),done);
    document.body.append(dialog);
    try{
      await new Promise(resolve=>{
        dialog.addEventListener('close',resolve,{once:true});
        done.onclick=()=>dialog.close();
        dialog.showModal();
      });
    }finally{dialog.remove();}
    if(active===session)void loadAccount().catch(()=>{});
  }catch{/* The feature must not interfere with login or account restoration. */}
}
async function restoreAccount(){
  const account=await rpc('bowen_account');
  if(!account?.username)throw Error('account unavailable');
  profile={nickname:account.nickname,role:account.role};session={};
  await loadAccount(account);showAccount();
  const accountSession=session;await checkinAward(accountSession);
  void loadFeedback().catch(()=>{if(session)note('账号已打开，反馈暂时没加载出来。');});
}
async function loadAccount(current){
  const a=current??await rpc('bowen_account');if(!a)throw new Error('account unavailable');
  showProfileAvatar({username:a.username,nickname:a.nickname,self:true});
  profile.role=a.role;profile.nickname=a.nickname;$('staff-open').hidden=!isStaff();
  $('greeting').textContent='你好，'+a.nickname+' · '+(roleNames[a.role]||'用户');
  $('nickname-form').elements.nickname.value=a.nickname;
  const identity=$('account-identity');
  const ownerBadge=a.role==='owner'&&a.username==='bowen';
  identity.textContent=a.nickname+(a.username?' · @'+a.username:'')+(ownerBadge?'':' · '+(roleNames[a.role]||'用户'));
  if(ownerBadge){
    const badge=document.createElement('span');
    badge.className='account-site-owner';badge.textContent='站长';
    identity.append(' ',badge);
  }
  $('coin-balance').textContent=walletAccountBalance(a)??'暂无法读取';
  $('coin-history-balance').textContent=walletAccountBalance(a)??'暂无法读取';
  const rewardLabels={referral_verified_visit:'分享访问奖励',travel_share_save:'行程分享保存',referral_share_proof:'分享截图奖励',referral_registration_inviter:'邀请注册奖励',referral_registration_new:'受邀注册奖励'};
  $('membership-state').textContent=a.permanent_member?'永久会员':a.member?'会员':'普通用户';
  const history=$('coin-history');history.replaceChildren();
  for(const h of walletHistoryRows(a))history.append(elem('li',(rewardLabels[h.kind]||labels[h.kind]||'潼币变动')+' · '+h.amount+' 潼币 · '+new Date(h.created_at).toLocaleDateString('zh-CN')));
  if(!history.children.length)history.append(elem('li','暂无记录。'));
}
const staffDialog=$('staff-user-dialog');
const staffDetails=$('staff-user-settings'), staffSummary=$('staff-user-summary'), staffStatus=$('staff-user-status');
let staffRequest=0,staffSelection=null,staffSaving=false;
const staffDeltaRequests=new Map(),staffMembershipRequests=new Map();
function closeStaffDialog(){
  staffSelection=null;staffDetails.replaceChildren();staffSummary.textContent='';staffStatus.textContent='';
  if(staffDialog.open)staffDialog.close();
}
$('staff-user-close').onclick=()=>{if(!staffSaving)closeStaffDialog();};
staffDialog.addEventListener('cancel',e=>{e.preventDefault();if(!staffSaving)closeStaffDialog();});
function displayStaff(open){
  if(!open){++staffRequest;closeStaffDialog();}
  $('account-home').hidden=open;$('staff-home').hidden=!open;
}
const roleName=u=>roleNames[u.role]||'用户';
const accountName=u=>u.nickname+(u.username?' · @'+u.username:'');
function staffPermissionRow(label,value){
  const row=elem('div');row.className='staff-permission';row.append(elem('strong',label),elem('span',value));return row;
}
async function saveStaffSetting(u,action,args,message){
  if(staffSaving||!isStaff()||staffSelection!==u.id)return;
  staffSaving=true;const active=session;staffStatus.textContent='正在保存…';
  const controls=[...staffDetails.querySelectorAll('input,select,button'),$('staff-user-close')].filter(c=>!c.disabled);
  for(const c of controls)c.disabled=true;
  try{
    const result=await rpc(action,args);
    if(active!==session)return;
    if(action!=='bowen_owner_set_role'&&!['saved','adjusted','replayed','deleted'].includes(result?.status)){
      staffStatus.textContent=({
        insufficient:'余额不足，未扣潼币。', limit:'超出余额上限，未调整。',
        linked_records:'此账号关联了资料或共享记录，未删除。', financial_records:'此账号有潼币或交易记录，未删除。',
        confirmation_required:'输入的账号 ID 不匹配，未执行。', protected:'该账号不允许执行此项操作。',
        unverified:'此账号尚无可调整的潼币账户。', email_protected:'此账号没有可编辑的备注邮箱。', email_taken:'该注册邮箱已被其他账号使用。', unchanged:'注册邮箱没有变化。',
        not_found:'此账号已不在列表中，请刷新。', conflict:'数据已变化，请刷新后再操作。',
        invalid:'请检查输入后重试。'
      })[result?.status]||'未确认操作成功，请先刷新检查。';
      return;
    }
    if(action==='bowen_owner_credit_delta'){
      const {p_request,...request}=args;staffDeltaRequests.delete(JSON.stringify(request));
    }
    if(action==='bowen_owner_set_membership'){
      const {p_request,...request}=args;staffMembershipRequests.delete(JSON.stringify(request));
    }
    if(result?.status==='replayed'&&action==='bowen_owner_credit_delta')message='该笔潼币已调整，没有重复记账。';
    if(active!==session)return;
    closeStaffDialog();
    try{await staffList();note(message);}
    catch{note('设置已保存，账号列表暂时没有刷新。');}
  }catch(e){
    if(e.http===401){showLogin();note('登录已过期，请重新登录。');}
    else if(e.http===403){closeStaffDialog();note('当前账号没有权限改这项设置。');}
    else staffStatus.textContent=action==='bowen_owner_set_membership'?'暂未确认保存结果。可先刷新会员资格，或重试同一项更改。':'暂未确认操作结果。请先刷新查看；重试同一笔潼币调整不会重复记账。';
  }finally{staffSaving=false;for(const c of controls)c.disabled=false;}
}
function staffMembershipSection(u){
  const section=elem('section');section.className='staff-edit-section';
  const status=elem('p','正在读取会员资格…');status.setAttribute('role','status');
  section.append(elem('h3','会员资格'),status);
  const active=session;
  rpc('bowen_owner_membership_status',{p_user:u.id}).then(result=>{
    if(active!==session||profile?.role!=='owner'||!section.isConnected||staffSelection!==u.id)return;
    if(result?.status!=='ok'||!['none','dated','permanent'].includes(result.mode))throw Error();
    const form=elem('form'),modeLabel=elem('label','会员类型'),dateLabel=elem('label','有效至（北京时间，含当天）');
    const select=elem('select'),date=elem('input'),save=elem('button','保存会员资格');
    const names={none:'非会员',dated:'限期会员',permanent:'永久会员'};
    for(const [mode,label] of Object.entries(names)){
      const option=elem('option',label);option.value=mode;select.append(option);
    }
    date.type='date';date.max='9999-12-30';
    date.min=new Intl.DateTimeFormat('sv-SE',{timeZone:'Asia/Shanghai',year:'numeric',month:'2-digit',day:'2-digit'}).format();
    select.value=result.mode;date.value=result.valid_through||'';save.type='submit';
    modeLabel.append(select);dateLabel.append(date);form.append(modeLabel,dateLabel,save);
    status.textContent='当前：'+names[result.mode]+(result.mode==='dated'?' · '+result.valid_through:'');
    function toggleDate(){
      const dated=select.value==='dated';dateLabel.hidden=!dated;date.required=dated;date.disabled=!dated;
    }
    select.addEventListener('change',toggleDate);toggleDate();
    form.addEventListener('submit',e=>{
      e.preventDefault();if(staffSaving||profile?.role!=='owner'||!form.reportValidity())return;
      const mode=select.value,through=mode==='dated'?date.value:null;
      if(mode===result.mode&&through===(result.valid_through??null)){staffStatus.textContent='会员资格没有变化。';return;}
      if(!confirm('确定将 '+accountName(u)+' 的会员资格设为'+names[mode]+(through?'（有效至 '+through+'，含当天）':'')+'？'))return;
      const data={p_user:u.id,p_mode:mode,p_valid_through:through},key=JSON.stringify(data);
      const p_request=staffMembershipRequests.get(key)||crypto.randomUUID();staffMembershipRequests.set(key,p_request);
      void saveStaffSetting(u,'bowen_owner_set_membership',{...data,p_request},'会员资格已更新。');
    });
    section.append(form);
  }).catch(()=>{if(active===session&&section.isConnected)status.textContent='暂时无法读取会员资格。请关闭后重试。';});
  return section;
}
function openStaffAccount(u){
  if(!isStaff()||$('staff-home').hidden||staffSaving)return;
  staffSelection=u.id;staffStatus.textContent='';
  staffSummary.textContent=accountName(u);
  const owner=profile.role==='owner';
  staffDetails.replaceChildren(staffPermissionRow('账号角色',roleName(u)),
    staffPermissionRow('云端聊天同步','由账号本人设置'));
  if(owner&&u.role!=='owner'){
    const change=elem('button',u.role==='admin'?'降为普通用户':'设为管理员');change.type='button';
    change.onclick=()=>{
      if(!confirm('确定将 '+accountName(u)+(u.role==='admin'?' 降为普通用户？':' 设为管理员？')))return;
      void saveStaffSetting(u,'bowen_owner_set_role',{p_user:u.id,p_role:u.role==='admin'?'user':'admin'},'角色已更新。');
    };
    const row=staffPermissionRow('角色管理','');row.lastElementChild.replaceWith(change);staffDetails.append(row);
  }
  if(owner){
    staffDetails.append(staffMembershipSection(u));
    const profileBox=elem('section');profileBox.className='staff-edit-section';
    profileBox.append(elem('h3','账号资料'));
    const form=elem('form'),name=elem('input'),nameLabel=elem('label','昵称'),save=elem('button','保存资料');
    name.required=true;name.maxLength=40;name.value=u.nickname;nameLabel.append(name);save.type='submit';save.disabled=true;
    form.append(nameLabel,save);profileBox.append(form);staffDetails.append(profileBox);
    const active=session;
    let contact=null;
    rpc('bowen_owner_account_details',{p_user:u.id}).then(details=>{
      if(active!==session||staffSelection!==u.id||!form.isConnected||details?.status!=='ok')return;
      if(details.managed){
        const label=elem('label','联系邮箱（可选，不用于登录或找回密码）');
        contact=elem('input');contact.type='email';contact.maxLength=254;contact.value=details.contact_email||'';label.append(contact);
        save.before(label);
      }
      save.disabled=false;
      const emailBox=elem('section');emailBox.className='staff-edit-section';
      emailBox.append(elem('h3','注册邮箱'),staffPermissionRow('当前邮箱',details.registration_email||'未设置真实注册邮箱'));
      if(details.registration_email)emailBox.append(staffPermissionRow('邮箱验证',details.registration_email_confirmed?'已确认':'尚未确认'));
      if(details.registration_email_change_allowed){
        const changeForm=elem('form'),emailLabel=elem('label','新注册邮箱'),email=elem('input'),idLabel=elem('label','输入账号 ID 确认'),id=elem('input'),changeButton=elem('button','更改注册邮箱');
        email.type='email';email.required=true;email.maxLength=254;email.autocomplete='off';emailLabel.append(email);
        const target=u.username||u.id;id.required=true;id.autocomplete='off';idLabel.append(id);changeButton.type='submit';
        changeForm.append(elem('p','此操作会立即更改登录及密码找回邮箱。请先确认新邮箱属于账号本人；不会更改账号 ID、密码、会员或聊天记录。'),emailLabel,idLabel,changeButton);
        emailBox.append(changeForm);changeForm.onsubmit=e=>{
          e.preventDefault();
          if(staffSaving||!changeForm.reportValidity()||id.value.trim()!==target){staffStatus.textContent='请填写新邮箱并输入正确的账号 ID。';return;}
          const next=email.value.trim().toLowerCase();
          if(next===(details.registration_email||'').toLowerCase()){staffStatus.textContent='注册邮箱没有变化。';return;}
          if(!confirm('确认已核实新邮箱归属，并将 '+accountName(u)+' 的注册邮箱更改为 '+next+'？更改后原邮箱将不能用于该账号登录或找回密码。'))return;
          void saveStaffSetting(u,'owner_change_registration_email',{p_user:u.id,p_expected:details.registration_email??null,p_email:next,p_confirm:target},'注册邮箱已更改。');
        };
      }else emailBox.append(elem('p','此账号不支持站长直接更改注册邮箱。'));
      profileBox.append(emailBox);
      if(details.password_reset_allowed){
        const box=elem('details'),summary=elem('summary','重设密码'),reset=elem('form');
        const label=elem('label','新密码（至少 12 字符）'),pw=elem('input'),button=elem('button','重设密码');
        pw.type='password';pw.minLength=12;pw.maxLength=64;pw.autocomplete='new-password';pw.required=true;
        button.type='submit';label.append(pw);reset.append(label,button);box.append(summary,reset);profileBox.append(box);
        reset.onsubmit=e=>{
          e.preventDefault();
          if(staffSaving||!reset.reportValidity()||!passwordLengthValid(pw.value)||!confirm('确定重设 '+accountName(u)+' 的密码？'))return;
          const password=pw.value;pw.value='';
          void saveStaffSetting(u,'owner_reset_password',{p_user:u.id,password},'密码已重设，请私下交付新密码。');
        };
      }
    }).catch(()=>{if(active===session&&form.isConnected)profileBox.append(elem('p','账号资料暂时无法载入，请重新打开。'));});
    form.onsubmit=e=>{
      e.preventDefault();if(save.disabled||!form.reportValidity()||!name.value.trim())return;
      void saveStaffSetting(u,'bowen_owner_edit_account',{p_user:u.id,p_nickname:name.value.trim(),p_email:contact?.value.trim()??null},'账号资料已更新。');
    };
  }
  if(owner&&Number.isSafeInteger(u.balance_cents)){
    const section=elem('section');section.className='staff-edit-section';
    section.append(elem('h3','潼币调整'),staffPermissionRow('当前余额',coins(u.balance_cents)+' 潼币'));
    const form=elem('form'),aLabel=elem('label','操作'),bLabel=elem('label','调整数量（潼币）'),rLabel=elem('label','调整原因');
    const direction=elem('select'),amount=elem('input'),reason=elem('input'),submit=elem('button','确认调整');
    for(const [id,label] of [['add','增加'],['subtract','减少']]){
      const option=elem('option',label);option.value=id;direction.append(option);
    }
    amount.type='text';amount.inputMode='decimal';amount.required=true;amount.maxLength=14;amount.placeholder='例如 5 或 0.50';
    reason.required=true;reason.maxLength=120;submit.type='submit';
    aLabel.append(direction);bLabel.append(amount);rLabel.append(reason);form.append(aLabel,bLabel,rLabel,submit);
    // Keep the exact operation ID even after closing and reopening the dialog on an ambiguous response.
    form.onsubmit=e=>{
      e.preventDefault();if(!form.reportValidity()||!reason.value.trim()||staffSaving)return;
      const match=/^(\d{1,11})(?:\.(\d{1,2}))?$/.exec(amount.value.trim());
      const cents=match?Number(match[1])*100+Number((match[2]??'').padEnd(2,'0')):0;
      if(!cents||cents>1e12){staffStatus.textContent='请输入大于 0、最多两位小数的数量。';return;}
      const p_delta=direction.value==='add'?cents:-cents,p_reason=reason.value.trim();
      if(!confirm('确定为 '+accountName(u)+(p_delta>0?' 增加 ':' 减少 ')+coins(cents)+' 潼币？'))return;
      const data={p_user:u.id,p_delta,p_reason};
      const key=JSON.stringify(data),p_request=staffDeltaRequests.get(key)||crypto.randomUUID();
      staffDeltaRequests.set(key,p_request);
      void saveStaffSetting(u,'bowen_owner_credit_delta',{...data,p_request},'潼币已调整。');
    };
    section.append(form);staffDetails.append(section);
  }
  if(owner&&u.role!=='owner'){
    const section=elem('details'),summary=elem('summary','删除账号'),form=elem('form');
    section.className='staff-edit-section staff-danger';
    const target=u.username||u.id;
    const label=elem('label','输入 '+target+' 确认'),field=elem('input'),remove=elem('button','永久删除账号');
    field.required=true;field.autocomplete='off';remove.type='submit';remove.disabled=true;
    field.oninput=()=>{remove.disabled=field.value.trim()!==target;};
    label.append(field);form.append(elem('p','无法撤销。有关联资料或交易记录的账号不会直接删除。'),label,remove);
    section.append(summary,form);staffDetails.append(section);
    form.onsubmit=e=>{
      e.preventDefault();if(staffSaving||field.value.trim()!==target||!confirm('永久删除 '+accountName(u)+'？此操作无法撤销。'))return;
      void saveStaffSetting(u,'bowen_owner_delete_account',{p_user:u.id,p_confirm:target},'账号已删除。');
    };
  }
  if(!owner)staffDetails.append(elem('p','当前管理权限仅可查看此账号，不可修改角色、余额或同步设置。'));
  if(!staffDialog.open)staffDialog.showModal();
}
$('staff-create').onclick=()=>{
  if(profile?.role!=='owner'||!isStaff()||staffSaving||$('staff-home').hidden)return;
  staffSummary.textContent='新建账号';
  staffStatus.textContent='';
  const creation=elem('form'),hint=elem('p','新账号用账号 ID 和初始密码登录。邮箱只作备注，不发邮件，也不能用来找回密码。');
  const field=(title,key,type,limit,required)=>{
    const label=elem('label',title),input=elem('input');
    input.name=key;input.type=type;input.maxLength=limit;input.required=required;
    label.append(input);creation.append(label);return input;
  };
  creation.append(hint);
  const username=field('账号 ID','username','text',32,true);username.pattern='[a-z0-9_]{3,32}';username.autocapitalize='none';username.autocomplete='off';
  username.placeholder='3–32 位小写字母、数字或下划线';
  const nickname=field('昵称','nickname','text',40,true);
  const password=field('初始密码（至少 12 字符）','password','password',64,true);password.minLength=12;password.autocomplete='new-password';
  const contact=field('邮箱（可选）','contact_email','email',254,false);contact.autocomplete='off';
  const button=elem('button','创建账号');button.type='submit';button.className='primary';creation.append(button);
  staffDetails.replaceChildren(creation);if(!staffDialog.open)staffDialog.showModal();
  creation.onsubmit=async e=>{
    e.preventDefault();
    if(staffSaving||profile?.role!=='owner'||!creation.reportValidity()||!nickname.value.trim()||!passwordLengthValid(password.value))return;
    const active=session, id=username.value, args={username:id,nickname:nickname.value.trim(),password:password.value,contact_email:contact.value.trim()};
    password.value='';staffSaving=true;$('staff-user-close').disabled=true;button.disabled=true;staffStatus.textContent='正在创建…';
    try{
      const result=await sessionCall('owner_create_account',args);
      if(active!==session)return;
      if(result?.status!=='created'||result.username!==id)throw Error('create not acknowledged');
      closeStaffDialog();
      try{await staffList();note('账号 @'+id+' 已创建。请私下交付其登录信息。');}
      catch{note('账号 @'+id+' 已创建，账号列表暂未刷新。');}
    }catch(e){
      if(active!==session)return;
      if(e.http===401){showLogin();note('登录已过期，请重新登录。');}
      else if(e.http===403)staffStatus.textContent='只有站长可以创建账号。';
      else if(e.code==='username_taken')staffStatus.textContent='该账号 ID 已被使用，换一个试试。';
      else if(e.code==='weak_password')staffStatus.textContent='密码不符合账号服务安全要求，请更换更强的密码。';
      else if(e.code==='creation_authorization_failed'||e.code==='ticket_unavailable')staffStatus.textContent='站长创建授权暂时失败，请稍后重试。';
      else if(e.code==='unable_to_create')staffStatus.textContent='账号服务未能创建，请稍后重试；不代表账号 ID 重复。';
      else if(e.http===409)staffStatus.textContent='账号创建冲突，请先搜索该 ID。';
      else staffStatus.textContent='未确认创建成功，请先在列表中搜索该账号 ID。';
    }finally{staffSaving=false;$('staff-user-close').disabled=false;button.disabled=false;}
  };
};
async function staffList(){
  if(!isStaff())throw Error('staff access only');
  const search=$('staff-search').elements.search.value.trim(), active=session, ticket=++staffRequest;
  const data=await rpc('bowen_staff_accounts',{p_search:search});
  if(ticket!==staffRequest||active!==session||!isStaff())return;
  const list=$('staff-users');list.replaceChildren();
  $('staff-scope').textContent=profile.role==='owner'?'点账号右侧的「管理」，可编辑资料、调整角色、会员资格和潼币，或删除账号。':'点账号右侧的「管理」查看普通账号权限。反馈入口仍在下方。';
  $('staff-title').textContent=profile.role==='owner'?'站长后台':'管理后台';
  $('staff-create').hidden=profile.role!=='owner';
  for(const u of Array.isArray(data)?data:[]){
    const article=elem('article');article.className='staff-row';article.setAttribute('role','listitem');
    const label=elem('div');label.className='staff-identity';
    label.append(elem('strong',accountName(u)),elem('small',roleName(u)));
    const manage=elem('button','管理');manage.type='button';
    manage.setAttribute('aria-label','管理 '+accountName(u));manage.setAttribute('aria-haspopup','dialog');
    manage.onclick=()=>openStaffAccount(u);
    article.append(label,manage);list.append(article);
  }
  if(!list.children.length)list.append(elem('p','没有匹配的账号。'));
}
$('nickname-form').onsubmit=e=>{e.preventDefault();task(async()=>{
  const nickname=$('nickname-form').elements.nickname.value.trim();
  if(!nickname||Array.from(nickname).length>40){note('请填写 1–40 个字符的昵称。');return;}
  if(nickname===profile?.nickname){note('昵称没有变化。');return;}
  const saved=await sessionCall('nickname_save',{nickname});if(typeof saved!=='string'||!saved)throw Error('nickname not updated');
  await loadAccount();note('昵称已保存。');
},'昵称未能保存，请稍后再试。');};
$('account-refresh').onclick=()=>task(loadAccount,'个人主页暂时无法刷新。');
$('staff-open').onclick=()=>task(async()=>{await staffList();displayStaff(true);},'管理后台暂时无法打开。');
$('staff-close').onclick=()=>task(async()=>{displayStaff(false);await loadAccount();},'个人主页暂时无法刷新。');
$('staff-search').onsubmit=e=>{e.preventDefault();task(staffList,'账号列表暂时无法载入。');};

const openReferralWallet=initReferralWallet(loadAccount);
let launchReferralWallet=new URLSearchParams(location.search).get('view')==='rewards';
const check=$('account-check'),checkText=$('account-check-text'),retry=$('account-check-retry');
let checking=false;
let openSignupOnFirstCheck=new URLSearchParams(location.search).get('view')==='signup';
async function checkSession(){
 if(checking)return;
 checking=true;retry.hidden=true;check.hidden=false;
 checkText.textContent='正在打开个人中心…';
 try{await restoreAccount();if(launchReferralWallet&&profile){launchReferralWallet=false;openReferralWallet();}}
 catch(e){
  if(e.http===401){
   showLogin();
   if(openSignupOnFirstCheck){openSignupOnFirstCheck=false;panel('signup-card');}
  }
  else{checkText.textContent='暂时无法确认登录状态。';retry.hidden=false;}
 }finally{checking=false;}
}
retry.onclick=()=>void checkSession();
for(const id of ['login','signup','recover','verify','new-profile','new-password']){
 const f=$(id);
 for(const input of f.querySelectorAll('input'))enterSubmits(input,()=>{if(!busy)submitForm(f);});
}
window.addEventListener('pagehide',e=>{
 if(e.persisted&&session){
  $('account-home').hidden=true;$('staff-home').hidden=true;$('logout').hidden=true;
  $('feedback-card').hidden=true;$('inbox').hidden=true;$('staff-feedback').hidden=true;
  checkText.textContent='正在打开个人中心…';retry.hidden=true;check.hidden=false;
 }
});
window.addEventListener('pageshow',e=>{if(e.persisted&&session)void checkSession();});
void checkSession();
