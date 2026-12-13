const answer = '目前没有充值渠道。如果潼币不够，可以联系站长。';
const recharge = /充值|充(?:潼币|币|钱)|买潼币|购买(?:潼币|点数)/u;
const lack = /(?:不够|不足|不太够|用完|花完|扣光|没了|耗尽|不够用)/u;
const coinContext = /潼币|本站余额|站内余额|云(?:端)?备份/u;
const thirdParty = /话费|流量|游戏|公交|交通卡|支付宝|微信钱包|银行卡|Apple|苹果账户|Steam/i;
export function answerCoinHelp(input) {
  if (typeof input !== 'string') return null;
  const q = input.trim().replace(/^请问[，,\s]*/u, '');
  if (!q || (thirdParty.test(q) && !coinContext.test(q))) return null;
  if (recharge.test(q) || (coinContext.test(q) && lack.test(q)) ||
      /^(?:(?:我的)?余额(?:不够(?:用)?|不足|用完了?|没了)|潼币怎么(?:买|充)|怎么(?:买|充)潼币)(?:了)?(?:[，,\s]*(?:怎么办|怎么弄|怎么补|如何处理|可以补吗))?[吗呢呀啊？?！!。\s]*$/u.test(q)) return answer;
  return null;
}
