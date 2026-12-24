import sharp from 'sharp';
import { readFile,writeFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';
const source = await readFile('image/brand/tongchat-logo.png');
if(createHash('sha256').update(source).digest('hex')!=='052d57c042eeefd13dbbd087c0bf91587226676859ca6e1bd7e84c7de5a54b3d') throw Error('TongChat logo digest mismatch');
// True transparent rounded corners for web, Windows and legacy launcher silhouettes.
for(const size of [180,192,512]) {
  const mask=Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}"><rect width="${size}" height="${size}" rx="${size*.26}" fill="white"/></svg>`);
  const resized=await sharp(source).resize(size,size,{fit:'contain'}).ensureAlpha().png().toBuffer();
  await sharp(resized).composite([{input:mask,blend:'dest-in'}]).png().toFile('image/brand/bowen-'+size+'.png');
}
await sharp(source).resize(180,180).removeAlpha().png().toFile('image/brand/bowen-touch-180.png');
const small=await readFile('image/brand/bowen-180.png');
await writeFile('image/brand/bowen.svg','<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 180 180"><image width="180" height="180" href="data:image/png;base64,'+small.toString('base64')+'"/></svg>\n');
console.log('Staged shared TongChat brand for web and installable shortcuts.');
