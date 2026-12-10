const FORMAT='p256-hkdf-sha256-aes256gcm-v1';
const MAX_CLEAR=768*1024, MAX_IMAGE=MAX_CLEAR-32;
const UUID=/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/;
const safeId=value=>typeof value==='string'&&UUID.test(value);
const utf8=new TextEncoder();
const DOMAIN=utf8.encode('TongChat/Photo/'+FORMAT);
const EC={name:'ECDH',namedCurve:'P-256'};
const subtle=()=>globalThis.crypto.subtle;
const bad=()=>new Error('照片数据不正确。');
const checked=id=>{if(!safeId(id))throw bad();return utf8.encode(id);};
function framed(...fields){
 const out=new Uint8Array(fields.reduce((sum,part)=>sum+4+part.length,0)), view=new DataView(out.buffer);
 let at=0;
 for(const part of fields){view.setUint32(at,part.length);out.set(part,at+4);at+=part.length+4;}
 return out;
}
function aadFor(thread,attachment,sender,recipient,device,epk,dpk){
 if(sender===recipient)throw bad();
 return framed(framed(DOMAIN,checked(thread),checked(attachment),checked(sender),checked(recipient),checked(device)),epk,dpk);
}
function encode(bytes){
 let buffer='';
 for(let off=0;off<bytes.length;off+=16384)buffer+=String.fromCharCode(...bytes.subarray(off,off+16384));
 return btoa(buffer).replaceAll('+','-').replaceAll('/','_').replace(/=+$/,'');
}
function decode(text,max,min=max){
 if(typeof text!=='string'||!text.length||text.length>Math.ceil(max*4/3)||!/^[a-zA-Z0-9_-]+$/.test(text))throw bad();
 let value;
 try{value=Uint8Array.from(atob(text.replaceAll('-','+').replaceAll('_','/')),v=>v.charCodeAt(0));}catch{throw bad();}
 if(value.length<min||value.length>max||encode(value)!==text)throw bad();
 return value;
}
async function publicKey(der){
 if(der.length!==91)throw bad();
 const key=await subtle().importKey('spki',der,EC,true,[]);
 const canonical=new Uint8Array(await subtle().exportKey('spki',key));
 if(encode(canonical)!==encode(der))throw bad();
 return key;
}
async function aead(local,publicPart,aad){
 const shared=new Uint8Array(await subtle().deriveBits({name:'ECDH',public:publicPart},local,256));
 try{
  const base=await subtle().importKey('raw',shared,'HKDF',false,['deriveKey']);
  return await subtle().deriveKey({name:'HKDF',hash:'SHA-256',salt:await subtle().digest('SHA-256',aad),info:DOMAIN},base,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);
 }finally{shared.fill(0);}
}
// Native relay also exports JPEG. Reject extreme dimensions before rendering received bytes.
function jpeg(bytes){
 if(bytes.length<11||bytes[0]!==255||bytes[1]!==216||bytes.at(-2)!==255||bytes.at(-1)!==217)throw bad();
 for(let p=2;p<bytes.length-4;){
  if(bytes[p++]!==255)throw bad();
  while(bytes[p]===255)p++;
  const marker=bytes[p++];
  if(marker===218||marker===217||p+2>bytes.length)throw bad();
  const size=bytes[p]*256+bytes[p+1];
  if(size<2||p+size>bytes.length)throw bad();
  if([192,193,194].includes(marker)){
   if(size<8||bytes[p+2]!==8)throw bad();
   const height=bytes[p+3]*256+bytes[p+4],width=bytes[p+5]*256+bytes[p+6];
   if(!width||!height||width>4096||height>4096||width*height>8000000)throw bad();
   return bytes;
  }
  p+=size;
 }
 throw bad();
}
export async function makePhotoDevice(){
 const kp=await subtle().generateKey(EC,false,['deriveBits']);
 return {id:crypto.randomUUID(),privateKey:kp.privateKey,spki:encode(new Uint8Array(await subtle().exportKey('spki',kp.publicKey)))};
}
export async function sealPhoto({thread,attachment,sender,recipient,id,spki},image){
 jpeg(image);
 if(image.length>MAX_IMAGE)throw bad();
 const proof=crypto.getRandomValues(new Uint8Array(32)), clear=new Uint8Array(32+image.length);
 clear.set(proof);clear.set(image,32);
 try{
  const dpk=decode(spki,91), other=await publicKey(dpk);
  const kp=await subtle().generateKey(EC,false,['deriveBits']);
  const epk=new Uint8Array(await subtle().exportKey('spki',kp.publicKey));
  const aad=aadFor(thread,attachment,sender,recipient,id,epk,dpk);
  const iv=crypto.getRandomValues(new Uint8Array(12));
  const key=await aead(kp.privateKey,other,aad);
  const sealed=new Uint8Array(await subtle().encrypt({name:'AES-GCM',iv,additionalData:aad,tagLength:128},key,clear));
  return {thread,attachment,recipient_key_id:id,ephemeral_spki:encode(epk),iv:encode(iv),ciphertext:encode(sealed),ack_sha256:encode(new Uint8Array(await subtle().digest('SHA-256',proof)))};
 }finally{proof.fill(0);clear.fill(0);}
}
export async function openPhoto(packet,{thread,attachment,owner,device}){
 if(packet?.protocol!==FORMAT||packet.thread!==thread||packet.attachment!==attachment||packet.recipient_id!==owner||packet.recipient_key_id!==device.id)throw bad();
 const epk=decode(packet.ephemeral_spki,91), dpk=decode(device.spki,91);
 const aad=aadFor(thread,attachment,packet.sender_id,owner,device.id,epk,dpk);
 const key=await aead(device.privateKey,await publicKey(epk),aad);
 const clear=new Uint8Array(await subtle().decrypt({name:'AES-GCM',iv:decode(packet.iv,12),additionalData:aad,tagLength:128},key,decode(packet.ciphertext,MAX_CLEAR+16,52)));
 try{return {image:new Blob([jpeg(clear.subarray(32))],{type:'image/jpeg'}),proof:encode(clear.subarray(0,32))};}
 finally{clear.fill(0);}
}
export {FORMAT, MAX_IMAGE, safeId};

