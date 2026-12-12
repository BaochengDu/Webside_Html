/* For reusable, downloaded ASR components only. Never clears site/browser caches. */
(() => {
  'use strict';
  const prefix='local-subtitle-asr-', header='X-TongChat-Cached-At', ttl=48*60*60*1000;
  let sweeping=null;
  function valid(response,now=Date.now()){
    const raw=response?.headers?.get(header);
    const stamp=raw&&/^\d{1,16}$/.test(raw)?Number(raw):NaN;
    return response?.ok&&Number.isSafeInteger(stamp)&&stamp<=now&&now-stamp<ttl;
  }
  function sweep(){
    if(!globalThis.caches?.keys)return Promise.resolve();
    if(sweeping)return sweeping;
    sweeping=(async()=>{
      for(const name of (await caches.keys()).filter(name=>name.startsWith(prefix))){
        const store=await caches.open(name);
        for(const key of await store.keys()){
          if(!valid(await store.match(key)))await store.delete(key);
        }
      }
    })().catch(()=>{}).finally(()=>{sweeping=null;});
    return sweeping;
  }
  globalThis.tongModelCache=Object.freeze({header,valid,sweep});
})();
