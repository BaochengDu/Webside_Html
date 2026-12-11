import test from 'node:test';
import assert from 'node:assert/strict';
import {walletCoins,walletStatus} from '../wallet-balance.mjs';

test('uses fractional BigInt ledger units without rounding up balances',()=>{
 assert.equal(walletStatus({balance_quanta:'72003600000000',balance_cents:200}),'剩余 2.0001 潼币');
 assert.equal(walletStatus({balance_quanta:'72003599999999',balance_cents:200}),'剩余 2 潼币');
 assert.equal(walletCoins('0'),'0 潼币');
 assert.equal(walletCoins('360000000000000036000000'),'10000000000 潼币');
 assert.equal(walletStatus({balance_cents:162}),'余额约 1.62 潼币');
 assert.equal(walletStatus({balance_quanta:'invalid',balance_cents:-1}),'暂时无法读取余额');
});
