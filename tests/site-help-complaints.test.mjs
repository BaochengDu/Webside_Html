import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHelp} from '../api/site-help.mjs';
const A='aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa', B='bbbbbbbb-bbbb-4bbb-bbbb-bbbbbbbbbbbb';
const config={
  BOWEN_SUPABASE_URL:'https://fake.supabase.co',BOWEN_SUPABASE_ANON_KEY:'public',
  BOWEN_SUPABASE_SERVICE_KEY:'service-for-tests',SITE_HELP_DEEPSEEK_ENABLED:'1',SITE_HELP_DEEPSEEK_KEY:'fake-model'
};
const assistant=content=>[{role:'assistant',content}];
function fixture({model=true}={}){
  let stamp=1796994900000, creates=0, analyzed=0, failWrite=false;
  const rows=new Map();
  const json=(o,status=200)=>new Response(JSON.stringify(o),{status});
  const handler=createHelp({env:config,now:()=>stamp,upstream:async (u,req)=>{
    const url=new URL(u);
    const token=req.headers.Authorization;
    const actor=token==='Bearer usera'?A:token==='Bearer userb'?B:null;
    if(url.pathname==='/auth/v1/user')return actor?json({id:actor,email_confirmed_at:'verified'}):json({},401);
    if(url.hostname==='api.deepseek.com'){
      analyzed++;
      const payload=JSON.parse(req.body);
      if(!payload.response_format)return json({choices:[{finish_reason:'stop',message:{content:'普通说明'}}]});
      const {detail}=JSON.parse(payload.messages[1].content);
      assert.ok(!payload.messages[1].content.includes(A));
      return model?json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({subject:'字幕任务投诉',body:detail})}}]}):json({},503);
    }
    assert.equal(url.pathname,'/rest/v1/feedback');
    if(req.method==='POST'){
      creates++;
      if(failWrite)return json({},500);
      assert.equal(req.headers.apikey,'service-for-tests');
      assert.equal(url.searchParams.get('on_conflict'),'id');
      const row=JSON.parse(req.body);
      assert.equal(row.category,'complaint');
      if(!rows.has(row.id))rows.set(row.id,{...row,status:'new'});
      return new Response(null,{status:201});
    }
    assert.ok(actor);
    assert.equal(url.searchParams.get('reporter_id'),'eq.'+actor);
    assert.equal(url.searchParams.get('select'),'id,status');
    return json([...rows.values()].reverse().filter(r=>r.reporter_id===actor&&(!url.searchParams.has('id')||url.searchParams.get('id')==='eq.'+r.id)).slice(0,1).map(({id,status})=>({id,status})));
  }});
  const ask=async(question,history=[],actor='usera',page='潼Chat Windows',origin='https://duyuetong.com')=>{
    let code,result;
    await handler({method:'POST',headers:{host:'duyuetong.com',origin,'content-type':'application/json','x-vercel-forwarded-for':'127.0.0.1',cookie:actor?'__Host-bowen-cloud='+actor:''},body:{question,history,...(page===null?{}:{page})}},{
      setHeader(){}, status(status){code=status;return this},json(value){result=value;return this}
    });
    return {code,...result};
  };
  return {ask,rows,stats:()=>({creates,analyzed}),tick:()=>{stamp+=21*60000},fail:()=>{failWrite=true}};
}
test('Windows and web request formats: collect, summarize, explicit confirmation, query and idempotent retry',async()=>{
  const f=fixture();
  const start=(await f.ask('我要投诉')).answer;
  assert.match(start,/请用一条消息描述/);
  const draft=(await f.ask('字幕扣了潼币但没生成，希望退款。',assistant(start))).answer;
  assert.match(draft,/草稿（未提交）/);
  assert.match(draft,/字幕任务投诉/);
  assert.ok(draft.length<=360);
  assert.equal(f.rows.size,0);
  assert.match((await f.ask('确认提交',assistant(draft))).answer,/投诉已提交/);
  const item=[...f.rows.values()][0];
  assert.equal(item.reporter_id,A);
  assert.match((await f.ask('查询投诉 '+item.id,[],'usera','/site-help.html')).answer,/待处理/);
  assert.match((await f.ask('确认提交',assistant(draft))).answer,new RegExp(item.id));
  assert.equal(f.rows.size,1);
  assert.match((await f.ask('查询投诉 '+item.id,[],'userb')).answer,/没有找到/);
});
test('Android payload without page uses the same route, no identity forgery or silent submission',async()=>{
  const f=fixture();
  assert.match((await f.ask('我要投诉',[],null,null)).answer,/请先登录/);
  const draft=(await f.ask('投诉：应用内更新失败',[],'usera',null)).answer;
  assert.match(draft,/草稿/);
  assert.match((await f.ask('好的',assistant(draft))).answer,/普通说明/);
  assert.match((await f.ask('确认提交',assistant(draft),'userb')).answer,/没有找到有效/);
  assert.match((await f.ask('确认提交',assistant(draft.replace('更新失败','其他内容')))).answer,/没有找到有效/);
  assert.match((await f.ask('取消投诉',assistant(draft))).answer,/已取消/);
  f.tick();
  assert.match((await f.ask('确认提交',assistant(draft))).answer,/过期/);
  assert.equal(f.stats().creates,0);
});
test('revision, service failure and missing cross-origin permission',async()=>{
  const f=fixture({model:false});
  const draft=(await f.ask('我要投诉：发图失败')).answer;
  assert.match(draft,/发图失败/);
  const updated=(await f.ask('修改投诉：实际是原图打不开',assistant(draft))).answer;
  assert.match(updated,/原图打不开/);
  assert.equal((await f.ask('确认提交',assistant(updated),'usera',null,'https://other.example')).code,403);
  f.fail();
  assert.match((await f.ask('确认提交',assistant(updated))).answer,/无法确认是否提交成功/);
  assert.equal(f.rows.size,0);
});
test('private data and unknown pages rejected before drafting',async()=>{
  const f=fixture();
  assert.equal((await f.ask('投诉：用户邮箱是person@example.com')).code,400);
  assert.equal((await f.ask('我要投诉',[],'usera','unknown')).code,400);
  assert.equal(f.stats().analyzed,0);
});
