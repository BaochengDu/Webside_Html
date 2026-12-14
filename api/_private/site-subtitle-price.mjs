import {UNITS_PER_COIN} from './precise-amount.mjs';
export const SITE_BASIS='site_fixed_v1';
export const SITE_RATE_PREVIOUS='site-fixed-v1';
export const SITE_RATE_ROUNDED='site-fixed-v2';
export const SITE_RATE_CURRENT='site-fixed-v3';
export const SITE_RATE_WORKBENCH='site-workbench-translation-v3';
const FOUR_DECIMAL_STEP=UNITS_PER_COIN/10_000n;

export function ceilFourDecimals(quanta){
 if(typeof quanta!=='bigint'||quanta<0n)throw new TypeError('invalid charge');
 return (quanta+FOUR_DECIMAL_STEP-1n)/FOUR_DECIMAL_STEP*FOUR_DECIMAL_STEP;
}
export const SITE_DAY_MAX='360000000000000'; // 10 coins per tool per China day, before provider startup
const audioByte=375000n; // 0.02 coins per 1.92 million 16 kHz mono PCM16 bytes (one minute)
const textCharacter=360000000n; // 0.01 coins per 1,000 submitted UTF-16 units
function exactSitePrice(tool,dims){
 if(tool==='baidu'&&Number.isSafeInteger(dims?.[0])&&dims[0]>0)
  return BigInt(dims[0])*audioByte;
 if(tool==='minutes'&&Array.isArray(dims)&&[1,2].includes(dims.length)&&dims.every(n=>Number.isSafeInteger(n)&&n>0))
  return BigInt(dims.reduce((a,b)=>a+b,0))*textCharacter;
 if(tool==='translate'&&Array.isArray(dims?.[1])&&dims[1].length&&dims[1].every(n=>Number.isSafeInteger(n)&&n>0))
  return BigInt(dims[1].reduce((a,b)=>a+b,0))*textCharacter;
 throw new TypeError('invalid billing dimensions');
}

export function sitePrice(tool,dims,rate=SITE_RATE_CURRENT){
 const amount=exactSitePrice(tool,dims);
 if(rate===SITE_RATE_PREVIOUS)return amount;
 const rounded=ceilFourDecimals(amount);
 if(rate===SITE_RATE_ROUNDED)return rounded;
 if(rate===SITE_RATE_CURRENT)return tool==='baidu'?rounded:2n*rounded;
 if(rate===SITE_RATE_WORKBENCH&&tool==='translate'){
  // Double the original standalone-workbench price per batch, including its
  // existing whole-cent minimum/granularity.
  const cent=UNITS_PER_COIN/100n;
  return 2n*((amount+cent-1n)/cent)*cent;
 }
 throw new TypeError('unknown site rate');
}
