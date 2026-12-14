const tokenOk=t=>typeof t==='string'&&/^[a-f0-9]{32}$/.test(t);
const $=id=>document.getElementById(id);
export const referralToken=()=>{const t=new URLSearchParams(location.search).get('referral');return tokenOk(t)?t:null};
const rpc=async(action,args={})=>{
 const r=await fetch('/api/cloud-session',{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({action,args}),signal:AbortSignal.timeout(15000)});
 if(!r.ok)throw Error('request');return r.json();
};
export function initReferralWallet(refresh){
 const d=$('coin-reward-dialog'),link=$('reward-link'),copy=$('reward-copy'),file=$('reward-file'),send=$('reward-send'),proof=$('reward-proof'),note=$('reward-note');
 let busy=false;
 const load=async()=>{
  busy=true;link.value='';file.value='';copy.disabled=true;proof.hidden=true;$('reward-registration').hidden=true;$('reward-visit').hidden=true;note.textContent='正在加载…';d.showModal();
  try{
   const x=await rpc('referral_link');const u=new URL(x?.url||'about:blank');
   if(x?.status!=='ok'||u.origin!=='https://duyuetong.com'||u.pathname!=='/referral.html'||!tokenOk(u.searchParams.get('r'))){note.textContent='分享奖励暂未开放。';return;}
   link.value=u.href;copy.disabled=false;proof.hidden=!x.screenshot_enabled||x.screenshot_claimed===true;
   $('reward-registration').hidden=x.registration_enabled!==true;$('reward-visit').hidden=x.visit_enabled!==true;
   note.textContent=x.screenshot_claimed?'已领取本账号的截图奖励。':'';
  }catch{note.textContent='暂时无法加载分享奖励。';}
  finally{busy=false;}
 };
 $('get-coins').onclick=()=>void load();
 $('reward-close').onclick=()=>{if(!busy)d.close();};
 d.addEventListener('cancel',e=>{if(busy)e.preventDefault();});
 d.addEventListener('close',()=>{file.value='';link.value='';});
 copy.onclick=async()=>{if(!link.value)return;try{await navigator.clipboard.writeText(link.value);note.textContent='已复制分享链接。';}catch{link.select();note.textContent='请手动复制选中的链接。';}};
 send.onclick=async()=>{
  const f=file.files?.[0];if(!f||busy||proof.hidden)return;
  if(!['image/png','image/jpeg','image/webp'].includes(f.type)||f.size>700*1024){note.textContent='请选择不超过 700 KiB 的 PNG、JPEG 或 WebP 截图。';return;}
  send.disabled=true;busy=true;note.textContent='正在提交…';
  try{
   const data=await new Promise((resolve,reject)=>{const r=new FileReader();r.onload=()=>resolve(String(r.result).split(',')[1]);r.onerror=reject;r.readAsDataURL(f);});
   const x=await rpc('referral_screenshot',{shared:true,image_b64:data});
   note.textContent=({awarded:'已获得 1 潼币。',already:'本账号已领取。',already_proof:'这张截图已提交过。',invalid:'图片无法读取，请换一张。',disabled:'截图奖励暂未开放。',not_eligible:'当前账号不符合领取条件。'})[x?.status]||'未能确认入账，请稍后重试。';
   if(x?.status==='awarded'||x?.status==='already'){proof.hidden=true;file.value='';await refresh().catch(()=>{});}
  }catch{note.textContent='未能确认入账，请稍后重试。';}
  finally{busy=false;send.disabled=false;}
 };
 return ()=>{if(!d.open)void load();};
}
export async function showReferralInvite(){
 const t=new URLSearchParams(location.search).get('r'),note=$('invite-note'),signup=$('invite-signup');
 if(!tokenOk(t)){note.textContent='这条邀请链接无效。';return;}
 try{
  const x=await rpc('referral_preview',{token:t});
  if(x?.status!=='ok'){note.textContent='这条邀请暂不可用。';return;}
  const active=x.registration_enabled===true;
  note.textContent=active?'首次通过链接注册并验证邮箱后，你得 5 潼币，邀请人得 10 潼币。每个新账号限领一次。':'欢迎加入潼Chat。当前不发放注册邀请奖励。';
  if(x.visit_enabled===true)setupVisit(t);
  signup.href='/account.html?view=signup'+(active?'&referral='+t:'');signup.hidden=false;
 }catch{note.textContent='暂时无法核对邀请。';}
}

function setupVisit(token){
 const area=$('invite-visit'),load=$('visit-load'),form=$('visit-form'),image=$('visit-image'),code=$('visit-code'),submit=$('visit-submit'),note=$('visit-note');
 let id=null,busy=false;
 const captcha=async body=>{
  const r=await fetch('/api/account-config',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body),cache:'no-store',signal:AbortSignal.timeout(10000)});
  const j=await r.json();if(!r.ok)throw Error(j.error||'图形验证暂不可用。');return j;
 };
 area.hidden=false;
 load.onclick=async()=>{
  if(busy)return;busy=true;load.disabled=true;submit.disabled=true;id=null;form.hidden=true;
  try{
   const x=await captcha({action:'challenge'});
   if(!/^[a-f0-9-]{36}$/.test(x?.id)||!/^data:image\/svg\+xml;base64,[A-Za-z0-9+/=]+$/.test(x?.image))throw Error('图形验证暂不可用。');
   id=x.id;image.src=x.image;code.value='';form.hidden=false;code.focus();note.textContent='';load.textContent='换一张';
  }catch(e){note.textContent=e.message;}
  finally{busy=false;load.disabled=false;submit.disabled=!id;}
 };
 form.onsubmit=async e=>{
  e.preventDefault();if(!id||busy||!code.validity.valid)return;
  busy=true;submit.disabled=true;load.disabled=true;note.textContent='正在核对…';
  try{
   const x=await captcha({action:'verify',id,code:code.value});
   if(typeof x.ticket!=='string'||!/^[a-f0-9]{64}$/.test(x.ticket))throw Error('验证未完成。');
   const p=await rpc('referral_visit',{token,ticket:x.ticket});
   const status={awarded:'已确认访问，邀请人收到 1 潼币。',already:'这次访问已记过，不重复发奖。',not_eligible:'这次访问不符合奖励条件。',limited:'这位邀请人今天的访问奖励已领满。',disabled:'访问奖励暂未开放。',capacity:'这次访问暂无法发奖。'};
   if(!Object.hasOwn(status,p?.status))throw Error('未能确认，请换一张验证码重试。');
   note.textContent=status[p.status];form.hidden=true;load.hidden=true;
  }catch(e){note.textContent=e.message;form.hidden=true;}
  finally{id=null;busy=false;load.disabled=false;submit.disabled=true;}
 };
}
