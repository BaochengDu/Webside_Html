import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { readFile, mkdtemp, rename, rm, stat } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

const folder = 'android-release';
const loadJson = async name => JSON.parse(await readFile(join(folder, name), 'utf8'));
const release = await loadJson('tongnew.json');
const pin = await loadJson('tongnew-mirror-lock.json');
const version = release.versionName;
const name = 'TongChatNext-' + version + '.apk';
const origin = 'https://github.com/BaochengDu/Webside_Html/releases/download/tongchat-android-next-v' + version + '/' + name;
if (!/^\d+\.\d+\.\d+$/.test(version) || pin.version !== version || release.url !== origin || release.packageName !== 'com.duyuetong.tongchat' || release.sha256 !== pin.sha256 || release.sizeBytes !== pin.bytes ||
    !/^[0-9a-f]{64}$/.test(pin.sha256) || !Number.isSafeInteger(pin.bytes) ||
    pin.bytes < 1 || pin.bytes >= 100_000_000) {
  throw new Error('APK release metadata is mismatched');
}
const homepage = await readFile('index.html', 'utf8');
const repoUrls = homepage.match(/https:\/\/github\.com\/BaochengDu\/Webside_Html\/releases\/download\/tongchat-android-next-v[^"\s]+\.apk/g);
const sameOriginUrls = homepage.match(/\/android-release\/TongChatNext-[^"\s]+\.apk/g);
// Download options may appear in one or more places. Validate each link against the release pin.
if (!repoUrls?.length || repoUrls.some(url => url !== origin) ||
    !sameOriginUrls?.length || sameOriginUrls.some(url => url !== '/' + folder + '/' + name)) {
  throw new Error('Homepage choices do not match the pinned APK');
}
const tmp = await mkdtemp(join(folder, '.tongnew-apk-'));
try {
  const file = join(tmp, name);
  execFileSync('curl', ['--proto', '=https', '--proto-redir', '=https', '--fail', '--silent', '--show-error',
    '--location', '--connect-timeout', '15', '--max-time', '150', '--retry', '2',
    '--max-filesize', String(pin.bytes), '--output', file, origin], {stdio: 'inherit'});
  if ((await stat(file)).size !== pin.bytes) throw new Error('APK size check failed');
  const hash = createHash('sha256');
  for await (const part of createReadStream(file)) hash.update(part);
  if (hash.digest('hex') !== pin.sha256) throw new Error('APK checksum check failed');
  await rename(file, join(folder, name));
  console.log('Verified and staged ' + name);
} finally {
  await rm(tmp, { recursive: true, force: true });
}
