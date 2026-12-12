from pathlib import Path
from tempfile import TemporaryDirectory
import os,re
from PySide6.QtCore import Qt,QTimer
from PySide6.QtWidgets import QApplication,QPushButton,QComboBox,QLineEdit,QLabel
from PySide6.QtTest import QTest
from trip_store import Store,TripError
from travel_native import Travel
import main,win_chat

class API:
    def __init__(self,store):
        self.who='bowen_demo';self.store=store;self.calls=[]
    def rpc(self,action,op,**kw):
        assert action=='travel';p=kw['p'];self.calls.append((self.who,op,p))
        s=self.store;who=self.who; ident=p.get('id')
        if op=='list':return {'status':'ok','items':s.list(who)}
        if op=='get':return {'status':'ok',**s.get(who,ident)}
        if op=='share':
            assert p['thread']=='04500000-0000-4000-8000-000000000001'
            assert re.fullmatch(r'[0-9a-f-]{36}',p['message'])
            s.share(who,ident,p['recipient'])
            return {'status':'ok'}
        if op=='role':s.role(who,ident,p['recipient'],p['role']);return {'status':'ok'}
        if op=='code':return {'status':'ok','code':s.code(who,ident)}
        if op=='join':return {'status':'ok','id':s.join(who,p['code'])}
        raise RuntimeError(op)
q=QApplication([])
def click(parent,name):
    q.processEvents()
    b=next(b for b in parent.findChildren(QPushButton) if b.isVisible() and b.text()==name)
    assert b.isEnabled()
    QTest.mouseClick(b,Qt.MouseButton.LeftButton)
    q.processEvents()

with TemporaryDirectory() as tmp:
    os.environ['LOCALAPPDATA']=tmp
    store=Store(Path(tmp)/'t.db')
    old=store.create('bowen_demo','深圳周末两日游','2027-01-05','2027-01-06')
    tid='59dda249-a068-4072-8c0b-59727e6c6a14'
    with store.db(True) as c:c.execute('update trips set id=? where id=?',(tid,old))
    store.save('bowen_demo',tid,'2027-01-05','09:30','深圳湾公园','https://uri.amap.com/search?keyword=a','集合')
    api=API(store)
    app=main.App(api=api,autoplay=False)
    app.tick=lambda:None
    app.timer.stop();app.fast_chat_timer.stop()
    app.owner={'username':'bowen_demo','nickname':'用户A'}
    app.threads=[{'id':'04500000-0000-4000-8000-000000000001','username':'friend_demo','nickname':'用户B','status':'accepted','can_send':True}]
    app.show();app.switch('discover');app.open_tool(7);q.processEvents()
    travel=app.findChild(Travel)
    assert not travel.identity.isVisible()
    click(travel,'查看行程  ›')
    assert travel.ident==tid
    results=[]
    def share_now():
        d=q.activeModalWidget()
        try:
            click(d,'生成邀请码')
            results.append(d.findChild(QLineEdit).text())
            click(d,'发送到聊天')
            opts=next(w for w in d.findChildren(QComboBox) if w.accessibleName()=='好友的编辑权限')
            opts.setCurrentIndex(1)
            click(d,'保存权限')
            click(d,'完成')
        except BaseException as e:
            results.append(e);d.reject()
    QTimer.singleShot(100,share_now)
    click(travel,'分享')
    assert len(results)==1 and re.fullmatch(r'[0-9]{6}',results[0]),results
    assert store.get('friend_demo',tid)['role']=='editor'
    assert win_chat.message_text({'body':f'[[trip:{tid}]]'})=='[旅行行程]'
    assert win_chat.trip_card_id(f'[[trip:{tid}]]')==tid
    app.session+=1;app.owner={'username':'friend_demo'};api.who='friend_demo'
    app.open_travel(win_chat.trip_card_id(f'[[trip:{tid}]]'));q.processEvents()
    QTest.qWait(120);print(api.calls[-4:],[(w.text(),w.isVisible()) for w in app.findChildren(QLabel) if "协作" in w.text() or "操作失败" in w.text()])
    assert any(w.text()=='可协作编辑' and w.isVisible() for w in app.findChildren(QLabel))
    assert any(w.text()=='＋ 添加安排' and w.isVisible() for w in app.findChildren(QPushButton))
    assert not app.statusBar().isSizeGripEnabled()
    print('PASS: production Discover route, remote request contract, share to accepted conversation, invite, grant, card open as member, single grip')
