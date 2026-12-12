const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const http=require('node:http');
const fs=require('node:fs/promises');
const path=require('node:path');
const root=path.resolve(__dirname,'..');
const owner='028f1a15-07e2-4adf-ae84-e2a777bef2f9';
const friend='159d1fc3-c708-443a-970d-54d559ad455f';
const trip='e8758562-73d6-4115-8483-ffd6168bc827';
const event='3b54ed7c-a49e-41fe-9b99-071859cf96b4';
const dm='63543471-0ac0-4b68-a86b-ba6d713f6362';
const token='Y123456789abcdefghijklmnOPQRSTUV';
const message='001a6d61-f1bc-4787-ad7f-5d47391aa6fc';
const summary={id:trip,title:'深圳周末两日游',start:'2026-12-17',end:'2026-12-18',role:'owner'};
const sample={id:event,day:summary.start,at:'09:30',place:'深圳湾公园',map:'https://surl.amap.com/fixture',note:'从海风运动公园集合',rev:1};
const mime={'.mjs':'text/javascript','.js':'text/javascript','.html':'text/html; charset=utf-8','.css':'text/css','.png':'image/png'};
const server=http.createServer(async(req,res)=>{
 try{
  const file=new URL(req.url,'http://localhost').pathname.slice(1),abs=path.resolve(root,file);
  if(!abs.startsWith(root+path.sep)){res.writeHead(403).end();return;}
  res.writeHead(200,{'Content-Type':mime[path.extname(file)]??'application/octet-stream'}).end(await fs.readFile(abs));
 }catch{res.end();}
});
const wait=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 const base='http://127.0.0.1:'+server.address().port;
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM,headless:true,args:['--no-sandbox']});
 try{
  let actor=owner,online=true,getStatus='ok',delay=0,listDelay=0,existing=true,validLink=true;
  let items=[sample],members={},ops=[],sharedBody='[[trip:'+trip+']]';
  async function install(page){
   page.on('pageerror',e=>{throw e;});
   await page.route('**/api/cloud-session',async route=>{
    const q=route.request().postDataJSON()??{},op=q.args?.op,p=q.args?.p;
    if(q.action==='travel_identity')return route.fulfill({status:online?200:401,json:{id:actor}});
    if(q.action==='travel_public'){
     assert.equal(q.args.token,token);assert.equal(route.request().url().includes(token),false);
     return route.fulfill({json:validLink?{status:'ok',id:trip,title:summary.title,start:summary.start,end:summary.end,events:items}:{status:'missing'}});
    }
    if(!op)return route.fulfill({json:{}});
    if(!online)return route.fulfill({status:401,json:{}});
    ops.push({op,p});
    let result={status:'ok'};
    if(op==='list'){if(listDelay)await wait(listDelay);result.items=existing?[{...summary,role:actor===owner?'owner':'viewer'}]:[];}
    if(op==='get'){
     const status=getStatus;
     if(delay)await wait(delay);
     if(status==='network')return route.fulfill({status:503,json:{}});
     result=existing&&status==='ok'?{...result,...summary,role:actor===owner?'owner':'viewer',events:items,members}:{status:'missing'};
    }
    if(op==='create'){existing=true;result.id=trip;}
    if(op==='save'){items=[...items,{...p,id:message,rev:1}];result.id=message;}
    if(op==='delete')items=items.filter(e=>e.id!==p.event);
    if(op==='remove_trip'){assert.equal(actor,owner);existing=false;}
    if(op==='code')result.code='123456';
    if(op==='link_create'){result.token=token;result.expires_at='2026-12-19T18:00:00Z';}
    if(op==='link_join'){assert.equal(p.token,token);result.id=trip;}
    if(op==='join')result.id=trip;
    if(op==='share'){members[p.recipient]='viewer';sharedBody='[[trip:'+p.id+']]';}
    if(op==='role')members[p.recipient]=p.role;
    return route.fulfill({json:result});
   });
   await page.route('**/api/direct-messages*',route=>{
    const url=new URL(route.request().url()),t={id:dm,status:'accepted',username:'test_friend',nickname:'好友',can_send:true,updated_at:'2026-12-12T00:00:00Z',unread:0};
    const row={id:message,body:sharedBody,created_at:'2026-12-12T00:00:00Z',recalled:false,mine:true};
    return route.fulfill({json:url.searchParams.has('thread')?{thread:t,messages:[row],has_more:false}:{items:[t],has_more:false}});
   });
  }
  const page=await browser.newPage({viewport:{width:1150,height:850}});
  await page.context().grantPermissions(['clipboard-read','clipboard-write']);
  await install(page);
  page.setDefaultTimeout(8000);
  await page.goto(base+'/travel.html');
  await page.getByRole('button',{name:'查看行程 ›'}).click();
  await page.getByRole('heading',{name:summary.title}).waitFor();
  const map=page.getByRole('link',{name:'打开高德地图 ↗'});assert.equal(await map.getAttribute('href'),sample.map);
  await page.getByRole('button',{name:'第2天',exact:false}).click();await page.getByText('这一天还没有安排。').waitFor();
  await page.getByRole('button',{name:'添加安排'}).click();
  await page.getByRole('listbox',{name:'小时'}).hover();await page.mouse.wheel(0,120);
  await page.waitForFunction(()=>document.querySelector('[aria-label="小时"]').value==='10');
  await page.getByLabel('目的地名称').fill('朋友餐厅');
  await page.getByLabel('地图分享链接（选填）').fill('https://surl.amap.com@evil.invalid/fake');
  await page.getByRole('button',{name:'保存安排'}).click();await page.getByText('请粘贴高德', {exact:false}).waitFor();
  await page.getByLabel('地图分享链接（选填）').fill('https://map.qq.com/abc');
  await page.getByRole('button',{name:'保存安排'}).click();
  await page.getByRole('heading',{name:'朋友餐厅'}).waitFor();assert.equal(ops.find(o=>o.op==='save').p.at,'10:30');
  await page.getByRole('button',{name:'删除安排'}).click();
  await page.getByRole('dialog').getByRole('button',{name:'删除安排'}).click();
  await page.getByText('这一天还没有安排。').waitFor();
  await page.getByRole('button',{name:'分享'}).click();await page.getByRole('button',{name:'生成邀请码'}).click();
  await page.getByRole('button',{name:'生成邀请码'}).click();await page.getByText('123456',{exact:true}).waitFor();
  await page.getByRole('button',{name:'复制邀请码'}).click();await page.getByText('邀请码已复制。').waitFor();assert.equal(await page.evaluate(()=>navigator.clipboard.readText()),'123456');
  await page.getByRole('button',{name:'关闭',exact:true}).last().click();
  await page.getByRole('button',{name:'分享'}).click();await page.getByRole('button',{name:'发送到聊天'}).click();
  await page.getByLabel('好友私信会话').selectOption(dm);await page.getByRole('radio',{name:'允许所选好友编辑'}).check();
  await page.getByRole('button',{name:'发送行程'}).click();await page.getByText('行程已发送到好友的聊天。').waitFor();
  assert.equal(ops.find(o=>o.op==='share').p.recipient,'test_friend');assert.equal(members.test_friend,'editor');
  await page.getByRole('button',{name:'分享'}).click();await page.getByRole('button',{name:'管理好友查看／编辑权限'}).click();
  await page.getByLabel('对该好友的权限').selectOption('viewer');await page.getByRole('button',{name:'保存权限'}).click();
  await page.getByText('好友权限已更新。').waitFor();assert.equal(members.test_friend,'viewer');

  await page.getByRole('button',{name:'分享'}).click();
  const widths=await page.locator('.trip-share-actions .btn').evaluateAll(nodes=>nodes.map(n=>n.getBoundingClientRect().width));
  assert.ok(Math.max(...widths)-Math.min(...widths)<1);
  await page.getByRole('button',{name:'生成分享链接'}).click();
  await page.getByRole('button',{name:'生成分享链接'}).click();
  await page.getByRole('button',{name:'复制链接'}).click();
  const link=base+'/travel.html#share='+token;
  await page.getByText('链接已复制。').waitFor();assert.equal(await page.evaluate(()=>navigator.clipboard.readText()),link);
  await page.getByRole('button',{name:'关闭',exact:true}).last().click();

  const guest=await browser.newPage({viewport:{width:390,height:820},isMobile:true,hasTouch:true});
  await install(guest);online=false;
  await guest.goto(link);await guest.getByRole('heading',{name:summary.title}).waitFor();
  assert.equal(await guest.getByText('分享链接 · 仅浏览',{exact:false}).count(),1);
  assert.equal(await guest.getByRole('button',{name:'添加安排'}).count(),0);
  assert.deepEqual(await guest.evaluate(()=>[localStorage.length,sessionStorage.length]),[0,0]);
  await guest.getByRole('button',{name:'保存到我的旅行'}).click();
  await guest.getByRole('button',{name:'保存行程'}).click();
  assert.equal(await guest.getByRole('link',{name:'去登录'}).getAttribute('href'),'/account.html?return=travel-share#share='+token);
  await guest.getByRole('dialog').getByRole('button',{name:'关闭',exact:true}).last().click();
  validLink=false;await guest.reload();await guest.getByText('这个行程链接不存在或已失效', {exact:false}).waitFor();
  validLink=true;online=true;actor=friend;
  await guest.reload();await guest.getByRole('button',{name:'保存到我的旅行'}).click();
  await guest.getByRole('button',{name:'保存行程'}).click();
  await guest.waitForURL(base+'/travel.html?trip='+trip);
  await guest.getByRole('heading',{name:summary.title}).waitFor();
  assert.equal(await guest.getByRole('button',{name:'添加安排'}).count(),0);
  await guest.close();actor=owner;

  const key='bowen:travel:v1:'+owner+':'+trip;
  const cached=()=>page.evaluate(k=>JSON.parse(localStorage.getItem(k)),key);
  const prior=await cached();delay=500;getStatus='network';
  await page.reload();await page.getByText('正在刷新 · 当前显示本机缓存').waitFor();
  assert.equal(await page.getByRole('button',{name:'添加安排'}).count(),0);
  await page.getByText('暂未同步', {exact:false}).waitFor();assert.equal((await cached()).until,prior.until);
  getStatus='ok';await page.reload();await page.getByRole('button',{name:'添加安排'}).waitFor();
  assert.ok((await cached()).until>prior.until);
  await page.evaluate(k=>{const row=JSON.parse(localStorage.getItem(k));row.until=Date.now()-1;localStorage.setItem(k,JSON.stringify(row));},key);
  await page.reload();await page.getByText('正在加载行程…').waitFor();
  assert.equal(await page.getByRole('heading',{name:summary.title}).count(),0);
  await page.getByRole('button',{name:'添加安排'}).waitFor();
  getStatus='missing';await page.reload();await page.getByText('找不到这个行程', {exact:false}).waitFor();assert.equal(await cached(),null);
  getStatus='ok';delay=0;await page.reload();await page.getByRole('heading',{name:summary.title}).waitFor();delay=450;actor=friend;
  await page.reload();await page.getByText('正在加载行程…').waitFor();
  assert.equal(await page.getByRole('heading',{name:summary.title}).count(),0);
  await page.getByRole('heading',{name:summary.title}).waitFor();assert.equal(await page.getByRole('button',{name:'添加安排'}).count(),0);
  await page.goto(base+'/travel.html');await page.getByRole('button',{name:'输入邀请码'}).click();
  await page.getByLabel('好友发来的六位邀请码').fill('123456');await page.getByRole('button',{name:'加入行程'}).click();
  await page.waitForURL(base+'/travel.html?trip='+trip);
  await page.getByRole('heading',{name:summary.title}).waitFor();assert.equal(ops.find(o=>o.op==='join').p.code,'123456');
  online=false;await page.reload();await page.getByRole('link',{name:'去登录'}).waitFor();assert.equal(await page.getByRole('heading',{name:summary.title}).count(),0);
  assert.match(await page.getByRole('link',{name:'去登录'}).getAttribute('href'),new RegExp(trip));
  online=true;actor=owner;delay=0;

  await page.goto(base+'/direct-messages.html?thread='+dm);
  const chatCard=page.getByRole('link',{name:'查看旅行行程 ›'});await chatCard.waitFor();
  const [opened]=await Promise.all([page.waitForEvent('popup'),chatCard.click()]);
  assert.ok(opened.url().includes('/travel.html?trip='+trip));await opened.close();

  const mobile=await browser.newPage({viewport:{width:375,height:790},isMobile:true,hasTouch:true,deviceScaleFactor:2});
  await install(mobile);await mobile.goto(base+'/travel.html');
  const card=mobile.getByRole('heading',{name:summary.title});
  await card.waitFor();const rect=await card.boundingBox();const touch=await mobile.context().newCDPSession(mobile);
  const point={x:rect.x+20,y:rect.y+12};
  await touch.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[point]});await wait(650);
  await touch.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  await mobile.getByRole('button',{name:'删除行程'}).waitFor();
  assert.ok(await mobile.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth));
  await mobile.getByRole('button',{name:'删除行程'}).click();
  await mobile.getByRole('button',{name:'取消'}).click();
  assert.ok(!ops.some(o=>o.op==='remove_trip'));

  await page.goto(base+'/travel.html');await page.getByRole('heading',{name:summary.title}).click({button:'right'});
  await page.getByRole('button',{name:'删除行程'}).click();
  await page.getByRole('dialog').getByRole('button',{name:'删除行程'}).click();
  await page.getByText('行程已删除。').waitFor();assert.equal(ops.find(o=>o.op==='remove_trip').p.id,trip);
  await page.getByRole('button',{name:'新建行程'}).click();await page.getByLabel('行程名称').fill('再出发');
  await page.getByRole('button',{name:'创建行程'}).click();await page.getByRole('heading',{name:summary.title}).waitFor();
  assert.equal(ops.find(o=>o.op==='create').p.title,'再出发');
  console.log('Web itinerary passed desktop Chrome + mobile Chromium touch; API fixture (not live production).');
 }finally{await browser.close();server.close();}
})().catch(e=>{console.error(e);process.exitCode=1;server.close();});
