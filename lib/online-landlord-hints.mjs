import {landlordCombo,landlordBeats} from './online-landlord.mjs';
const rank=c=>c<52?Math.floor(c/4)+3:c-36;
const typeOrder=['airplane-pairs','airplane-singles','airplane','pair-run','straight','triple-pair','triple-single','four-pairs','four-singles','triple','pair','single','bomb','rocket'];

// Generate rank-pattern representatives, not every suit permutation. Each
// candidate is checked by the SAME authoritative combo validator as a move.
export function landlordHints(hand,previous=null,limit=64){
 if(!Array.isArray(hand)||hand.length<1||hand.length>20||new Set(hand).size!==hand.length||!hand.every(c=>Number.isInteger(c)&&c>=0&&c<=53))return [];
 const groups=new Map();for(const c of [...hand].sort((a,b)=>a-b)){const r=rank(c);if(!groups.has(r))groups.set(r,[]);groups.get(r).push(c);}
 const ranks=[...groups.keys()].sort((a,b)=>a-b),found=new Map();
 const add=cards=>{
  if(!cards.length)return;
  const combo=landlordCombo(cards);if(!combo||!landlordBeats(combo,previous))return;
  const key=cards.map(rank).sort((a,b)=>a-b).join(',');if(found.has(key))return;
  found.set(key,{cards:[...cards].sort((a,b)=>a-b),combo});
 };
 const take=(r,n)=>groups.get(r)?.slice(0,n)||[];
 const attach=(core,exclude,needed,per,distinct,cap=3)=>{
  const allowed=ranks.filter(r=>!exclude.has(r));let count=0;
  function visit(i,remain,picked){
   if(count>=cap)return;
   if(!remain){add([...core,...picked]);count++;return;}
   if(i>=allowed.length)return;
   const r=allowed[i],available=groups.get(r).length;
   const max=Math.min(remain,distinct?(available>=per?1:0):Math.min(available,2));
   for(let n=max;n>=0;n--)visit(i+1,remain-n,[...picked,...take(r,n*per)]);
  }
  visit(0,needed,[]);
 };
 add(hand);
 for(const r of ranks){
  const n=groups.get(r).length;
  for(let i=1;i<=n;i++)add(take(r,i));
  if(n>=3){attach(take(r,3),new Set([r]),1,1,false,8);attach(take(r,3),new Set([r]),1,2,true,8);}
  if(n===4){attach(take(r,4),new Set([r]),2,1,false,8);attach(take(r,4),new Set([r]),2,2,true,8);}
 }
 if(groups.has(16)&&groups.has(17))add([52,53]);
 for(let per=1;per<=3;per++){
  const min=per===1?5:per===2?3:2;
  for(let start=3;start<=14;start++){
   let core=[];const used=new Set();
   for(let end=start;end<=14&&(groups.get(end)?.length||0)>=per;end++){
    core=[...core,...take(end,per)];used.add(end);const width=end-start+1;
    if(width<min)continue;add(core);
    if(per===3){
      if(width*4<=hand.length)attach(core,used,width,1,false,6);
      if(width*5<=hand.length)attach(core,used,width,2,true,6);
    }
   }
  }
 }
 return [...found.values()].sort((a,b)=>{
  const ab=['bomb','rocket'].includes(a.combo.type),bb=['bomb','rocket'].includes(b.combo.type);
  if(previous)return Number(ab)-Number(bb)||a.combo.rank-b.combo.rank||a.combo.length-b.combo.length||typeOrder.indexOf(a.combo.type)-typeOrder.indexOf(b.combo.type);
  const af=a.cards.length===hand.length,bf=b.cards.length===hand.length;
  return Number(bf)-Number(af)||Number(ab)-Number(bb)||b.cards.length-a.cards.length||typeOrder.indexOf(a.combo.type)-typeOrder.indexOf(b.combo.type)||a.combo.rank-b.combo.rank;
 }).slice(0,Math.max(1,Math.min(limit,128))).map(x=>x.cards);
}
export function landlordNpcMove(s,seat){
 if(s.phase==='bidding')return {type:'bid',value:0};
 if(s.phase!=='playing'||s.turn!==seat)return null;
 const prev=s.lastPlay;
 if(prev&&prev.seat!==s.landlord&&seat!==s.landlord)return {type:'pass'};
 const cards=landlordHints(s.hands[seat],prev?.combo??null,1)[0];
 return cards?{type:'play',cards}:prev?{type:'pass'}:null;
}
