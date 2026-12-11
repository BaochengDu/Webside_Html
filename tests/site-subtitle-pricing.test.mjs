import test from 'node:test';
import assert from 'node:assert/strict';
import { sitePrice } from '../api/_private/site-subtitle-price.mjs';

test('site subtitle billing preserves fractions of a coin', () => {
 assert.equal(sitePrice('baidu',[32000]),12000000000n);
 assert.equal(sitePrice('baidu',[1920000]),720000000000n);
 assert.equal(sitePrice('translate',['en',[100,400,500]]),360000000000n);
 assert.equal(sitePrice('translate',['ja',[1]]),360000000n);
});
