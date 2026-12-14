const assert=require('node:assert/strict');
const fs=require('node:fs/promises');
const path=require('node:path');
const http=require('node:http');
const {chromium}=require('playwright-core');
const calls=[];
const units='36000000000000';
const allowed=new Set([
 '/video-subtitles.html','/subtitle-tools.js','/assistant-subtitle-paid.mjs','/credit-prices.mjs',
 '/wallet-balance.mjs','/subtitle-cloud-translate.js','/subtitle-native-asr.js','/subtitle-render.js',
 '/subtitle-tools.css','/site-theme.js','/site-theme.css'
]);
const server=http.createServer(async(req,res)=>{
 try{
  const u=new URL(req.url,'http://localhost');
  if(u.pathname==='/assistant-test'){
   res.writeHead(200,{'Content-Type':'text/html'});
   return res.end('<iframe src="/video-subtitles.html?from=assistant&widget=1" width="500" height="800"></iframe>');
  }
  if(u.pathname.startsWith('/api/')){
   const reply=(data)=>{res.writeHead(200,{'Content-Type':'application/json'});res.end(JSON.stringify(data));};
   if(u.pathname!=='/api/subtitle-translate')return reply({available:false});
   const op=u.searchParams.get('op'),style=u.searchParams.get('style');
   let data='';for await(const chunk of req)data+=chunk;
   calls.push({op,style,body:JSON.parse(data),token:req.headers['x-bowen-quote'],id:req.headers['x-bowen-request']});
   if(op==='quote')return reply({quote_token:'fixture.signed',max_quanta:style==='workbench'?'720000000000':'7200000000',
    units_per_coin:units,expires_at:new Date(Date.now()+90_000).toISOString()});
   if(op==='run')return reply({translations:['Hello']});
   throw Error('unexpected request');
  }
  if(!allowed.has(u.pathname)){res.writeHead(404);return res.end();}
  const content=await fs.readFile(path.join(__dirname,'..',u.pathname));
  res.writeHead(200,{'Content-Type':u.pathname.endsWith('.html')?'text/html; charset=utf-8':
   u.pathname.endsWith('.css')?'text/css':'application/javascript; charset=utf-8'});
  res.end(content);
 }catch(err){console.error(err);if(!res.headersSent)res.writeHead(500);res.end();}
});
(async()=>{
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 const executablePath=process.env.CHROMIUM_PATH;
 const browser=await chromium.launch({executablePath,args:['--no-sandbox','--disable-dev-shm-usage']});
 try{
  for(const standalone of [true,false]){
   const page=await browser.newPage();
   await page.route('**/*',route=>route.request().url().startsWith('http://127.0.0.1:'+server.address().port+'/')?route.continue():route.abort());
   await page.goto('http://127.0.0.1:'+server.address().port+(standalone?'/video-subtitles.html':'/assistant-test'));
   const scope=standalone?page:page.frameLocator('iframe'), before=calls.length;
   await scope.locator('#srt').setInputFiles({name:'fixture.srt',mimeType:'text/plain',
    buffer:Buffer.from('1\n00:00:01,000 --> 00:00:02,000\n好\n')});
   await scope.locator('#translate').click({timeout:5000});
   const dialog=scope.locator('#translation-confirm');
   await dialog.waitFor({timeout:5000});
   assert.match(await scope.locator('#translation-quote').innerText(),standalone?/0\.02 潼币/:/0\.0002 潼币/);
   assert.equal(calls.length,before+1);
   assert.deepEqual(calls.at(-1).body,{target:'en',counts:[[1]]});
   assert.equal(calls.at(-1).style,standalone?'workbench':null);
   await dialog.getByRole('button',{name:'返回'}).click();
   await dialog.waitFor({state:'hidden'});
   assert.equal(calls.length,before+1);
   await scope.locator('#translate').click({timeout:5000});
   await dialog.getByRole('button',{name:'确认翻译'}).click();
   await scope.getByText('已补齐 1 条译文，请校对后导出。').waitFor({timeout:5000});
   assert.equal(calls.length,before+3);
   assert.deepEqual(calls.at(-1).body,{target:'en',texts:['好']});
   assert.equal(calls.at(-1).id,calls.at(-2).id);
   assert.equal(calls.at(-1).token,'fixture.signed');
   await page.close();
  }
  console.log('PASS: standalone and assistant subtitle translation use the matching signed quote; cancel sends no text');
 }finally{await browser.close();server.closeAllConnections();server.close();}
})().catch(e=>{console.error(e);server.close();process.exitCode=1;});
