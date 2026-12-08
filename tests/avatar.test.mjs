import test from 'node:test';
import assert from 'node:assert/strict';
import {makeHandler} from '../api/avatar.mjs';
const env={DEEPSEEK_API_KEY:'fake-key',BAIDU_API_KEY:'fake-baidu',BAIDU_SECRET_KEY:'fake-secret'};
const req=(kind,body,type='application/json')=>new Request('http://localhost/api/avatar?kind='+kind,
  {method:'POST',headers:{'Content-Type':type},body:type==='application/json'?JSON.stringify(body):body});
const chat={messages:[{role:'user',content:'你好'}]};
test('allows chat without credentials, rate limits paid calls, and leaves speech off by default',async()=>{
  let count=0;
  const h=makeHandler({env,loadPreset:async()=>'persona',fetcher:()=>{count++;return Response.json({choices:[{message:{content:'ok'}}]});}});
  const speech=()=>req('speech',new Uint8Array([1,2]),'application/octet-stream');
  assert.equal((await h(speech())).status,404);
  assert.equal(count,0);
  for (let i=0;i<15;i++) assert.equal((await h(req('chat',chat))).status,200);
  assert.equal((await h(req('chat',chat))).status,429);
  assert.equal(count,15);
});
test('chat keeps the configured persona first, switches to DeepSeek, and reports 402',async()=>{
  let low=false;
  const h=makeHandler({env,loadPreset:async()=>'a stable test persona',fetcher:(url,{headers,body})=>{
    assert.equal(url,'https://api.deepseek.com/chat/completions');
    assert.equal(headers.Authorization,'Bearer fake-key');
    assert.deepEqual(JSON.parse(body).messages,[{role:'system',content:'a stable test persona'},...chat.messages]);
    return low?new Response('',{status:402}):Response.json({choices:[{message:{content:'你好，哥哥。'}}]});
  }});
  assert.equal((await h(req('chat',{messages:[{role:'system',content:'alternate'},...chat.messages]}))).status,400);
  const result=await h(req('chat',chat));
  assert.equal(result.status,200);
  assert.deepEqual(await result.json(),{reply:'你好，哥哥。'});
  low=true;
  assert.equal((await h(req('chat',chat))).status,402);
});
test('voice sends PCM through Baidu and does not return provider credentials',async()=>{
  let oauthCalls=0;
  const h=makeHandler({env:{...env,AVATAR_ENABLE_SPEECH:'1'},fetcher:(url,{body})=>{
    if (url.includes('/oauth/')) {
      oauthCalls++;
      assert.equal(body.get('client_id'),'fake-baidu');
      return Response.json({access_token:'fake-token',expires_in:3600});
    }
    assert.equal(url,'https://vop.baidu.com/server_api');
    const payload=JSON.parse(body);
    assert.equal(payload.rate,16000);
    assert.equal(payload.speech,Buffer.from([1,2,3,4]).toString('base64'));
    return Response.json({err_no:0,result:['语音输入正常。']});
  }});
  for(let i=0;i<2;i++){
    const result=await h(req('speech',new Uint8Array([1,2,3,4]),'application/octet-stream'));
    assert.equal(result.status,200);
    assert.deepEqual(await result.json(),{text:'语音输入正常。'});
  }
  assert.equal(oauthCalls,1);
});
