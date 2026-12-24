import { readFile, writeFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';
const path = 'software-downloads.html';
const repo = 'https://github.com/BaochengDu/Webside_Html/releases/download/';
const semver = value => typeof value === 'string' && /^\d{1,4}\.\d{1,4}\.\d{1,4}$/.test(value);
const sha = value => typeof value === 'string' && /^[0-9a-f]{64}$/i.test(value);
function installerUrl(meta) {
  const rev = meta.installerRevision;
  if (!semver(meta.version) || !sha(meta.sha256) || (rev !== undefined && (!Number.isInteger(rev) || rev < 2 || rev > 99))) throw new Error('Invalid Windows installer version');
  const file = 'TongChat-Setup-x64-' + meta.version + (rev ? '-r'+rev : '') + '.exe';
  const github = repo + 'tongchat-windows-v' + meta.version + '/' + file;
  if (meta.url === github) return github;
  const relative='/windows-release/'+file;
  if ([relative,'https://duyuetong.com'+relative,'https://dubaocheng.com'+relative].includes(meta.url)) return relative;
  throw new Error('Invalid Windows installer source');
}
function versionCmp(a,b) {
  const x = a.split('.').map(Number), y = b.split('.').map(Number);
  return x[0]-y[0] || x[1]-y[1] || x[2]-y[2];
}
function capture(html, regex, put) {
  if ([...html.matchAll(new RegExp(regex.source,'g'))].length !== 1) throw new Error('Missing or repeated download page field: '+regex.source);
  return html.replace(regex,(_,prefix,old,suffix)=>prefix+put+suffix);
}
export function renderDownloads(html, android, installer, windowsUpdate) {
  if (!semver(android.versionName) || !sha(android.sha256)) throw new Error('Invalid Android release version');
  if (typeof windowsUpdate.payload !== 'string' || !/^[a-zA-Z0-9_-]+$/.test(windowsUpdate.payload) || typeof windowsUpdate.signature !== 'string' || !/^[a-zA-Z0-9_-]+$/.test(windowsUpdate.signature)) throw new Error('Invalid Windows update manifest');
  const update = JSON.parse(Buffer.from(windowsUpdate.payload,'base64url').toString('utf8'));
  if (!['TongChat x64','TongChat Windows x64'].includes(update.product) || !semver(update.version) || !sha(update.sha256)) throw new Error('Invalid Windows update version');
  const exe = installerUrl(installer);
  const latest = versionCmp(update.version,installer.version)>0 ? update.version : installer.version;
  const different = latest !== installer.version;
  const fields = {
    'download-android-current': '最新版 ' + android.versionName + ' · APK',
    'download-windows-current': '最新版 ' + latest + ' · 64 位',
    'download-windows-installer': 'EXE 安装器 ' + installer.version,
    'download-windows-update-note': different ? 'Windows 安装后，可在「关于潼Chat」里检查更新到最新版。' : '已安装 Windows 客户端？可在「关于潼Chat」里检查更新。',
  };
  for(const [id,value] of Object.entries(fields)) {
    html = capture(html,new RegExp('(<(?:small|p) id="'+id+'">)([^<]*)(</(?:small|p)>)'),value);
  }
  html = capture(html,/(id="account-android-download" href=")([^"]*)(")/,'/android-release/'+(android.packageName==='com.duyuetong.tongchat'?'TongChatNext-':'BowenToolkit-')+android.versionName+'.apk');
  html = capture(html,/(id="account-windows-download" href=")([^"]*)(")/,exe);
  if (html.includes('id="account-windows-backup"')) {
    const file='TongChat-Setup-x64-'+installer.version+(installer.installerRevision?'-r'+installer.installerRevision:'')+'.exe';
    html=capture(html,/(id="account-windows-backup" href=")([^"]*)(")/,repo+'tongchat-windows-v'+installer.version+'/'+file);
  }
  return html;
}

if (process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href) {
  const [html,...parsed] = await Promise.all([path,'android-release/tongnew.json','windows-release/installer.json','windows-release/latest-v3.json'].map(async (p,i)=>{
    const content=await readFile(p,'utf8');
    return i===0 ? content : JSON.parse(content);
  }));
  await writeFile(path,renderDownloads(html,...parsed));
}
