export function onAndroid(){
 const n=navigator;
 return /^android$/i.test(n.userAgentData?.platform||'')||/\bAndroid\b/i.test(n.userAgent||'');
}
export function onMobile(){
 const n=navigator,ua=n.userAgent||'';
 return onAndroid()||n.userAgentData?.mobile===true||/iPhone|iPad|iPod|Windows Phone/i.test(ua)||(/\bMacintosh\b/.test(ua)&&n.maxTouchPoints>1);
}
