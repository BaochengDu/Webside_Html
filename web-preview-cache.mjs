/** 48-hour stale-while-revalidate storage for explicit public previews, not HTTP/auth state. */
export const PREVIEW_TTL = 48 * 60 * 60 * 1000;
const NS = 'tongchat:preview:v1:', MAX_ENTRY = 650_000, MAX_KEYS = 60;
const cap = s => typeof s === 'string' && s.length <= 260 && /^[\w:./?=&%-]+$/.test(s);
function browserStorage(){try{return globalThis.localStorage;}catch{return null;}}
export function previewCache(storage=browserStorage(),clock=Date.now){
 function decode(raw){
  const now=clock(), value=raw&&JSON.parse(raw);
  return value && Number.isSafeInteger(value.at) && Number.isSafeInteger(value.started) &&
   value.started<=value.at && value.at<=now && now-value.at<PREVIEW_TTL && Object.hasOwn(value,'body')?value:null;
 }
 function read(key){
  try{
   const raw=storage?.getItem(key);
   if(!raw)return null;
   let record;
   try{record=raw.length<=MAX_ENTRY&&decode(raw);}catch{}
   if(!record)storage.removeItem(key);
   return record||null;
  }catch{return null;}
 }
 function keys(){
  const out=[];
  try{for(let i=0;i<storage?.length;i++){const key=storage.key(i);if(key?.startsWith(NS))out.push(key);}}catch{}
  return out;
 }
 function sweep(){
  const valid=[];
  for(const key of keys()){const record=read(key);if(record)valid.push([key,record.at]);}
  return valid.sort((a,b)=>b[1]-a[1]);
 }
 function get(key){return cap(key)?read(NS+key)?.body??null:null;}
 function put(key,body,started=clock()){
  if(!cap(key)||!storage)return false;
  try{
   const at=clock(),withPrefix=NS+key;
   if(!Number.isSafeInteger(started)||started>at||(read(withPrefix)?.started??0)>started)return false;
   const raw=JSON.stringify({at,started,body});
   if(raw.length>MAX_ENTRY)return false;
   storage.setItem(withPrefix,raw);
   for(const [old] of sweep().slice(MAX_KEYS))storage.removeItem(old);
   return true;
  }catch{return false;}
 }
 function drop(key){if(cap(key))try{storage?.removeItem(NS+key);}catch{}}
 return {get,put,drop,sweep};
}
export const previews=previewCache();
previews.sweep();
export const freshPreviewStamp=(updatedAt,now=Date.now())=>Number.isSafeInteger(updatedAt)&&updatedAt<=now&&now-updatedAt<PREVIEW_TTL;
const PHOTO_DB='tongchat-web-photos-v1';
let lastSweep=0,pendingSweep=null;
export function sweepChatThumbs({known=false}={}){
 if(!globalThis.indexedDB||!globalThis.IDBKeyRange)return Promise.resolve();
 if(pendingSweep)return pendingSweep;
 const now=Date.now();
 if(lastSweep&&now>=lastSweep&&now-lastSweep<60_000)return Promise.resolve();
 if(!known&&typeof indexedDB.databases!=='function')return Promise.resolve();
 pendingSweep=(async()=>{
  if(!known&&!(await indexedDB.databases()).some(info=>info.name===PHOTO_DB))return;
  lastSweep=now;
  await new Promise(resolve=>{
   const request=indexedDB.open(PHOTO_DB);
   request.onblocked=request.onerror=()=>resolve();
   // Do not initialize storage intended for interactive chat.
   request.onupgradeneeded=()=>request.transaction.abort();
   request.onsuccess=()=>{
    const db=request.result;
    if(!db.objectStoreNames.contains('records')){db.close();resolve();return;}
    try{
     const tx=db.transaction('records','readwrite');
     tx.onabort=tx.oncomplete=()=>{db.close();resolve();};
     const cursor=tx.objectStore('records').openCursor(IDBKeyRange.bound('thumb:','thumb:￿'));
     cursor.onsuccess=()=>{const row=cursor.result;if(row){if(!freshPreviewStamp(row.value?.updatedAt,now))row.delete();row.continue();}};
    }catch{db.close();resolve();}
   };
  });
 })().catch(()=>{}).finally(()=>{pendingSweep=null;});
 return pendingSweep;
}
if(typeof window!=='undefined'){
 const purge=()=>{previews.sweep();void sweepChatThumbs();};
 purge();
 window.addEventListener('pageshow',purge);
 window.addEventListener('focus',purge);
 window.setInterval(purge,60_000);
}
/** These callers deliberately fetch only an already-public first-party projection. */
export async function publicPreview(path,{signal=AbortSignal.timeout(10000)}={}){
 const response=await fetch(path,{cache:'no-store',credentials:'omit',redirect:'error',signal});
 if(!response.ok){const error=new Error('暂时无法更新公开内容。');error.status=response.status;throw error;}
 return response.json();
}
