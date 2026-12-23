import json, threading, http.server, functools, os
from playwright.sync_api import sync_playwright
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory='qa-site'))
threading.Thread(target=server.serve_forever,daemon=True).start()
url=f'http://127.0.0.1:{server.server_port}/android-feature-trials/online-games.html?app=1&theme=light'
room={'id':'00000000-0000-4000-8000-000000000099','game':'landlord','status':'playing','revision':3,'seat':0,'joined':3,'seats':3,'access':'private','player_names':['你','潼潼','好友'],'disconnected':[1],'forfeits':[],'hints':[[0,1],[4,5],[0]],'state':{'game':'landlord','players':3,'status':'playing','phase':'playing','turn':0,'ply':4,'bids':[3,None,None],'highestBid':3,'landlord':0,'bottom':[11,12,13],'handCounts':[8,17,17],'hand':[0,1,4,5,8,9,12,13],'lastPlay':None,'passCount':0}}
ops=[]
with sync_playwright() as pw:
 browser=pw.chromium.launch(executable_path=os.environ.get('CHROMIUM_BIN') or None,args=['--no-sandbox'])
 page=browser.new_page(viewport={'width':430,'height':900},device_scale_factor=1,has_touch=True,is_mobile=True)
 errors=[];page.on('pageerror',lambda e:errors.append(str(e)))
 def intercept(route):
  if route.request.method=='GET':
   route.fulfill(json={'rows':[{'rank':1,'nickname':'测试玩家','score':1001}],'self':{'rank':1,'score':1001}});return
  body=route.request.post_data_json;ops.append(body)
  if body['action']=='resign':
   route.fulfill(json={**room,'forfeits':[0]})
  else:route.fulfill(json=room)
 page.route('**/api/online-games*',intercept)
 page.goto(url)
 page.locator('.land-hand').wait_for()
 assert '掉线' in page.locator('.land-opponents').inner_text()
 cards=page.locator('.land-hand .land-card')
 a=cards.nth(0).bounding_box();b=cards.nth(2).bounding_box()
 touch=page.context.new_cdp_session(page)
 def point(x,y):return [{'x':x,'y':y,'id':1}]
 touch.send('Input.dispatchTouchEvent',{'type':'touchStart','touchPoints':point(a['x']+2,a['y']+35)})
 for k in range(1,10):
  touch.send('Input.dispatchTouchEvent',{'type':'touchMove','touchPoints':point(a['x']+2+(b['x']-a['x']+1)*k/9,a['y']+35)})
 touch.send('Input.dispatchTouchEvent',{'type':'touchEnd','touchPoints':[]})
 assert page.locator('.land-hand .land-card[aria-pressed=true]').count()==3
 page.get_by_role('button',name='提示').click()
 assert page.locator('.land-hand .land-card[aria-pressed=true]').evaluate_all('(nodes)=>nodes.map(x=>Number(x.dataset.card))')==[0,1]
 page.get_by_role('button',name='提示').click()
 assert page.locator('.land-hand .land-card[aria-pressed=true]').evaluate_all('(nodes)=>nodes.map(x=>Number(x.dataset.card))')==[4,5]
 page.screenshot(path='/tmp/tongchat-android-overlay.png',full_page=True)
 page.evaluate('history.back()')
 page.get_by_role('button',name='继续游戏').click()
 assert not any(x['action']=='resign' for x in ops)
 page.get_by_role('button',name='返回大厅').click()
 page.get_by_role('button',name='确认退出并判负').click()
 page.locator('#lounge').wait_for()
 assert sum(x['action']=='resign' for x in ops)==1
 page.get_by_role('button',name='斗地主',exact=True).click()
 page.get_by_role('button',name='查看排行榜').click()
 page.locator('#rank-rows tr').wait_for()
 assert '测试玩家' in page.locator('#rank-rows').inner_text()
 # Android-specific invitations automatically join, and expire back through native intercepted path.
 ops.clear()
 page.goto(url+'&join=ABCDEFGHIJKL')
 page.locator('.land-hand').wait_for()
 assert ops[0]=={'action':'join','code':'ABCDEFGHIJKL'}
 page.unroute('**/api/online-games*',intercept)
 def expired(route):route.fulfill(status=404,json={'code':'missing','error':'测试邀请已失效'})
 page.route('**/api/online-games*',expired)
 page.goto(url+'&join=ABCDEFGHIJKL')
 page.wait_for_url('**/index.html?expiredInvite=ABCDEFGHIJKL')
 assert not errors,errors
 print('Android game asset QA passed: resume, offline seat, true touch drag, hint cycling, cancel/confirm resignation, top ten, native invite auto-join & expiration, no browser errors.')
 browser.close()
server.shutdown()
