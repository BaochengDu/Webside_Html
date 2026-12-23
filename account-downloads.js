function safeRelease(data){
 if(typeof data?.version!=='string'||!/^\d{1,4}\.\d{1,4}\.\d{1,4}$/.test(data.version)||!(/^[\da-f]{64}$/i.test(data?.sha256||'')))return null;
 const rev=data.installerRevision;
 if(rev!==undefined&&(!Number.isInteger(rev)||rev<2||rev>99))return null;
 const file='TongChat-Setup-x64-'+data.version+(rev===undefined?'':'-r'+rev)+'.exe';
 try{
  const u=new URL(data.url,location.origin);
  if(u.protocol!=='https:'||u.username||u.password||u.search||u.hash)return null;
  if((u.origin===location.origin&&u.pathname==='/windows-release/'+file)||
      (u.origin==='https://github.com'&&u.pathname==='/BaochengDu/Webside_Html/releases/download/tongchat-windows-v'+data.version+'/'+file))return u.href;
 }catch{}
 return null;
}

async function release(path){
 const response=await fetch(path,{cache:'no-cache',credentials:'omit',redirect:'error',signal:AbortSignal.timeout(6000)});
 if(!response.ok)throw new Error('release unavailable');
 return response.json();
}
async function updateLinks(){
 const results=await Promise.allSettled([
  release('/windows-release/installer.json').then(data=>{
   const url=safeRelease(data);
   if(url) document.getElementById('account-windows-download').href=url;
  }),
  release('/android-release/tongnew.json').then(data=>{
   const version=data?.versionName;
   if(data?.packageName==='com.duyuetong.tongchat'&&typeof version==='string'&&/^\d{1,4}\.\d{1,4}\.\d{1,4}$/.test(version)&&/^[\da-f]{64}$/i.test(data?.sha256||'')){
    document.getElementById('account-android-download').href='/android-release/TongChatNext-'+version+'.apk';
   }
  })
 ]);
 return results.every(result=>result.status==='fulfilled');
}
void updateLinks();
