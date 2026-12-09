const ua=navigator.userAgentData?.platform || '';
if(/^android$/i.test(ua)||/\bAndroid\b/i.test(navigator.userAgent||'')){
  const offer=document.getElementById('android-toolkit-offer');
  if(offer)offer.hidden=false;
}
const toast=document.getElementById('android-download-status');
let clear;
document.addEventListener('click',e=>{
  if(!e.target.closest?.('[data-android-download]')||!toast)return;
  e.target.closest?.('dialog[open]')?.close();
  clearTimeout(clear);toast.hidden=false;
  toast.textContent='已发起下载，可到浏览器的「下载」列表查看。';
  clear=setTimeout(()=>{toast.hidden=true;toast.textContent=''},2000);
});
