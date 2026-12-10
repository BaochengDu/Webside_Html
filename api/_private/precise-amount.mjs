// Arithmetic only. No embedded provider prices or automatic enablement.
// 36e12 units per RMB supports exact rates with up to 6 decimals per
// million tokens or hour, including whole-second and millisecond audio.
export const UNITS_PER_COIN=36_000_000_000_000n;
export const UNITS_PER_CENT=UNITS_PER_COIN/100n;
const PRICE_SCALE=1_000_000n;
const counts=v=>Number.isSafeInteger(v)&&v>=0;
const record=v=>v!==null&&typeof v==='object'&&!Array.isArray(v);
function scaledPrice(value) {
 if(typeof value!=='string'||!/^\d{1,6}(?:\.\d{1,6})?$/.test(value))throw new TypeError('unverified price');
 const [whole,fraction='']=value.split('.');
 return BigInt(whole)*PRICE_SCALE+BigInt(fraction.padEnd(6,'0'));
}
function unitsPerUnit(price,units) {
 const numerator=UNITS_PER_COIN*scaledPrice(price), den=units*PRICE_SCALE;
 if(numerator%den!==0n)throw new RangeError('pricing outside exact ledger precision');
 return numerator/den;
}
export function requireUsage(usage) {
 if(!record(usage))throw new TypeError('missing provider usage');
 const {prompt_tokens,completion_tokens,prompt_cache_hit_tokens,prompt_cache_miss_tokens}=usage;
 if(![prompt_tokens,completion_tokens,prompt_cache_hit_tokens,prompt_cache_miss_tokens].every(counts)||
  BigInt(prompt_cache_hit_tokens)+BigInt(prompt_cache_miss_tokens)!==BigInt(prompt_tokens))
  throw new TypeError('incomplete provider usage');
 return Object.freeze({hit:prompt_cache_hit_tokens,miss:prompt_cache_miss_tokens,output:completion_tokens});
}
export function deepSeekCatalogUnits(usage,verifiedCnyRate) {
 const {hit,miss,output}=requireUsage(usage);
 // Caller must establish the provider's effective time tier, currency, model and discount first.
 return BigInt(hit)*unitsPerUnit(verifiedCnyRate.hit,1_000_000n)+
        BigInt(miss)*unitsPerUnit(verifiedCnyRate.miss,1_000_000n)+
        BigInt(output)*unitsPerUnit(verifiedCnyRate.output,1_000_000n);
}
export function baiduCatalogUnits(billableMilliseconds,verifiedCnyHourlyRate) {
 if(!counts(billableMilliseconds))throw new TypeError('missing billable duration');
 // Response audio_duration is an audio measurement, not itself an invoice field.
 return BigInt(billableMilliseconds)*unitsPerUnit(verifiedCnyHourlyRate,3_600_000n);
}
export function splitCoinUnits(balance) {
 if(typeof balance!=='bigint'||balance<0n)throw new TypeError('invalid balance units');
 return {legacy_cents:balance/UNITS_PER_CENT,remainder:balance%UNITS_PER_CENT};
}
