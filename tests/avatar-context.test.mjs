import test from 'node:test';
import assert from 'node:assert/strict';
import {createAvatarChat} from '../api/_private/avatar-context.mjs';

const alice='aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa';
const bob='bbbbbbbb-bbbb-4bbb-bbbb-bbbbbbbbbbbb';
const env={BOWEN_SUPABASE_URL:'https://mock.supabase.co',BOWEN_SUPABASE_ANON_KEY:'example-public-key',TONGCHAT_AVATAR_FAMILIARS:JSON.stringify([{names:['林小北'],tone:'childhood',uid:alice}])};
const u=content=>({role:'user',content}),a=content=>({role:'assistant',content});
function fixture(initial='林小北'){
 let nickname=initial;
 const sent=[];
 const handler=createAvatarChat({env,net:async (raw,options)=>{
  const url=new URL(raw);
  if(url.pathname==='/auth/v1/user'){
   const actor={'Bearer original':alice,'Bearer other':bob}[options.headers.Authorization];
   return actor?Response.json({id:actor,email_confirmed_at:'yes',email:'private@example.test'}):Response.json({}, {status:401});
  }
  if(url.pathname==='/rest/v1/profiles'){
   assert.equal(url.searchParams.get('select'),'nickname');
   assert.equal(url.searchParams.get('id'),options.headers.Authorization==='Bearer original'?'eq.'+alice:'eq.'+bob);
   return Response.json([{nickname,username:'not-passed',id:'not-passed'}]);
  }
  assert.equal(url.hostname,'bowen-avatar-deepseek-preview.vercel.app');
  assert.deepEqual(options.headers,{'Content-Type':'application/json'});
  sent.push(JSON.parse(options.body));
  return Response.json({reply:'原有分身回复'});
 }});
 return {sent,setName:s=>{nickname=s},call:async (messages,session,extra={})=>{
  let status,data;
  await handler({method:'POST',headers:{host:'duyuetong.com',origin:'https://duyuetong.com','content-type':'application/json',cookie:session?'__Host-bowen-cloud='+session:''},body:{messages,...extra}},{
   setHeader(){},status(n){status=n;return this},json(d){data=d;}
  });
  return {status,...data};
 }};
}
test('bound stable account keeps style through a nickname change; only nickname and tone reach existing model',async()=>{
 const f=fixture('新昵称');
 assert.equal((await f.call([u('你好')],'original',{nickname:'伪造昵称',uid:bob})).reply,'原有分身回复');
 assert.match(f.sent[0].messages[0].content,/新昵称.*发小/);
 assert.doesNotMatch(JSON.stringify(f.sent),/伪造昵称|private@|not-passed|aaaaaaaa|bbbbbbbb/);
});
test('similar nickname is not trusted; confirming changes only this conversation tone',async()=>{
 const f=fixture('林小贝');
 const q=(await f.call([u('在吗')],'other')).reply;
 assert.match(q,/有点眼熟/);
 assert.doesNotMatch(q,/林小北/);
 assert.equal(f.sent.length,0);
 const confirm=[u('在吗'),a(q),u('是我')];
 const answer=(await f.call(confirm,'other')).reply;
 assert.match(answer,/随意点/);
 await f.call([...confirm,a(answer),u('在干嘛')],'other');
 assert.match(f.sent[0].messages.at(-1).content,/发小.*不要透露私人往事/);
 // A new conversation is not permanently bound.
 assert.equal((await f.call([u('在吗')],'other')).reply,q);
 const declined=(await f.call([u('在吗'),a(q),u('不是我')],'other')).reply;
 await f.call([u('在吗'),a(q),u('不是我'),a(declined),u('聊天')],'other');
 assert.doesNotMatch(f.sent[1].messages.at(-1).content,/发小/);
});
test('guest, invalid token and arbitrary metadata never activate nickname or familiar tone',async()=>{
 const f=fixture();
 const original=[u('你好')];
 await f.call(original,null,{nickname:'林小北',uid:alice});
 await f.call(original,'fake',{nickname:'林小北'});
 assert.deepEqual(f.sent,[{messages:original},{messages:original}]);
});
test('unrelated nickname and maximum-length new message keep compatibility',async()=>{
 const f=fixture('另一位');
 const last='你'.repeat(1500);
 await f.call([...Array.from({length:8},(_,i)=>i%2?a('较早回复'):u('较早问题')),u(last)],'other');
 assert.equal(f.sent[0].messages.length,9);
 assert.equal(f.sent[0].messages.at(-1).content,last);
 assert.match(f.sent[0].messages.at(-2).content,/另一位/);
});
