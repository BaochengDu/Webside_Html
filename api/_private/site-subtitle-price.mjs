export const SITE_BASIS='site_fixed_v1';
export const SITE_DAY_MAX='360000000000000'; // 10 coins per tool per China day, before provider startup
const audioByte=375000n; // 0.02 coins per 1.92 million 16 kHz mono PCM16 bytes (one minute)
const textCharacter=360000000n; // 0.01 coins per 1,000 submitted UTF-16 units
export function sitePrice(tool,dims){
 if(tool==='baidu'&&Number.isSafeInteger(dims?.[0])&&dims[0]>0)
  return BigInt(dims[0])*audioByte;
 if(tool==='translate'&&Array.isArray(dims?.[1])&&dims[1].length&&dims[1].every(n=>Number.isSafeInteger(n)&&n>0))
  return BigInt(dims[1].reduce((a,b)=>a+b,0))*textCharacter;
 throw new TypeError('invalid billing dimensions');
}
