import test from 'node:test';
import assert from 'node:assert/strict';
import {walletCoins,walletStatus,walletAccountBalance,walletLedgerAmount,walletHistoryRows} from '../wallet-balance.mjs';

test('uses fractional BigInt ledger units without rounding up balances',()=>{
 assert.equal(walletStatus({balance_quanta:'72003600000000',balance_cents:200}),'剩余 2.0001 潼币');
 assert.equal(walletStatus({balance_quanta:'72003599999999',balance_cents:200}),'剩余 2 潼币');
 assert.equal(walletCoins('0'),'0 潼币');
 assert.equal(walletCoins('360000000000000036000000'),'10000000000 潼币');
 assert.equal(walletStatus({balance_cents:162}),'余额约 1.62 潼币');
 assert.equal(walletStatus({balance_quanta:'invalid',balance_cents:-1}),'暂时无法读取余额');
});

test('account displays exact fractional balance and unified precise ledger without duplicate legacy rows',()=>{
 const date='2026-12-23T00:00:00Z';
 const row=(kind,delta_quanta)=>({kind,delta_quanta,created_at:date});
 const actual={balance_cents:9884547,balance_quanta:(98845n*36000000000000n+4761n*3600000000n).toString(),
   wallet_history:[row('cloud_asr','-360000000000'),row('cloud_translation','-720000000000'),row('pdf_word','-7200000000000'),row('travel_generation','-3600000000000')],
   history:[{kind:'pdf_word',delta:-20,created_at:date}]};
 assert.equal(walletAccountBalance(actual),'98,845.4761');
 assert.deepEqual(walletHistoryRows(actual).map(x=>x.amount),['-0.01','-0.02','-0.2','-0.1']);
 assert.equal(walletLedgerAmount('-1'),'-<0.0001');
 assert.equal(walletLedgerAmount('1'),'+<0.0001');
 assert.equal(walletLedgerAmount('0'),'0');
 assert.equal(walletLedgerAmount('invalid'),null);
 assert.equal(walletAccountBalance({balance_cents:162}),'1.62');
 assert.deepEqual(walletHistoryRows({history:[{kind:'daily_checkin',delta:5,created_at:date}]}).map(x=>x.amount),['+0.05']);
});
