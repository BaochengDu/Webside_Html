import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { renderDownloads } from '../scripts/stage-download-versions.mjs';
const read=name=>readFileSync(new URL('../'+name,import.meta.url),'utf8');
const original=read('software-downloads.html');
const android=JSON.parse(read('android-release/tongnew.json'));
const installer=JSON.parse(read('windows-release/installer.json'));
const current=JSON.parse(read('windows-release/latest-v3.json'));
test('download page lists apk, current Windows app and actual installer, not ZIP',()=>{
  const out=renderDownloads(original,android,installer,current);
  const payload=JSON.parse(Buffer.from(current.payload,'base64url'));
  assert.ok(out.includes('最新版 '+android.versionName+' · APK'));
  assert.ok(out.includes('最新版 '+payload.version+' · 64 位')||out.includes('最新版 '+installer.version+' · 64 位'));
  assert.ok(out.includes('EXE 安装器 '+installer.version));
  assert.doesNotMatch(out,/便携|\.zip/i);
  assert.equal(renderDownloads(out,android,installer,current),out);
});
test('future manifests update both Android and Windows without any HTML change',()=>{
  const next=JSON.parse(Buffer.from(current.payload,'base64url'));next.version='88.12.45';
  const fake={...current,payload:Buffer.from(JSON.stringify(next)).toString('base64url')};
  const out=renderDownloads(original,{...android,versionName:'19.0.10'},installer,fake);
  assert.match(out,/TongChatNext-19\.0\.10\.apk/);
  const old=renderDownloads(original,{...android,packageName:'com.dubaocheng.toolkit',versionName:'2.0.59'},installer,fake);
  assert.match(old,/BowenToolkit-2\.0\.59\.apk/);
  assert.match(out,/最新版 88\.12\.45/);
  assert.ok(out.includes('EXE 安装器 '+installer.version));
});
test('malformed metadata and unapproved installer origin are rejected',()=>{
  assert.throws(()=>renderDownloads(original,{...android,versionName:'<fake>'},installer,current));
  assert.throws(()=>renderDownloads(original,android,{...installer,url:'https://example.com/TongChat.exe'},current));
});
