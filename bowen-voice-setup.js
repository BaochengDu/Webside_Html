'use strict';
const $=id=>document.getElementById(id);
const endpoint='/api/avatar-voice?setup=1';
const headers={'X-Bowen-Owner-Voice':'1'};
let owner=false,busy=false;
const status=(text)=>$('status').textContent=text;
async function start(){
 try{
  const r=await fetch(endpoint,{headers,cache:'no-store',credentials:'same-origin'});
  const d=await r.json();
  if(!r.ok||d?.owner!==true){$('login').hidden=r.status!==401;status(d?.error||'无法核对账号。');return;}
  owner=true;$('options').hidden=false;
  status(d.ready?'语音包已启用，已登录用户可以收到语音。':'站长身份已核对，等待上传合成语音包。');
 }catch{status('无法连接站点，请稍后刷新。');}
}
$('pack').addEventListener('change',()=>{$('enable').disabled=!owner||busy||!$('pack').files?.length;});
$('enable').addEventListener('click',async()=>{
 if(!owner||busy)return;
 const file=$('pack').files?.[0];if(!file||file.size>270000){status('请选择收到的 JSON 语音包。');return;}
 busy=true;$('enable').disabled=true;status('正在保存并验证语音包…');
 try{
  const r=await fetch(endpoint,{method:'POST',headers:{...headers,'Content-Type':'application/json'},cache:'no-store',credentials:'same-origin',body:await file.text()});
  const d=await r.json();
  if(!r.ok||d?.ready!==true)throw Error(d?.error||'未能启用。');
  status('已启用。已登录用户可以收到分身的合成语音。');
 }catch(e){status(e.message||'保存失败，请重试。');}
 finally{busy=false;$('enable').disabled=false;}
});
void start();
