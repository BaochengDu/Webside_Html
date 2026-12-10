const uuid=/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const valid=x=>x&&typeof x.id==='string'&&uuid.test(x.id)&&Number.isInteger(x.amount_cents)&&x.amount_cents>=1&&x.amount_cents<=1000000&&typeof x.mine==='boolean'&&typeof x.created_at==='string'&&Number.isFinite(Date.parse(x.created_at));
const micro=x=>Number((x.created_at?.match(/\.(\d+)/)?.[1]??'').padEnd(6,'0').slice(3,6));
export function compareChatRows(a,b){const t=Date.parse(a.created_at)-Date.parse(b.created_at)||micro(a)-micro(b);return t||(a.id<b.id?-1:a.id>b.id?1:0);}
export function mergeChatTimeline(messages,receipts,moreMessages,moreReceipts){
  const floor=[moreMessages&&messages.at(-1),moreReceipts&&receipts.at(-1)].filter(Boolean).sort(compareChatRows).at(-1);
  return [...messages,...receipts].filter(row=>!floor||compareChatRows(row,floor)>=0).sort(compareChatRows);
}
export function createTransferReader(net=fetch,now=Date.now){
  let scope=null,epoch=0,rows=[],more=false,known=false,lastPoll=-Infinity;
  const flights=new Map();
  function clear(id=null){scope=id;epoch++;rows=[];more=false;known=false;lastPoll=-Infinity;for(const p of flights.values())p.controller.abort();flights.clear();}
  async function refresh(id,{previous=false,force=false}={}){
    if(id!==scope||!uuid.test(id)||previous&&!more)return false;
    const key=previous?'older':'recent';
    if(flights.has(key))return flights.get(key).promise;
    if(!previous&&!force&&now()-lastPoll<6000)return false;
    const cursor=previous?rows.at(-1):null;
    if(previous&&!cursor)return false;
    if(!previous)lastPoll=now();
    const revision=epoch,controller=new AbortController(),timer=setTimeout(()=>controller.abort(),6500),p={controller};
    p.promise=(async()=>{
      try{
        const res=await net('/api/cloud-session',{method:'PUT',cache:'no-store',credentials:'same-origin',signal:controller.signal,headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'credit_transfer_cards',args:{thread:id,...(cursor?{before:cursor.created_at,prior:cursor.id}:{})}})});
        if(!res.ok||revision!==epoch)return false;
        const data=await res.json();
        if(revision!==epoch||data?.status!=='ok'||typeof data.has_more!=='boolean'||!Array.isArray(data.items)||data.items.length>30||!data.items.every(valid)||(data.has_more&&!data.items.length)||(cursor&&data.items.some(row=>compareChatRows(row,cursor)>=0)))return false;
        const ids=new Set(rows.map(row=>row.id));
        const added=data.items.filter(x=>!ids.has(x.id)&&ids.add(x.id)).map(x=>({...x,kind:'credit-transfer'}));
        const nextMore=previous||!known||!rows.length?data.has_more:more,changed=nextMore!==more||added.length>0;
        more=nextMore;known=true;
        if(added.length)rows=[...rows,...added].sort((a,b)=>compareChatRows(b,a));
        return changed;
      }catch{return false;}
      finally{clearTimeout(timer);if(flights.get(key)===p)flights.delete(key);}
    })();
    flights.set(key,p);return p.promise;
  }
  return {clear,refresh,get rows(){return rows;},get more(){return more;}};
}
export function drawTransferCard(card,stamp,make){
  const el=make('li');el.className='dm-message dm-transfer-card';el.dataset.mine=String(card.mine);
  const label=make('span','潼币转账');label.className='dm-transfer-label';
  const cents=card.amount_cents;const amount=make('strong',Math.floor(cents/100)+'.'+String(cents%100).padStart(2,'0')+' 潼币');
  const meta=make('small',(card.mine?'已转出':'已收到')+(stamp?' · '+stamp:''));el.append(label,amount,meta);return el;
}
