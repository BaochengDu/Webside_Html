import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {previewCache,PREVIEW_TTL,freshPreviewStamp} from '../web-preview-cache.mjs';

function fakeDisk(){
 const items=new Map();
 return {get length(){return items.size;},key:i=>[...items.keys()][i],getItem:k=>items.get(k)||null,
  setItem:(k,v)=>items.set(k,v),removeItem:k=>items.delete(k),items};
}
test('48 hours from successful refresh, never from reads or refresh failures',()=>{
 let t=1_000_000;const disk=fakeDisk(),cache=previewCache(disk,()=>t);
 cache.put('rank:sudoku',[1]);
 t+=PREVIEW_TTL-1;assert.deepEqual(cache.get('rank:sudoku'),[1]);
 t++;assert.equal(cache.get('rank:sudoku'),null);assert.equal(disk.items.size,0);
 const secondAt=t;cache.put('rank:sudoku',[2]);t+=47*60*60*1000;
 const start=t;t+=10000;cache.put('rank:sudoku',[3],start);
 t=secondAt+PREVIEW_TTL+1;assert.deepEqual(cache.get('rank:sudoku'),[3]);
 t=start+10000+PREVIEW_TTL;cache.sweep();assert.equal(disk.items.size,0);
});
test('ignore out-of-order success, leave app preferences and unrelated cookies/storage alone',()=>{
 let t=500_000;const disk=fakeDisk(),cache=previewCache(disk,()=>t);
 disk.setItem('bowen.site.theme','dark');
 disk.setItem('bowen-arcade.best','50');
 cache.put('moments:feed:first',{items:[1]},t);
 const early=t+1;t+=3;const latest=t;
 cache.put('moments:feed:first',{items:[2]},latest);
 t+=3;assert.equal(cache.put('moments:feed:first',{items:[0]},early),false);
 assert.deepEqual(cache.get('moments:feed:first'),{items:[2]});
 assert.equal(cache.put('untrusted key with spaces',[]),false);
 t+=PREVIEW_TTL;
 cache.sweep();
 assert.deepEqual([...disk.items.keys()],['bowen.site.theme','bowen-arcade.best']);
 assert.equal(previewCache(null,()=>t).get('album:public'),null);
 assert.equal(previewCache(null,()=>t).put('album:public',[]),false);
});
test('drop only expired/legacy local ASR assets; no sliding on read and no unrelated-cache changes',async()=>{
 let t=500_000;
 const subtitle=new Map([['expired',new Response('model')],['valid',new Response('model',{headers:{'X-TongChat-Cached-At':String(t)}})]]);
 const untouched=new Map([['k',new Response('other')]]);
 const cachesByName=new Map([['local-subtitle-asr-test',subtitle],['unrelated',untouched]]);
 const context={
  Date:{now:()=>t},caches:{keys:async()=>[...cachesByName.keys()],
   open:async name=>{
    const d=cachesByName.get(name);
    return {keys:async()=>[...d.keys()],match:async key=>d.get(key),delete:async key=>d.delete(key)};
   }}
 };
 vm.createContext(context);vm.runInContext(fs.readFileSync(new URL('../model-cache-retention.js',import.meta.url),'utf8'),context);
 await context.tongModelCache.sweep();
 assert.deepEqual([...subtitle.keys()],['valid']);
 t+=PREVIEW_TTL-1;
 assert.equal(context.tongModelCache.valid(subtitle.get('valid')),true);
 assert.equal(freshPreviewStamp(t-PREVIEW_TTL+1,t),true);
 t++;
 assert.equal(freshPreviewStamp(t-PREVIEW_TTL,t),false);
 await context.tongModelCache.sweep();
 assert.equal(subtitle.size,0);assert.equal(untouched.size,1);
});
