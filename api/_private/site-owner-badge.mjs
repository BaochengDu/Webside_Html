// Profile badge only; never use this display helper as a permission check.
export async function isSiteOwnerProfile(cfg,net,username){
 if(username!=='bowen'||!cfg.serviceKey)return false;
 const headers={apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{})};
 try{
  // The account handle is immutable and the privileged owner role is unique.
  const response=await net(cfg.host+'/rest/v1/profiles?select=username,role&username=eq.bowen&role=eq.owner&limit=1',{
   headers,signal:AbortSignal.timeout(1500),cache:'no-store',redirect:'error'
  });
  if(!response.ok)return false;
  const rows=await response.json();
  return Array.isArray(rows)&&rows.length===1&&rows[0]?.username==='bowen'&&rows[0]?.role==='owner';
 }catch{return false;}
}
