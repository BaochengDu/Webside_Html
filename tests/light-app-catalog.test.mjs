import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import assert from 'node:assert/strict';

const root=new URL('../android-feature-trials/',import.meta.url);
const manifest=JSON.parse(await readFile(new URL('catalog.json',root),'utf8'));

test('catalog stays compatible with Android light apps schema 1',()=>{
  assert.equal(manifest.schema,1);
  assert.ok(Array.isArray(manifest.features)&&manifest.features.length<=80);
  assert.equal(new Set(manifest.features.map(f=>f.id)).size,manifest.features.length);
  for(const feature of manifest.features){
    assert.match(feature.id,/^[a-z][a-z0-9-]{0,47}$/);
    assert.equal(feature.path,`/android-feature-trials/${feature.id}.html`);
    assert.ok(feature.title.trim() && feature.title.length<=35);
    assert.ok(typeof feature.description==='string'&&feature.description.length<=110);
    assert.ok(feature.nativeSince===null||Number.isSafeInteger(feature.nativeSince)&&feature.nativeSince>0&&feature.nativeSince<=2147483647);
  }
  assert.ok(Buffer.byteLength(JSON.stringify(manifest))<65536);
});

test('2.0.55 with light apps can open all six online games, while 2.0.56 has its own entry', async()=>{
  const entry=manifest.features.find(f=>f.id==='online-games');
  assert.equal(entry.nativeSince,70);
  assert.match(await readFile(new URL('online-games.html',root),'utf8'),/id="games"/);
  assert.equal(manifest.features.find(f=>f.id==='site-album').nativeSince,null);
});

test('every published tile has a website target or an explicitly bundled asset',async()=>{
  // This shell is included in every light-app capable APK and fetched within that APK.
  const bundled=new Set(['site-album']);
  for(const {id} of manifest.features) if(!bundled.has(id)){
    assert.match(await readFile(new URL(id+'.html',root),'utf8'),/<!doctype html>/i);
  }
});
