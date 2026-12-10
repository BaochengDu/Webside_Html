// 潼币以百分之一为最小记账单位。客户端估价和后端扣除使用相同公式。
export const asrCents=bytes=>Math.max(1,Math.ceil(bytes*78/(2*16000*3600)));
export const translationCents=texts=>Math.max(1,Math.ceil(texts.reduce((n,t)=>n+t.trim().length,0)/1000));
export const displayCoins=cents=>(cents/100).toLocaleString('zh-CN',{maximumFractionDigits:2})+' 潼币';
