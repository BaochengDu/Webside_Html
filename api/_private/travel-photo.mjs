const MAX_INPUT=700*1024;
const MAX_OUTPUT=400*1024;
const MAX_WIRE=4*Math.ceil(MAX_INPUT/3)+18000;
const base64=/^[A-Za-z0-9+/]+={0,2}$/;
const isJpeg=b=>b[0]===255&&b[1]===216&&b[2]===255&&b.at(-2)===255&&b.at(-1)===217;
export const travelPhotoWireLimit=MAX_WIRE;
export const travelPhotoSave=b=>b?.action==='travel'&&b?.args?.op==='save'&&b?.args?.p&&
 Object.hasOwn(b.args.p,'image_b64');
export async function normalizeTravelPhoto(value,makeSharp){
 if(typeof value!=='string'||value.length>4*Math.ceil(MAX_INPUT/3)||value.length%4!==0||!base64.test(value))throw Error('invalid photo');
 const source=Buffer.from(value,'base64');
 if(!source.length||source.length>MAX_INPUT||source.toString('base64')!==value)throw Error('invalid photo');
 const jpeg=isJpeg(source), png=source.subarray(0,8).equals(Buffer.from('89504e470d0a1a0a','hex'));
 const webp=source.subarray(0,4).toString('ascii')==='RIFF'&&source.subarray(8,12).toString('ascii')==='WEBP';
 if(!jpeg&&!png&&!webp)throw Error('unsupported photo format');
 const sharp=makeSharp||(await import('sharp')).default;
 for(const [size,quality] of [[1200,84],[1000,77],[850,68],[640,63]]){
  const output=await sharp(source,{limitInputPixels:24_000_000,failOn:'error',pages:1})
    .rotate().resize(size,size,{fit:'inside',withoutEnlargement:true})
    .flatten({background:'#fff'}).jpeg({quality,mozjpeg:true}).toBuffer();
  if(output.length<=MAX_OUTPUT&&isJpeg(output))return output.toString('base64');
 }
 throw Error('photo too large');
}
