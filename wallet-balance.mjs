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

/** Account wallet display uses the additive precise ledger, not just whole cents. */
const groupAmount=value=>value.replace(/\B(?=(\d{3})+(?!\d))/g,',');
function groupedWalletAmount(value){
 const text=walletCoins(value);
 if(text===null)return null;
 const amount=text.slice(0,-3);
 const [whole,part]=amount.split('.');
 return groupAmount(whole)+(part?'.'+part:'');
}
export function walletAccountBalance(account){
 const exact=groupedWalletAmount(account?.balance_quanta);
 return exact!==null?exact:(Number.isSafeInteger(account?.balance_cents)&&account.balance_cents>=0?(account.balance_cents/100).toLocaleString('zh-CN',{maximumFractionDigits:2}):null);
}
export function walletLedgerAmount(quanta){
 if(typeof quanta!=='string'||!/^[-+]?\d{1,24}$/.test(quanta))return null;
 const n=BigInt(quanta),abs=n<0n?-n:n;
 const amount=groupedWalletAmount(abs.toString());
 if(amount===null)return null;
 if(n===0n)return '0';
 return (n<0n?'-':'+')+(amount==='0'?'<0.0001':amount);
}
export function walletHistoryRows(account){
 if(Array.isArray(account?.wallet_history)){
   return account.wallet_history.flatMap(row=>{
     const amount=walletLedgerAmount(row?.delta_quanta);
     return amount===null||typeof row.kind!=='string'||!Number.isFinite(Date.parse(row.created_at))?[]:[{kind:row.kind,created_at:row.created_at,amount}];
   });
 }
 return Array.isArray(account?.history)?account.history.flatMap(row=>{
   if(!Number.isSafeInteger(row?.delta)||typeof row.kind!=='string'||!Number.isFinite(Date.parse(row.created_at)))return [];
   return [{kind:row.kind,created_at:row.created_at,amount:(row.delta>0?'+':'')+(row.delta/100).toLocaleString('zh-CN',{maximumFractionDigits:2})}];
 }):[];
}
