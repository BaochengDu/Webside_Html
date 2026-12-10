// DeepSeek published CNY rates; a verified plan + explicit Shanghai date
// classifications are required. No fallback to a guessed rate/date.
const SHIFT = 8 * 3600000;
const HOUR = 3600000;
const DAY = 24 * HOUR;
const isoUTC = ms => new Date(ms).toISOString();
const MODELS = Object.freeze(['deepseek-flash']);
const RATES = Object.freeze({
  peak:Object.freeze({hit:'0.04',miss:'2',output:'8'}),
  offpeak:Object.freeze({hit:'0.02',miss:'1',output:'4'}),
});
const DATE_TIME = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{3})?(?:Z|[+-]\d\d:\d\d)$/;
const VERSION = /^[A-Za-z0-9][A-Za-z0-9._-]{0,47}$/;

/**
 * class_by_shanghai_date uses 'peak_day' or 'offpeak_day', based on the
 * provider's policy and verified holidays, not an inferred calendar.
 * New configuration is required at verified_until, however it is changed.
 * Call at every quote and every execution, using the server clock.
 */
export function resolveShanghaiTariff(raw, now, executionMarginMs=60000) {
  if (!Number.isSafeInteger(now) || now < Date.UTC(2026,0,1) ||
      now >= Date.UTC(2100,0,1) || !Number.isSafeInteger(executionMarginMs) ||
      executionMarginMs < 60000 || !raw || raw.mode !== 'verified_schedule' ||
      raw.currency !== 'CNY' || raw.schedule !== 'deepseek-flash-cn-v41-1017' ||
      !VERSION.test(raw.id || '') || typeof raw.daily_max_quanta !== 'string' ||
      !/^[1-9]\d{0,15}$/.test(raw.daily_max_quanta) || BigInt(raw.daily_max_quanta)>9_000_000_000_000_000n ||
      !Array.isArray(raw.models) || raw.models.length !== 1 || raw.models[0] !== MODELS[0] ||
      !DATE_TIME.test(raw.verified_from || '') || !DATE_TIME.test(raw.verified_until || '')) return null;
  const validFrom=Date.parse(raw.verified_from), validUntil=Date.parse(raw.verified_until);
  if (!Number.isFinite(validFrom) || !Number.isFinite(validUntil) ||
      validUntil <= validFrom || validUntil-validFrom > 31*DAY ||
      now < validFrom || now >= validUntil) return null;
  const local=new Date(now+SHIFT), date=isoUTC(now+SHIFT).slice(0,10);
  const midnight=Date.UTC(local.getUTCFullYear(),local.getUTCMonth(),local.getUTCDate())-SHIFT;
  const days=raw.class_by_shanghai_date;
  if (!days || typeof days!=='object' || Array.isArray(days) || !Object.hasOwn(days,date)) return null;
  const kind=days[date];
  if (kind !== 'peak_day' && kind !== 'offpeak_day') return null;
  // Published policy explicitly says Saturday and Sunday are off-peak.
  if (kind === 'peak_day' && [0,6].includes(local.getUTCDay())) return null;
  const hours=kind==='peak_day' ? [0,9,12,14,18,24] : [0,24];
  const idx=hours.findIndex((h,i) => i>0 && now<midnight+h*HOUR)-1;
  const peak=kind==='peak_day' && (idx===1 || idx===3);
  const starts=Math.max(validFrom, midnight+hours[idx]*HOUR);
  const ends=Math.min(validUntil, midnight+hours[idx+1]*HOUR);
  if (now+executionMarginMs>=ends) return null;
  return {
    mode:'verified_tariff',currency:'CNY',id:`${raw.id}.${date}.${idx}`,
    daily_max_quanta:raw.daily_max_quanta,models:[...MODELS],
    starts_at:isoUTC(starts),ends_at:isoUTC(ends),...(peak?RATES.peak:RATES.offpeak),
  };
}
