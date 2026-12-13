const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const http=require('node:http');
const fs=require('node:fs/promises');
const file=require('node:path');
const ROOT=file.resolve(__dirname,'..');
const identity=i=>'00000000-0000-4000-8000-'+String(100-i).padStart(12,'0');
const PHOTO='00000000-0000-4000-8000-000000000099';
const stamp='2026-12-12T00:00:00.032412+00:00';
const sequence=Array.from({length:11},(_,i)=>({id:identity(i),created_at:stamp,nickname:'朋友',body:'动态 '+i+'\n'+('长动态内容，确保向下逐条滚动。'.repeat(15)),likes:1,liked:true,replies:0,photos:i===0?[{id:PHOTO}]:[]}));
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const types={'.mjs':'text/javascript','.js':'text/javascript','.html':'text/html; charset=utf-8','.css':'text/css','.png':'image/png','.svg':'image/svg+xml'};
const server=http.createServer(async(req,res)=>{
 try{
  const full=file.resolve(ROOT,new URL(req.url,'http://localhost').pathname.slice(1));
  if(!full.startsWith(ROOT+file.sep))return res.writeHead(400).end();
  const content=await fs.readFile(full);
  res.writeHead(200,{'Content-Type':types[file.extname(full)]??'application/octet-stream'}).end(content);
 }catch{res.writeHead(404).end();}
});
async function run(){
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 const origin='http://127.0.0.1:'+server.address().port;
 const engine=await chromium.launch({executablePath:process.env.CHROMIUM,headless:true,args:['--no-sandbox']});
 try{
  let rows=sequence,requests=[],online=true,signedIn=true,held=0,photoLoads=0,failOnce=false;
  async function install(page){
   page.setDefaultTimeout(10000);
   await page.route('**/api/**',async route=>{
    const req=route.request(),url=new URL(req.url());
    if(url.pathname==='/api/friends'){
     if(url.searchParams.has('parent'))return route.fulfill({json:{items:[],has_more:false,signed_in:signedIn}});
     if(req.method()==='POST')return route.fulfill({json:{posted:true}});
     const prior=url.searchParams.get('prior'),start=prior?rows.findIndex(r=>r.id===prior)+1:0;
     assert.equal(url.searchParams.get('limit'),'1');if(prior)assert.equal(url.searchParams.get('before'),stamp);
     requests.push(start);
     const snapshot=rows.slice(start,start+1);
     if(!online||(failOnce&&start===5)){failOnce=false;return route.fulfill({status:503,json:{error:'连接暂时中断'}});}
     if(held&&start===0){const delay=held;held=0;await sleep(delay);}
     else await sleep(120);
     return route.fulfill({json:{items:snapshot,has_more:start+1<rows.length,media_complete:true,signed_in:signedIn}});
    }
    if(url.pathname==='/api/friend-media'&&url.searchParams.has('photo')){
     assert.equal(url.searchParams.get('thumb'),'1');photoLoads++;
     return route.fulfill({contentType:'image/svg+xml',headers:{'Cache-Control':'private, no-store'},body:'<svg xmlns="http://www.w3.org/2000/svg" width="300" height="180"></svg>'});
    }
    if(url.pathname==='/api/friend-media'&&url.searchParams.has('post'))return route.fulfill({json:{item:rows[1],signed_in:signedIn}});
    return route.fulfill({status:403,json:{}});
   });
  }
  const page=await engine.newPage({viewport:{width:800,height:480}});
  await install(page);
  const ids=()=>page.locator('#feed > .post').evaluateAll(nodes=>nodes.map(n=>n.id.slice(5)));
  const count=n=>page.waitForFunction(n=>document.querySelectorAll('#feed > .post').length===n,n);
  await page.goto(origin+'/friends.html');await count(1);
  assert.deepEqual(await ids(),[sequence[0].id]);assert.ok(requests.length<5);
  await count(5);assert.deepEqual(requests,[0,1,2,3,4]);
  await page.waitForTimeout(500);assert.equal(requests.length,5);
  assert.deepEqual(await ids(),sequence.slice(0,5).map(r=>r.id));assert.ok(photoLoads>0);

  const scroll=async i=>{
   const y=await page.locator('#post-'+sequence[i].id).evaluate(n=>Math.ceil(n.getBoundingClientRect().bottom-Math.min(140,innerHeight*.27)+8));
   assert.ok(y>0);
   await page.mouse.move(390,360);await page.mouse.wheel(0,y);
  };
  await scroll(0);await count(6);
  await page.waitForTimeout(400);assert.deepEqual(requests,[0,1,2,3,4,5]);
  await page.mouse.wheel(0,4);await page.waitForTimeout(300);assert.equal(requests.length,6);
  await scroll(1);await count(7);
  await page.mouse.wheel(0,-700);await page.waitForTimeout(300);assert.equal(requests.length,7);
  assert.deepEqual(await ids(),sequence.slice(0,7).map(r=>r.id));
  const stored=await page.evaluate(()=>Object.entries(localStorage).filter(([key])=>key.includes('moments:feed-single:')).map(([,raw])=>JSON.parse(raw)));
  assert.equal(stored.length,7);assert.ok(stored.every(x=>x.body.items[0]?.liked===false));
  assert.equal(stored.find(x=>x.body.items[0].id===sequence[0].id).body.items[0].photos[0].id,PHOTO);

  online=false;requests=[];
  await page.reload();await count(5);await page.getByText('未能刷新，显示已加载动态和本机缓存。').waitFor();
  assert.equal(requests.length,1);
  assert.equal(await page.locator('#feed .post button:has-text("点赞"):enabled').count(),0);
  assert.deepEqual(await ids(),sequence.slice(0,5).map(r=>r.id));
  await scroll(0);await count(6);
  assert.equal(await page.locator('#feed .post button:has-text("点赞"):enabled').count(),0);
  await page.evaluate(()=>{const key=Object.keys(localStorage).find(k=>k.endsWith('moments:feed-single:first'));const v=JSON.parse(localStorage.getItem(key));v.at=Date.now()-49*3600000;v.started=v.at-1;localStorage.setItem(key,JSON.stringify(v));});
  await page.reload();await page.getByText('连接暂时中断',{exact:true}).waitFor();assert.deepEqual(await ids(),[]);
  online=true;rows=sequence.slice(0,3);requests=[];await page.reload();await count(3);
  assert.deepEqual(requests,[0,1,2]);assert.equal(await page.locator('#more').isVisible(),false);

  rows=sequence;signedIn=false;requests=[];
  await page.goto(origin+'/friends.html?post='+sequence[1].id);await count(1);
  assert.deepEqual(await ids(),[sequence[1].id]);assert.deepEqual(requests,[]);
  await page.locator('#feed .post button').first().click();assert.equal(await page.locator('#needs-login').isVisible(),true);

  signedIn=true;requests=[];held=450;
  const late=await engine.newPage({viewport:{width:800,height:480}});await install(late);await late.goto(origin+'/friends.html');
  await late.waitForFunction(()=>document.readyState==='complete');
  await sleep(40);
  await late.evaluate(()=>dispatchEvent(new PageTransitionEvent('pageshow',{persisted:true})));
  await late.waitForFunction(()=>document.querySelectorAll('#feed > .post').length===5);
  await late.waitForTimeout(400);
  assert.deepEqual(await late.locator('#feed > .post').evaluateAll(nodes=>nodes.map(x=>x.id)),sequence.slice(0,5).map(x=>'post-'+x.id));
  assert.equal(requests.filter(i=>i===0).length,2);

  const mobile=await engine.newPage({viewport:{width:375,height:660},isMobile:true,hasTouch:true});
  requests=[];await install(mobile);await mobile.goto(origin+'/friends.html');
  await mobile.waitForFunction(()=>document.querySelectorAll('#feed > .post').length===5);
  assert.deepEqual(requests,[0,1,2,3,4]);
  const cdp=await mobile.context().newCDPSession(mobile);
  const send=async(type,touchPoints)=>cdp.send('Input.dispatchTouchEvent',{type,touchPoints});
  for(let attempt=0;attempt<4&&requests.length===5;attempt++){
   await send('touchStart',[{x:180,y:590}]);
   for(let y=565;y>=85;y-=20){await send('touchMove',[{x:180,y}]);await sleep(25);}
   await send('touchEnd',[]);await mobile.waitForTimeout(400);
  }
  await mobile.waitForFunction(()=>document.querySelectorAll('#feed > .post').length>=6);
  await mobile.waitForTimeout(400);
  const afterGesture=requests.length;await mobile.waitForTimeout(700);assert.equal(requests.length,afterGesture);
  console.log('Web Moments passed desktop and touch Chromium fixtures: progressive budget, down-only feed, 48h cache, login, deep-link and stale response.');
 }finally{await engine.close();}
}
run().catch(e=>{console.error(e);process.exitCode=1;}).finally(()=>server.close());
