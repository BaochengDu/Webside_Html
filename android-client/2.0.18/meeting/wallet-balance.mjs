// Format ledger balances without displaying funds the user cannot spend.
const QUANTA_PER_COIN=36000000000000n;
const PRECISION=10000n;
const safeQuanta=value=>typeof value==='string'&&/^\d{1,24}$/.test(value);
export function walletCoins(amount,units=QUANTA_PER_COIN){
 if(!safeQuanta(amount)||!/^[1-9]\d{0,23}$/.test(String(units)))return null;
 const scaled=BigInt(amount)*PRECISION/BigInt(units);
 const whole=(scaled/PRECISION).toString();
 const part=(scaled%PRECISION).toString().padStart(4,'0').replace(/0+$/,'');
 return whole+(part?'.'+part:'')+' 潼币';
}
export function walletStatus(account){
 const coins=walletCoins(account?.balance_quanta);
 if(coins!==null)return '剩余 '+coins;
 if(Number.isSafeInteger(account?.balance_cents)&&account.balance_cents>=0)
  return '余额约 '+walletCoins(String(account.balance_cents),100);
 return '暂时无法读取余额';
}

