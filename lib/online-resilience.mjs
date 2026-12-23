import {npcMove,playMove} from './online-board.mjs';
import {playLandlord} from './online-landlord.mjs';
import {landlordNpcMove} from './online-landlord-hints.mjs';
export function forceOutcome(state,forfeits=[]){
 if(!state||state.status!=='playing')return null;
 const lost=new Set(forfeits.filter(i=>Number.isInteger(i)&&i>=0&&i<state.players));
 const alive=Array.from({length:state.players},(_,i)=>i).filter(i=>!lost.has(i));
 let winner=null,side=null,finish=alive.length<=1;
 if(state.game==='landlord'&&state.landlord!==null){
  if(lost.has(state.landlord)&&alive.some(i=>i!==state.landlord)){finish=true;winner=alive.find(i=>i!==state.landlord);side='farmers';}
  else if(!lost.has(state.landlord)&&Array.from({length:3},(_,i)=>i).filter(i=>i!==state.landlord).every(i=>lost.has(i))){finish=true;winner=state.landlord;side='landlord';}
 }
 if(!finish)return null;
 if(winner===null&&alive.length===1){winner=alive[0];if(state.game==='landlord'&&state.landlord!==null)side=winner===state.landlord?'landlord':'farmers';}
 return {...state,status:winner===null?'draw':'won',winner,turn:null,termination:'forfeit',forcedWinnerSeat:winner,forfeitSeats:[...lost],...(state.game==='landlord'?{phase:'finished',winningSide:side,spring:null}:{})};
}
export function applyForfeitOutcome(next,forfeits=[]){
 if(!next||next.status==='playing'||!forfeits.length)return next;
 const lost=new Set(forfeits),alive=Array.from({length:next.players},(_,i)=>i).filter(i=>!lost.has(i));
 if(next.status==='won'&&lost.has(next.winner)){
   if(next.game==='landlord'&&next.winningSide==='farmers'){
     const winner=alive.find(i=>i!==next.landlord);
     if(winner!==undefined)return {...next,winner,forfeitSeats:[...lost]};
   }
   return {...next,status:'draw',winner:null,termination:'forfeit',forcedWinnerSeat:null,forfeitSeats:[...lost],...(next.game==='landlord'?{winningSide:null,spring:null}:{})};
 }
 return {...next,forfeitSeats:[...lost]};
}
export function advanceOffline(row){
 const s=row?.state;if(row?.phase!=='playing'||!s)return null;
 const forfeits=row.forfeits||[],force=forceOutcome(s,forfeits);
 if(force)return {action:'settle_forfeit',state:force};
 if(!Number.isInteger(s.turn)||!(row.disconnected||[]).includes(s.turn)&&!forfeits.includes(s.turn))return null;
 const move=s.game==='landlord'?landlordNpcMove(s,s.turn):npcMove(s,s.turn);
 if(move===null||move===undefined)return null;
 const next=s.game==='landlord'?playLandlord(s,s.turn,move):playMove(s,s.turn,move);
 return {action:'auto_move',state:applyForfeitOutcome(next,forfeits)};
}
