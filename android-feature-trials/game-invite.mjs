const names=Object.freeze({gomoku:'五子棋',tictactoe:'井字棋',connect4:'四子棋',reversi:'黑白棋',memory:'记忆翻牌',landlord:'斗地主'});
const origin='https://dubaocheng.com',route='/android-feature-trials/online-games.html';
const codeOK=value=>typeof value==='string'&&/^[A-Z0-9]{12}$/.test(value);
export function inviteText(game,code){
 if(!Object.hasOwn(names,game)||!codeOK(code))throw Error('invalid invite');
 return '潼Chat 游戏邀请：'+names[game]+'\n邀请码：'+code+'\n'+origin+route+'?join='+code;
}
export function gameInvite(value){
 if(typeof value!=='string'||value.length>240)return null;
 const lines=value.split('\n');if(lines.length!==3||!lines[0].startsWith('潼Chat 游戏邀请：')||!lines[1].startsWith('邀请码：'))return null;
 const title=lines[0].slice('潼Chat 游戏邀请：'.length),code=lines[1].slice('邀请码：'.length);
 if(!Object.values(names).includes(title)||!codeOK(code)||lines[2]!==origin+route+'?join='+code)return null;
 return {title,code,url:lines[2]};
}
export function inviteCard(invite,make){
 const wrap=make('div');wrap.className='game-invite-card';
 wrap.append(make('strong','游戏邀请 · '+invite.title),make('small','邀请码：'+invite.code));
 const link=make('a','加入对局 →');link.href=invite.url;wrap.append(link);return wrap;
}
