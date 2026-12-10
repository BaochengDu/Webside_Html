import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { readFile, mkdtemp, rename, rm, stat } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

const folder = 'android-release';
const loadJson = async name => JSON.parse(await readFile(join(folder, name), 'utf8'));
const release = await loadJson('toolkit.json');
const pin = await loadJson('toolkit-mirror-lock.json');
const version = release.versionName;
const name = 'BowenToolkit-' + version + '.apk';
const origin = 'https://github.com/BaochengDu/Webside_Html/releases/download/toolkit-v' + version + '/' + name;
if (!/^\d+\.\d+\.\d+$/.test(version) || pin.version !== version || release.url !== origin ||
    !/^[0-9a-f]{64}$/.test(pin.sha256) || !Number.isSafeInteger(pin.bytes) ||
    pin.bytes < 1 || pin.bytes >= 100_000_000 ||
    release.officialUrl !== 'https://duyuetong.com/' + folder + '/' + name ||
    release.sha256 !== pin.sha256 || release.sizeBytes !== pin.bytes) {
  throw new Error('APK release metadata is mismatched');
}
const homepage = await readFile('index.html', 'utf8');
const repoUrls = homepage.match(/https:\/\/github\.com\/BaochengDu\/Webside_Html\/releases\/download\/toolkit-v[^"\s]+\.apk/g);
const sameOriginUrls = homepage.match(/\/android-release\/BowenToolkit-[^"\s]+\.apk/g);
if (repoUrls?.length !== 2 || repoUrls.some(url => url !== origin) ||
    sameOriginUrls?.length !== 2 || sameOriginUrls.some(url => url !== '/' + folder + '/' + name)) {
  throw new Error('Homepage choices do not match the pinned APK');
}
const tmp = await mkdtemp(join(folder, '.toolkit-apk-'));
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
