// Read-only rank projection. Identity is determined by Supabase auth.uid(), never
// by a query parameter. Only the enumerated display fields reach the browser.
export async function publicGameBoard({cfg,net,mode,game,viewer}){
 const url=cfg.host+'/rest/v1/rpc/tong_public_game_board';
 const request=token=>net(url,{method:'POST',cache:'no-store',redirect:'error',signal:AbortSignal.timeout(6000),
  headers:{apikey:cfg.publicKey,...(token||cfg.publicKey.startsWith('eyJ')?{Authorization:'Bearer '+(token||cfg.publicKey)}:{}),'Content-Type':'application/json'},
  body:JSON.stringify({p_mode:mode,p_game:game})});
 let reply=await request(viewer);
 let signedIn=!!viewer;
 if(viewer&&(reply.status===401||reply.status===403)){signedIn=false;reply=await request();}
 if(!reply.ok)throw Error('game board unavailable');
 const value=await reply.json();
 const valid=x=>Number.isSafeInteger(x?.rank)&&x.rank>0&&Number.isSafeInteger(x.score)&&x.score>=0;
 if(!Array.isArray(value?.rows)||value.rows.length>10||
    !value.rows.every((x,i)=>valid(x)&&x.rank===i+1&&typeof x.nickname==='string'&&x.nickname.trim())||
    !(value.self===null||valid(value.self)))throw Error('bad game board');
 return {
  rows:value.rows.map(({rank,nickname,score})=>({rank,nickname,score})),
  self:signedIn&&value.self?{rank:value.self.rank,score:value.self.score}:null
 };
}
