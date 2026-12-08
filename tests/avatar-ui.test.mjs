import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
test('avatar page startup and two text turns use the same-origin adapter',async()=>{
  class El {
    constructor(){ this.value='';this.children=[];this.listeners={};this.style={};this.classList={add(){},remove(){}}; }
    addEventListener(k,v){this.listeners[k]=v;}
    appendChild(x){this.children.push(x);}
    replaceChildren(...x){this.children=x;}
    focus(){}
  }
  const nodes={};
  const document={getElementById:id=> /^loading-/.test(id)?null:nodes[id]??=new El(),addEventListener(){},createElement:()=>new El()};
  const html=readFileSync(new URL('../ai-avatar.html',import.meta.url),'utf8');
  const script=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m=>m[1]).find(s=>s.includes("const API_URL = '/api/avatar'"));
  assert.ok(script);
  const history=[];
  const fetch=async(url,opts)=>{
    assert.equal(url,'/api/avatar?kind=chat');
    assert.equal(opts.headers['X-Avatar-Access-Code'],undefined);
    history.push(JSON.parse(opts.body).messages);
    return Response.json({reply:'模拟回复'});
  };
  vm.runInNewContext(script,{document,fetch,console});
  nodes.btnStartChat.listeners.click();
  assert.doesNotMatch(html,/网站访问码|websiteCode/);
  nodes.messageInput.value='你好';
  await nodes.btnSend.listeners.click();
  nodes.messageInput.value='第二问';
  await nodes.btnSend.listeners.click();
  assert.equal(history.length,2);
  assert.deepEqual(history[1].map(m=>m.content),['你好','模拟回复','第二问']);
  assert.equal(nodes.messageInput.value,'');
});
