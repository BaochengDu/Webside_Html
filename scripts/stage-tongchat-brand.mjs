import sharp from 'sharp';
import { readFile,writeFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';
const source = await readFile('image/brand/tongchat-logo.png');
if(createHash('sha256').update(source).digest('hex')!=='052d57c042eeefd13dbbd087c0bf91587226676859ca6e1bd7e84c7de5a54b3d') throw Error('TongChat logo digest mismatch');
for(const size of [180,192,512]) await sharp(source).resize(size,size,{fit:'contain'}).png().toFile('image/brand/bowen-'+size+'.png');
const small=await sharp(source).resize(180,180).png().toBuffer();
await writeFile('image/brand/bowen.svg','<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 180 180"><image width="180" height="180" href="data:image/png;base64,'+small.toString('base64')+'"/></svg>\n');
console.log('Staged shared TongChat brand for web and installable shortcuts.');
