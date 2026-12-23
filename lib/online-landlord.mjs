/**
 * Server-authoritative, three human seats, no stakes. Never transfer raw state
 * to clients: use landlordView. Cards are physical IDs 0–53 (not rank IDs).
 *
 * House rules: one clockwise bidding round; bids increase 1–3, 0 passes, 3
 * locks immediately. All pass => draw. Consecutive sequences exclude 2 and
 * jokers. Airplane single wings may repeat a rank up to twice, but cannot use
 * core ranks; pair wings must be distinct pairs. Four+two singles may attach
 * a pair. Four+two pairs must attach two distinct pairs. No bonus multipliers.
 */
const SEATS = 3;
const CARD_COUNT = 54;
const U32_RANGE = 0x100000000;
const FULL_DECK = Object.freeze(Array.from({length:CARD_COUNT}, (_,i)=>i));
const validSeat = x => Number.isInteger(x) && x >= 0 && x < SEATS;
const validCard = x => Number.isInteger(x) && x >= 0 && x < CARD_COUNT;
const nextSeat = seat => (seat+1)%SEATS;
const rank = card => card < 52 ? Math.floor(card/4)+3 : card-36;
const ordered = (a,b) => a-b;

function reject(code){
  const error = new Error(code);
  error.code=code;
  throw error;
}

function randomSource(seedOrRng){
  if(typeof seedOrRng==='function') return seedOrRng;
  if(seedOrRng===undefined){
    if(!globalThis.crypto?.getRandomValues) reject('secure_random_required');
    const pool=new Uint32Array(32);
    let i=pool.length;
    return ()=>{
      if(i===pool.length){globalThis.crypto.getRandomValues(pool);i=0;}
      return pool[i++]/U32_RANGE;
    };
  }
  // Deterministic option for fixtures / externally generated high-entropy seed.
  if(typeof seedOrRng!=='string' && !Number.isFinite(seedOrRng)) reject('invalid_seed');
  let h=2166136261;
  const seed=String(seedOrRng);
  for(let i=0;i<seed.length;i++)h=Math.imul(h^seed.charCodeAt(i),16777619)>>>0;
  return ()=>{
    h=(h+0x6d2b79f5)>>>0;
    let t=h;
    t=Math.imul(t^(t>>>15),t|1);
    t^=t+Math.imul(t^(t>>>7),t|61);
    return ((t^(t>>>14))>>>0)/U32_RANGE;
  };
}

export function newLandlord(seedOrRng){
  const rng=randomSource(seedOrRng);
  const integer=max=>{
    const x=rng();
    if(!Number.isFinite(x)||x<0||x>=1)reject('invalid_random');
    return Math.floor(x*max);
  };
  const deck=[...FULL_DECK];
  for(let i=deck.length-1;i>0;i--){const j=integer(i+1);[deck[i],deck[j]]=[deck[j],deck[i]];}
  return {
    game:'landlord',players:SEATS,phase:'bidding',status:'playing',turn:integer(SEATS),ply:0,
    winner:null,winningSide:null,landlord:null,bids:[null,null,null],highestBid:0,
    hands:[deck.slice(0,17).sort(ordered),deck.slice(17,34).sort(ordered),deck.slice(34,51).sort(ordered)],
    bottom:deck.slice(51).sort(ordered),lastPlay:null,passCount:0,playCounts:[0,0,0],spring:null,
  };
}

export function landlordCombo(cards){
  if(!Array.isArray(cards)||cards.length<1||cards.length>20||
      !cards.every(validCard)||new Set(cards).size!==cards.length)return null;
  const tally=new Map();
  for(const card of cards){const r=rank(card);tally.set(r,(tally.get(r)||0)+1);}
  const groups=[...tally.entries()].sort((a,b)=>a[0]-b[0]);
  const ranks=groups.map(g=>g[0]), n=cards.length;
  const combo=(type,main,chain=1)=>({type,rank:main,length:n,chain});
  const same=(per)=>groups.every(([,count])=>count===per);
  const run=(list)=>list.at(-1)<=14&&list.every((r,i)=>i===0||r===list[i-1]+1);
  if(n===2&&ranks[0]===16&&ranks[1]===17)return combo('rocket',17);
  if(groups.length===1){
    switch(n){
      case 1:return combo('single',ranks[0]);
      case 2:return combo('pair',ranks[0]);
      case 3:return combo('triple',ranks[0]);
      case 4:return combo('bomb',ranks[0]);
      default:return null;
    }
  }
  const triple=groups.find(([,count])=>count===3);
  if(n===4&&triple)return combo('triple-single',triple[0]);
  if(n===5&&triple&&groups.length===2)return combo('triple-pair',triple[0]);
  if(n>=5&&same(1)&&run(ranks))return combo('straight',ranks.at(-1),n);
  if(groups.length>=3&&same(2)&&run(ranks))return combo('pair-run',ranks.at(-1),groups.length);
  if(groups.length>=2&&same(3)&&run(ranks))return combo('airplane',ranks.at(-1),groups.length);

  const four=groups.find(([,count])=>count===4);
  if(n===6&&four)return combo('four-singles',four[0]);
  if(n===8&&four&&groups.filter(([r])=>r!==four[0]).length===2&&
      groups.every(([r,count])=>r===four[0]||count===2))return combo('four-pairs',four[0]);

  // Require exact triples for the core to avoid reinterpreting a four of a kind as a wing.
  for(const [wing,type] of [[1,'airplane-singles'],[2,'airplane-pairs']]){
    const width=n/(3+wing);
    if(!Number.isInteger(width)||width<2)continue;
    for(let start=14-width+1;start>=3;start--){
      if(!Array.from({length:width},(_,i)=>start+i).every(r=>tally.get(r)===3))continue;
      const rest=groups.filter(([r])=>r<start||r>=start+width);
      if(wing===1?rest.every(([,count])=>count<=2):
          rest.length===width&&rest.every(([,count])=>count===2)){
        return combo(type,start+width-1,width);
      }
    }
  }
  return null;
}

export function landlordBeats(next,previous){
  if(!next)return false;
  if(!previous)return true;
  if(next.type==='rocket')return previous.type!=='rocket';
  if(previous.type==='rocket')return false;
  if(next.type==='bomb'&&previous.type!=='bomb')return true;
  return next.type===previous.type&&next.length===previous.length&&
    next.chain===previous.chain&&next.rank>previous.rank;
}

export function playLandlord(state,seat,move){
  if(!validSeat(seat))reject('invalid_seat');
  if(!state||state.game!=='landlord'||state.status!=='playing')reject('finished');
  if(state.turn!==seat)reject('not_your_turn');
  if(!move||typeof move!=='object'||Array.isArray(move))reject('invalid_move');
  if(state.phase==='bidding'){
    if(move.type!=='bid'||!Number.isInteger(move.value)||move.value<0||move.value>3||
       (move.value!==0&&move.value<=state.highestBid))reject('invalid_bid');
    const bids=state.bids.slice();bids[seat]=move.value;
    const result={...state,bids,highestBid:Math.max(state.highestBid,move.value),turn:nextSeat(seat),ply:state.ply+1};
    if(move.value===3||bids.every(x=>x!==null)){
      if(result.highestBid===0)return {...result,phase:'finished',status:'draw',turn:null};
      const landlord=bids.indexOf(result.highestBid);
      const hands=state.hands.map((h,i)=>i===landlord?[...h,...state.bottom].sort(ordered):h);
      return {...result,phase:'playing',landlord,hands,turn:landlord};
    }
    return result;
  }
  if(state.phase!=='playing')reject('invalid_phase');
  if(move.type==='pass'){
    if(!state.lastPlay||state.lastPlay.seat===seat)reject('cannot_pass_leading');
    if(state.passCount===1)return {...state,lastPlay:null,passCount:0,turn:state.lastPlay.seat,ply:state.ply+1};
    return {...state,passCount:1,turn:nextSeat(seat),ply:state.ply+1};
  }
  if(move.type!=='play')reject('invalid_move');
  const combo=landlordCombo(move.cards);
  if(!combo)reject('invalid_combo');
  const original=new Set(state.hands[seat]);
  for(const card of move.cards)if(!original.has(card))reject('card_not_in_hand');
  if(!landlordBeats(combo,state.lastPlay?.combo))reject('does_not_beat');
  const played=new Set(move.cards);
  const hands=state.hands.slice();hands[seat]=state.hands[seat].filter(card=>!played.has(card));
  const counts=Array.isArray(state.playCounts)?state.playCounts.slice():null;if(counts)counts[seat]++;
  const result={...state,hands,playCounts:counts,lastPlay:{seat,cards:[...played].sort(ordered),combo},passCount:0,turn:nextSeat(seat),ply:state.ply+1};
  if(hands[seat].length===0){
    const won=seat===state.landlord, spring=counts?(won&&counts.every((c,i)=>i===state.landlord||c===0)?'spring':!won&&counts[state.landlord]<=1?'anti-spring':null):null;
    return {...result,phase:'finished',status:'won',winner:seat,winningSide:won?'landlord':'farmers',spring,turn:null};
  }
  return result;
}

export function landlordView(state,seat=null){
  if(!state||state.game!=='landlord')reject('invalid_state');
  if(seat!==null&&!validSeat(seat))reject('invalid_seat');
  // Explicit allowlist: hidden state fields added later cannot leak by default.
  return {
    game:'landlord',players:SEATS,phase:state.phase,status:state.status,turn:state.turn,ply:state.ply,
    winner:state.winner,winningSide:state.winningSide,landlord:state.landlord,
    bids:state.bids.slice(),highestBid:state.highestBid,hand:seat===null?[]:state.hands[seat].slice(),
    handCounts:state.hands.map(h=>h.length),bottom:state.landlord===null?[]:state.bottom.slice(),
    passCount:state.passCount,spring:state.spring??null,termination:state.termination??null,forcedWinnerSeat:state.forcedWinnerSeat??null,forfeitSeats:state.forfeitSeats??[],
    lastPlay:state.lastPlay===null?null:{seat:state.lastPlay.seat,cards:state.lastPlay.cards.slice(),combo:{...state.lastPlay.combo}},
  };
}
