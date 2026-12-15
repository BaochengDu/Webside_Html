import sharp from 'sharp';
import {randomUUID} from 'node:crypto';

export const maxImages=3;
export async function prepareFriendImages(values){
 if(!Array.isArray(values)||values.length<1||values.length>maxImages||values.some(v=>typeof v!=='string'||v.length>1040000||!/^[A-Za-z0-9+/]+={0,2}$/.test(v)))throw Error('请选 1 至 3 张可用的照片。');
 const photos=[];
 for(const val of values){
  const input=Buffer.from(val,'base64');
  if(input.length>=1000000||input.toString('base64')!==val)throw Error('照片格式或大小不正确。');
  const src=sharp(input,{limitInputPixels:12000000,failOn:'warning'});
  const meta=await src.metadata();
  if(!['jpeg','png','webp'].includes(meta.format)||(meta.pages||1)!==1)throw Error('只支持 JPG、PNG 和 WebP。');
  const large=await src.rotate().resize({width:1280,height:1280,fit:'inside',withoutEnlargement:true}).flatten({background:'#fff'}).jpeg({quality:74,mozjpeg:true}).toBuffer();
  const thumb=await sharp(large).resize({width:480,height:480,fit:'inside',withoutEnlargement:true}).jpeg({quality:72,mozjpeg:true}).toBuffer();
  if(large.length>=1000000||thumb.length>350000)throw Error('这张照片压缩后仍然太大。');
  photos.push({id:randomUUID(),large,thumb});
 }
 return photos;
}
