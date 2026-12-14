import test from 'node:test';
import assert from 'node:assert/strict';
import {ceilFourDecimals, sitePrice, SITE_RATE_PREVIOUS, SITE_RATE_ROUNDED, SITE_RATE_WORKBENCH} from '../api/_private/site-subtitle-price.mjs';

test('new site subtitle charges always ceil to four decimals without floating-point conversion', () => {
 assert.equal(ceilFourDecimals(0n),0n);
 assert.equal(ceilFourDecimals(1n),3_600_000_000n);
 assert.equal(ceilFourDecimals(36_000_000_000_000n),36_000_000_000_000n);
 assert.equal(ceilFourDecimals(5693955480000n),5695200000000n); // 0.15816543 -> 0.1582
 assert.equal(sitePrice('baidu',[32000]),14400000000n);
 assert.equal(sitePrice('baidu',[1920000]),720000000000n);
 assert.equal(sitePrice('translate',['en',[100,400,500]]),720000000000n);
 assert.equal(sitePrice('translate',['ja',[1]]),7200000000n);
 assert.equal(sitePrice('translate',['ja',[10]]),7200000000n);
 assert.equal(sitePrice('translate',['ja',[11]]),14400000000n);
});
test('previously signed v1 quotes keep the precise agreed charge', () => {
 assert.equal(sitePrice('baidu',[32000],SITE_RATE_PREVIOUS),12000000000n);
 assert.equal(sitePrice('translate',['ja',[1]],SITE_RATE_PREVIOUS),360000000n);
 assert.throws(()=>sitePrice('translate',['ja',[1]],'unsupported'),TypeError);
});

test('only text tools double their previously displayed price, including short batches',()=>{
 for(const n of [1,5,10,11,99,999,1000,1001,1200]){
  assert.equal(sitePrice('baidu',[n]),sitePrice('baidu',[n],SITE_RATE_ROUNDED));
  for(const [tool,dims] of [['translate',['en',[n]]],['minutes',[n,1]]])
   assert.equal(sitePrice(tool,dims),2n*sitePrice(tool,dims,SITE_RATE_ROUNDED));
 }
 assert.equal(sitePrice('translate',['en',[1000]],SITE_RATE_WORKBENCH),720000000000n);
 assert.equal(sitePrice('translate',['en',[1001]],SITE_RATE_WORKBENCH),1440000000000n);
 assert.throws(()=>sitePrice('baidu',[32000],SITE_RATE_WORKBENCH),TypeError);
});
