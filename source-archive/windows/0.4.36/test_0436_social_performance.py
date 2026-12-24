"""Offline native regression for batched Moments and bounded parallel social reads."""
import os,time,json,threading,base64,tempfile
from pathlib import Path
from unittest.mock import patch
from concurrent.futures import ThreadPoolExecutor
from PySide6.QtCore import QTimer
from PySide6.QtWidgets import QApplication,QLabel,QScrollArea,QWidget,QVBoxLayout,QPushButton
from service import Service,ServiceError,CopyableCookieJar,MOMENTS,SOCIAL
from moment_stream import MomentStream,cached_page,_batch
from main import App
from http.cookiejar import Cookie

def pump(app,pred,limit=4):
    deadline=time.monotonic()+limit
    while time.monotonic()<deadline:
        app.processEvents()
        if pred():return time.monotonic()
        time.sleep(.004)
    raise AssertionError('timeout waiting for UI')

def wait_jobs(app,w):
    return pump(app,lambda: not w.jobs)

def fake_rows(n=8):
    return [{'id':f'test-{i}','username':'test_peer','nickname':'测试角色','body':f'动态 {i}', 'created_at':f'2026-12-24T10:{59-i:02d}:00Z','photos':[],'liked':False,'likes':0,'replies':0} for i in range(n)]

def claim(exp,sub='test-user',sid='test-session'):
    return 'a.'+base64.urlsafe_b64encode(json.dumps({'exp':exp,'sub':sub,'session_id':sid}).encode()).decode().rstrip('=')+'.c'

def cookie(name,value):
    return Cookie(0,name,value,None,False,'duyuetong.com',False,False,'/',True,True,int(time.time()+3600),False,None,None,{},False)

def test_transport():
    svc=Service.__new__(Service);svc.jar=CopyableCookieJar();svc.lock=threading.RLock();svc.wire_lock=threading.RLock()
    svc.jar.set_cookie(cookie('__Host-bowen-cloud',claim(int(time.time()+1200))))
    svc.jar.set_cookie(cookie('__Host-bowen-web-generation','fake-generation'))
    lock=threading.Lock();counts={'calls':0,'active':0,'peak':0};requests=[]
    def exchange(opener,req,raw,timeout):
        with lock:
            counts['calls']+=1;counts['active']+=1;counts['peak']=max(counts['peak'],counts['active']);requests.append(req)
        time.sleep(.16)
        with lock:counts['active']-=1
        return {'signed_in':True,'items':[]}
    svc._exchange=exchange
    svc.call=lambda *a,**kw: (_ for _ in ()).throw(AssertionError('did not use isolated read'))
    start=time.monotonic()
    with ThreadPoolExecutor(3) as e:list(e.map(lambda _:svc.social_read(MOMENTS,{'limit':5}),range(3)))
    elapsed=time.monotonic()-start
    assert counts['peak']==3 and elapsed<.40,(counts,elapsed)
    assert all(req.get_header('Cookie').startswith('__Host-bowen-cloud=') and 'generation' not in req.get_header('Cookie') for req in requests)
    fallback=[]
    svc._exchange=lambda *a: {'signed_in':False,'items':[]}
    svc.call=lambda *a,**kw: (fallback.append(a) or {'signed_in':True,'items':[]})
    assert svc.social_read(MOMENTS)['signed_in'] and len(fallback)==1
    svc.jar.set_cookie(cookie('__Host-bowen-cloud',claim(int(time.time()+30))))
    assert svc.social_read(MOMENTS)['signed_in'] and len(fallback)==2
    try:svc.social_read('/api/account-login')
    except ValueError:pass
    else:raise AssertionError('mutating route allowed')
    # A session changed while a read is running: reject rather than return it.
    svc.jar.set_cookie(cookie('__Host-bowen-cloud',claim(int(time.time()+1200))))
    def change(*a):
        svc.jar.set_cookie(cookie('__Host-bowen-cloud',claim(int(time.time()+1200),'other','other-session')))
        return {'signed_in':True}
    svc._exchange=change
    try:svc.social_read(MOMENTS)
    except ServiceError as e:assert e.status==409
    else:raise AssertionError('cross-account data accepted')
    print('isolated parallel GET simulated time',round(elapsed,3),'s (3 x 0.16s serial baseline 0.48s)')

class API:
    def __init__(self):
        self.wire_lock=threading.RLock();self.local={};self.lock=threading.RLock()
        self.calls=[];self.active=0;self.peak=0;self.delay=.22;self.profile_gate=threading.Event();self.profile_gate.set()
        self.rows=fake_rows()
    def get_private(self,a,k):
        time.sleep(.018)
        with self.lock:return self.local.get((a,k))
    def save_private(self,a,k,v):
        time.sleep(.018)
        with self.lock:self.local[a,k]=v
    def forget_private(self,a,k):
        with self.lock:self.local.pop((a,k),None)
    def call(self,path,query=None,body=None,method=None,raw=False,**kw):
        if path=='/api/user-avatar':return b''
        if path=='/api/friend-media' and query and query.get('mode')=='review_access':raise ServiceError('denied',403)
        raise AssertionError(('unexpected network',path,query))
    def social_read(self,path,query=None,raw=False):
        q=query or {}
        if path=='/api/user-avatar':return b''
        if path=='/api/friend-media' and q.get('mode')=='review_access':raise ServiceError('denied',403)
        with self.lock:
            self.calls.append((path,dict(q)));self.active+=1;self.peak=max(self.peak,self.active)
        try:
            if q.get('user')=='test_peer' and 'before' not in q:self.profile_gate.wait(2)
            time.sleep(self.delay)
            if path==MOMENTS:
                if q.get('parent'):return {'signed_in':True,'items':[]}
                i=0 if not q.get('prior') else next(i+1 for i,r in enumerate(self.rows) if r['id']==q['prior'])
                count=int(q.get('limit',5));return {'signed_in':True,'items':self.rows[i:i+count],'has_more':i+count<len(self.rows)}
            if path==SOCIAL and q.get('network')==1:
                return {'username':'test_peer','nickname':'测试角色','following_count':12,'follower_count':34,'self':False,'following':False,'follows_you':False}
            if path==SOCIAL:return {'username':'test_peer','nickname':'测试角色','posts':8,'likes':2,'self':False,'liked':False}
            if path=='/api/friend-media':
                return {'items':self.rows[:int(q.get('limit',12))],'has_more':True}
            raise AssertionError((path,q))
        finally:
            with self.lock:self.active-=1

def test_ui(app):
    api=API();w=App(api=api,autoplay=False);w.timer.stop();w.fast_chat_timer.stop();w.travel_cleanup.stop()
    w.owner={'username':'test_owner','nickname':'测试账号'}
    w.show();app.processEvents()
    ticks=[0];timer=QTimer();timer.setInterval(10);timer.timeout.connect(lambda:ticks.__setitem__(0,ticks[0]+1));timer.start()
    start=time.monotonic();w.moments();assert time.monotonic()-start<.10
    pump(app,lambda:any(l.text()=='动态 4' and l.isVisible() for l in w.findChildren(QLabel)))
    elapsed=time.monotonic()-start
    feed=[q for p,q in api.calls if p==MOMENTS and not q.get('parent')]
    assert len(feed)==1 and feed[0]['limit']==5,feed
    assert elapsed<.75,(elapsed,ticks)
    assert ticks[0]>=8,ticks
    wait_jobs(app,w)
    # cached warm start remains visible before a fresh batch comes back.
    api.delay=.45;api.calls.clear();start=time.monotonic();w.moments()
    pump(app,lambda:any(l.text()=='动态 4' and l.isVisible() for l in w.findChildren(QLabel)),1)
    warm=time.monotonic()-start
    assert warm<.35,warm
    wait_jobs(app,w)
    # one extra row on explicit load remains a single limit=1 request.
    btn=next(x for x in w.findChildren(QPushButton) if x.text()=='加载下一条' and x.isVisible())
    btn.click();pump(app,lambda:any(l.text()=='动态 5' and l.isVisible() for l in w.findChildren(QLabel)),2)
    assert any(p==MOMENTS and q.get('limit')==1 and q.get('prior')=='test-4' for p,q in api.calls)
    wait_jobs(app,w)
    # open a cold profile with 3 simultaneous read requests.
    api.delay=.22;api.calls.clear();api.peak=0;start=time.monotonic()
    w.open_profile('test_peer')
    pump(app,lambda:any(l.text()=='@test_peer' and l.isVisible() for l in w.findChildren(QLabel)),2)
    profile=time.monotonic()-start
    assert api.peak>=3,api.peak
    assert profile<.65,profile
    wait_jobs(app,w)
    api.calls.clear();api.delay=.55;start=time.monotonic();w.open_profile('test_peer')
    pump(app,lambda:any(l.text()=='@test_peer' and l.isVisible() for l in w.findChildren(QLabel)),1)
    cached_profile=time.monotonic()-start
    assert cached_profile<.28,cached_profile
    wait_jobs(app,w)
    # no production actions, isolated fake account.
    timer.stop();w._force_exit=True;w.close()
    print('native UI first page %.3fs, cached page %.3fs, parallel profile %.3fs, cached profile %.3fs; UI heartbeat ticks %s'%(elapsed,warm,profile,cached_profile,ticks[0]))

if __name__=='__main__':
    test_transport()
    app=QApplication([])
    test_ui(app)
