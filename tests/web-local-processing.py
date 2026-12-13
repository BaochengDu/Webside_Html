from pathlib import Path
import urllib.parse,mimetypes,io
import fitz
from PIL import Image
from playwright.sync_api import sync_playwright,expect
root=Path(__file__).resolve().parent.parent
pdf=fitz.open()
for i in range(1,5):pdf.new_page().insert_text((100,200),f"Fixture page {i}",fontsize=26)
fixture=pdf.tobytes()
draw=io.BytesIO();Image.effect_noise((640,480),80).convert('RGB').save(draw,format='PNG')
with sync_playwright() as p:
 b=p.chromium.launch(executable_path="/tmp/chromium",headless=True,args=['--no-sandbox'])
 c=b.new_context(viewport={'width':390,'height':820},is_mobile=True,has_touch=True)
 page=c.new_page();downloads=[];outside=[]
 def route(r):
  u=urllib.parse.urlparse(r.request.url)
  if u.scheme=='blob':return r.continue_()
  if u.hostname!='test.local':outside.append(r.request.url);return r.abort()
  f=root/u.path.lstrip('/')
  if f.is_file():return r.fulfill(status=200,content_type='application/javascript' if f.suffix=='.mjs' else mimetypes.guess_type(str(f))[0] or 'application/octet-stream',body=f.read_bytes())
  return r.fulfill(status=404,body='')
 c.route('**/*',route);page.on('download',lambda x:downloads.append(x))
 page.goto('http://test.local/pdf-tools.html?assist=extract&pages=4%2C2-3')
 page.locator('input[type=file]').first.set_input_files({'name':'fixture.pdf','mimeType':'application/pdf','buffer':fixture})
 page.locator('#local-preview-canvas:not([hidden])').wait_for(state='attached')
 expect(page.locator('#local-preview-status')).to_have_text('第 1 / 3 页')
 page.locator('#local-preview-next').click();expect(page.locator('#local-preview-status')).to_have_text('第 2 / 3 页')
 raw=page.evaluate("async()=>Array.from(new Uint8Array(await(await fetch(document.querySelector('#download').href)).arrayBuffer()))")
 result=fitz.open(stream=bytes(raw),filetype='pdf')
 assert [pg.get_text().strip() for pg in result]==['Fixture page 4','Fixture page 2','Fixture page 3']
 page.goto('http://test.local/image-tools.html?assist=compress&format=jpg&kb=50&w=240&h=200')
 page.locator('#batchPicker').set_input_files({'name':'photo.png','mimeType':'image/png','buffer':draw.getvalue()})
 page.locator('#batchResults img').nth(1).wait_for(state='visible')
 raw=page.evaluate("async()=>Array.from(new Uint8Array(await(await fetch(document.querySelectorAll('#batchResults img')[1].src)).arrayBuffer()))")
 im=Image.open(io.BytesIO(bytes(raw)));assert im.format=='JPEG' and im.width<=240 and im.height<=200 and len(raw)<=50000
 assert not downloads
 b.close()
 print('Web local file QA PASS: actual ordered PDF extraction and page canvas, JPEG resize/cap, no automatic download.')
