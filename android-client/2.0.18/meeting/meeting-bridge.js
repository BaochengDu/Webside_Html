(()=>{'use strict';
 const later=new Map();
 const scopes=new Set(['/api/cloud-session','/api/subtitle-baidu','/api/subtitle-translate']);
 let seq=0;
 window.meetingResolved=(seq,status,text)=>{
  const x=later.get(seq);if(!x)return;
  later.delete(seq);if(!status)x.reject(new Error('暂时无法连接'));
  else x.resolve(new Response(text,{status,headers:{'Content-Type':'application/json'}}));
 };
 window.meetingFetch=(url,o)=>new Promise((resolve,reject)=>{
  const target=new URL(url,location.href);
  if(target.origin!==location.origin||!scopes.has(target.pathname)){reject(new Error('API unavailable'));return;}
  if(o.signal?.aborted){reject(new Error('请求超时'));return;}
  let payload=o.body||'';
  if(payload instanceof ArrayBuffer){
   const u=new Uint8Array(payload);let s='';
   for(let i=0;i<u.length;i+=16384)s+=String.fromCharCode(...u.subarray(i,i+16384));
   payload=btoa(s);
  }
  const id=++seq;later.set(id,{resolve,reject});
  o.signal?.addEventListener('abort',()=>{later.delete(id);reject(new Error('请求超时'));},{once:true});
  try{NativeMinutes.request(id,target.pathname+target.search,o.method||'GET',JSON.stringify(o.headers||{}),payload);}
  catch(e){later.delete(id);reject(e);}
 });
})();
