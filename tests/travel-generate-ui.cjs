const assert=require('node:assert/strict');
const fs=require('node:fs/promises');
const path=require('node:path');
const http=require('node:http');
const {chromium}=require('playwright-core');
const actor='00000001-1111-4111-8111-111111111111',id='00000002-1111-4111-8111-111111111111';
const draft={title:'深圳两日游',start:'2026-12-23',end:'2026-12-24',events:[
  {day:'2026-12-23',at:'09:30',place:'南头古城',note:'以现场信息为准',map:'https://ditu.amap.com/search?query=nantou',query:'深圳 南头古城'},
  {day:'2026-12-24',at:'14:00',place:'深圳湾公园',note:'',map:'',query:'深圳 深圳湾公园'}
]};
let generated=0,saved=0;
const eventId='00000003-1111-4111-8111-111111111111';
const api=(p,r)=>{
  const out=(data,status=200)=>{r.writeHead(status,{'Content-Type':'application/json'});r.end(JSON.stringify(data));};
  if(p.action==='travel_identity')return out({id:actor});
  if(p.action==='travel_generate_quote'){
    assert.deepEqual(p.args,{destinations:['深圳','香港'],start:'2026-12-23',end:'2026-12-24',preferences:'一定去南头古城、每天少走路',map_provider:'amap'});
    return out({status:'quoted',price_cents:20,token:'mock-token',expires_at:'2026-12-14T23:20:00Z'});
  }
  if(p.action==='travel_generate'){
    assert.deepEqual(p.args,{token:'mock-token',confirm:true});
    if(++generated===1)return out({status:'pending'},409);
    return out({status:'generated',price_cents:20,draft});
  }
  if(p.action==='travel'&&p.args.op==='save_draft'){
    assert.equal(p.args.p.events.length,1);
    assert.equal(p.args.p.events[0].note,'已编辑');
    saved++;
    return out({status:'ok',id});
  }
  if(p.action==='travel'&&p.args.op==='get')return out({...draft,status:'ok',id,role:'owner',members:{},events:[{...draft.events[0],id:eventId,rev:1}]});
  if(p.action==='travel'&&p.args.op==='list')return out({status:'ok',items:[]});
  out({status:'missing'},404);
};
(async()=>{
  const cl=(await import('@sparticuz/chromium')).default;
  const server=http.createServer(async(q,r)=>{
    try{
      const u=new URL(q.url,'http://localhost');
      if(u.pathname==='/api/cloud-session'){
        let data='';for await(const chunk of q)data+=chunk;
        return api(JSON.parse(data),r);
      }
      if(!['/travel.html','/travel.css','/travel.js','/travel-card.js','/site-theme.js'].includes(u.pathname)){r.writeHead(404);r.end();return;}
      const type=u.pathname.endsWith('.html')?'text/html':u.pathname.endsWith('.css')?'text/css':'application/javascript';
      r.writeHead(200,{'Content-Type':type+'; charset=utf-8'});
      r.end(await fs.readFile(path.resolve('.'+u.pathname)));
    }catch(e){console.error(e);if(!r.headersSent)r.writeHead(500);r.end();}
  });
  await new Promise(d=>server.listen(0,'127.0.0.1',d));
  const browser=await chromium.launch({executablePath:await cl.executablePath(),args:cl.args,headless:true});
  try{
    const page=await browser.newPage({viewport:{width:400,height:850}});
    await page.clock.install({time:new Date('2026-12-23T09:29:15')});
    await page.goto('http://127.0.0.1:'+server.address().port+'/travel.html');
    await page.getByRole('button',{name:'一键生成行程',exact:true}).click();
    await page.getByLabel('目的地（最多 4 个）').fill('深圳、香港');
    await page.getByLabel('出发日期').fill('2026-12-23');
    await page.getByLabel('结束日期').fill('2026-12-24');
    await page.getByLabel('特殊说明（可选）').fill('一定去南头古城、每天少走路');
    await page.getByLabel('默认地图').selectOption('amap');
    await page.getByRole('button',{name:'查看最终报价'}).click();
    await page.getByText('最终价格：0.2 潼币').waitFor();
    assert.equal(generated,0);
    assert.equal(saved,0);
    await page.getByRole('button',{name:'确认并生成'}).click();
    await page.getByText(/上次请求仍在处理/).waitFor();
    await page.reload();
    await page.getByRole('button',{name:'一键生成行程',exact:true}).click();
    await page.getByRole('button',{name:'核对生成结果'}).click();
    await page.getByRole('heading',{name:'核对行程草稿'}).waitFor();
    assert.equal(saved,0);
    assert.equal(await page.getByRole('link',{name:'在地图搜索 ↗'}).getAttribute('href'),draft.events[0].map);
    await page.getByLabel('备注',{exact:true}).first().fill('已编辑');
    await page.getByLabel('保留此项').last().uncheck();
    await page.getByRole('button',{name:'保存到我的旅行'}).click();
    await page.waitForURL('**/travel.html?trip='+id);
    assert.equal(saved,1);
    await page.getByRole('button',{name:'到点提醒',exact:true}).click();
    await page.getByRole('button',{name:'取消提醒',exact:true}).click();
    await page.clock.fastForward(15000);
    assert.equal(await page.getByText(/行程提醒：南头古城/).count(),0);
    await page.getByRole('button',{name:'到点提醒',exact:true}).click();
    await page.clock.fastForward(60000);
    await page.getByText(/行程提醒：南头古城/).waitFor();
    assert.equal(await page.getByRole('button',{name:'取消提醒',exact:true}).count(),0);
    console.log('PASS: Mobile-size browser: final price only, confirm, same quote retry, editable draft, explicit save');
  }finally{await browser.close();server.closeAllConnections();server.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
