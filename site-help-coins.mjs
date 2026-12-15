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

const earn=/(?:获取|获得|赚|攒|领|奖励|白嫖|怎么有|怎么拿)/u;
const generic='「获取潼币」可复制账号专属的普通邀请链接。提交有效的分享截图得 1 潼币（每账号一次）；好友首次通过有效访问验证，邀请人得 1，访客不得币（每天最多 10 次；刷新、预览、自己访问不计）。好友通过普通链接注册并验证邮箱后，邀请人得 10、新用户得 5。';
const travel='行程邀请和普通邀请不一样：点开或光注册都不发奖。通过行程链接注册、验证邮箱并主动保存该行程（首次保存成功），分享者得 10 潼币、新用户得 5。注册未满 5 天的符合条件账号也可用分享码首次保存领奖。新人奖励跨两种邀请只领一次。非会员每人首次成功保存扣分享者 0.2 潼币，会员免扣。';
const daily='任意端登录后自动签到，同一账号每天只领一次。连续前 6 天每天 0.05 潼币，第 7 天起每天 1 潼币，连续满 30 天额外一次性奖励 10 潼币（北京时间）。';
export function answerCoinEarning(input) {
 if(typeof input!=='string'||/(?:查|看|列).{0,10}(?:流水|明细|记录)|怎么(?:开通|关闭)云/u.test(input))return null;
 if(/(?:分享行程|行程分享|行程链接|行程邀请|分享码|邀请码).{0,18}(?:奖|潼币|扣|收费)|(?:奖励|潼币|收费).{0,14}(?:行程分享|分享行程|分享码)|(?:只|光|仅|单纯).{0,10}(?:点击|注册|打开).{0,10}(?:行程|发奖)/u.test(input))return travel;
 if(/签到/u.test(input)&&/(?:潼币|怎么|多少|奖励|连续|能|规则|几天)/u.test(input))return daily;
 if(/(?:普通邀请|分享截图|邀请链接|分享链接|访问验证).{0,18}(?:奖|潼币|发币|怎么算|怎么用|有没有用)|(?:分享|邀请).{0,12}(?:获取|赚|领|奖励).{0,5}(?:潼币)?/u.test(input))
   return generic+' 新人奖励跨普通邀请与行程邀请只领一次。';
 if(coinContext.test(input)&&earn.test(input)&&!recharge.test(input))
   return '获取潼币有每日签到、普通邀请分享、旅行行程邀请，以及符合条件的注册福利。\n'+daily+'\n'+generic+'\n'+travel+'\n北京时间 2027 年 6 月 30 日（含）前注册并验证邮箱另赠 100 潼币及永久会员。目前没有充值渠道。';
 return null;
}
