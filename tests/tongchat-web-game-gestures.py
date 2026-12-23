import os, json, threading, http.server, functools
from playwright.sync_api import sync_playwright
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory='.'))
threading.Thread(target=server.serve_forever,daemon=True).start()
url=f'http://127.0.0.1:{server.server_port}/android-feature-trials/online-games.html'
room={'id':'00000000-0000-4000-8000-000000000099','game':'landlord','status':'playing','revision':3,'seat':0,'joined':3,'seats':3,'access':'private','player_names':['你','潼潼','好友'],'disconnected':[1],'forfeits':[],'hints':[[0,1],[4,5],[0]],'state':{'game':'landlord','players':3,'status':'playing','phase':'playing','turn':0,'ply':4,'bids':[3,None,None],'highestBid':3,'landlord':0,'bottom':[11,12,13],'handCounts':[8,17,17],'hand':[0,1,4,5,8,9,12,13],'lastPlay':None,'passCount':0}}
ops=[]
with sync_playwright() as pw:
 browser=pw.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH'),args=['--no-sandbox'])
 page=browser.new_page(viewport={'width':430,'height':900},device_scale_factor=1,has_touch=True)
 errors=[];page.on('pageerror',lambda e:errors.append(str(e)))
 def intercept(route):
  body=route.request.post_data_json;ops.append(body)
  if body['action']=='resign':
   route.fulfill(json={**room,'forfeits':[0]})
  else:route.fulfill(json=room)
 page.route('**/api/online-games',intercept)
 page.goto(url)
 page.locator('.land-hand').wait_for()
 assert '掉线' in page.locator('.land-opponents').inner_text()
 cards=page.locator('.land-hand .land-card')
 a=cards.nth(0).bounding_box();b=cards.nth(2).bounding_box()
 page.mouse.move(a['x']+2,a['y']+35);page.mouse.down();page.mouse.move(b['x']+3,b['y']+35,steps=9);page.mouse.up()
 assert page.locator('.land-hand .land-card[aria-pressed=true]').count()==3
 page.get_by_role('button',name='提示').click()
 assert page.locator('.land-hand .land-card[aria-pressed=true]').evaluate_all('(nodes)=>nodes.map(x=>Number(x.dataset.card))')==[0,1]
 page.get_by_role('button',name='提示').click()
 assert page.locator('.land-hand .land-card[aria-pressed=true]').evaluate_all('(nodes)=>nodes.map(x=>Number(x.dataset.card))')==[4,5]
 if os.getenv('TONGCHAT_QA_SCREENSHOT'): page.screenshot(path=os.environ['TONGCHAT_QA_SCREENSHOT'],full_page=True)
 page.get_by_role('button',name='返回大厅').click()
 page.get_by_role('button',name='继续游戏').click()
 assert not any(x['action']=='resign' for x in ops)
 page.get_by_role('button',name='返回大厅').click()
 page.get_by_role('button',name='确认退出并判负').click()
 page.locator('#lounge').wait_for()
 assert sum(x['action']=='resign' for x in ops)==1
 assert not errors,errors
 print('Web QA passed: resume, offline seat, drag selection, hint cycling, cancel/confirm resignation, no browser errors.')
 browser.close()
server.shutdown()
