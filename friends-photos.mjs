export function decodedBytes(base64){
 if(typeof base64!=='string'||base64.length%4!==0)return Infinity;
 return base64.length/4*3-(base64.endsWith('==')?2:base64.endsWith('=')?1:0);
}
export async function photoPayload(file){
 if(file.size>20000000)throw Error('单张原图不能超过 20 MB。');
 let bitmap;
 try{bitmap=await createImageBitmap(file);}catch{throw Error('无法读取图片，请改用 JPG、PNG 或 WebP。');}
 try{
  const canvas=document.createElement('canvas');
  for(const [size,quality] of [[1280,.68],[1280,.55],[1000,.55],[800,.48]]){
   const scale=Math.min(1,size/Math.max(bitmap.width,bitmap.height));
   canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
   const ctx=canvas.getContext('2d',{alpha:false});
   if(!ctx)break;
   ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);
   const [prefix,data]=canvas.toDataURL('image/jpeg',quality).split(',');
   // Keep requests below the three-image limit after base64 encoding as well.
   if(prefix==='data:image/jpeg;base64'&&data&&data.length<=1000000&&decodedBytes(data)<1000000)return data;
  }
  throw Error('照片压缩后仍然太大，请换一张。');
 }finally{bitmap.close();}
}
