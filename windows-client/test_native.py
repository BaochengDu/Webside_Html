import sys,unittest,time
from PySide6.QtWidgets import QApplication
from PySide6.QtCore import Qt
from PySide6.QtTest import QTest
from main import App
from games import merge_line
from tools_ui import pdf_indices,srt_parse
from service import Service, ServiceError
import threading

ID='da8fd5a0-5ddc-4e62-9bf4-bb659354a222'
MID='f6158a5d-b808-44b8-8d34-bf67066d4dc0'
THREAD={'id':ID,'username':'friend','nickname':'好友','can_send':True,'online':True,'unread':2}
STAMP='2026-12-10T11:22:00Z'
class Fake:
    def __init__(self):
        self.writes=[]
    def account(self):return {'username':'demo','nickname':'测试','balance_cents':1000}
    def call(self,path,query=None,body=None,method=None,raw=False):
        query=query or {}
        if path=='/api/user-avatar':raise ServiceError('没有头像',404)
        if body:self.writes.append((path,body));return {'ok':True,'id':ID}
        if path=='/api/direct-messages':
            if query.get('thread'):return {'thread':THREAD,'messages':[{'id':MID,'created_at':STAMP,'body':'收到','mine':False}]}
            return {'items':[THREAD],'unread':2}
        if path=='/api/social-profile':
            if query.get('view')=='friends':return {'items':[dict(THREAD,thread_id=ID)]}
            if query.get('view')=='inbox':return {'counts':{'follow':1,'moments':1}}
            return {'username':query['user'],'nickname':'测试','self':query['user']=='demo'}
        if path=='/api/friends' or path=='/api/friend-media':return {'items':[]}
        raise AssertionError(path)
    def rpc(self,action,**args):return {'items':[]}

class Test(unittest.TestCase):
    def test_layout_and_flows(self):
        app=QApplication.instance() or QApplication([])
        api=Fake();win=App(api,autoplay=False);win.timer.stop();win.show()
        def wait(cond):
            for _ in range(160):
                if cond():return
                QTest.qWait(12)
            self.fail('queued UI action did not finish')
        self.assertTrue(win.windowFlags()&Qt.WindowType.FramelessWindowHint)
        self.assertEqual(win.right_stack.count(),0)
        for x in win.nav.values():self.assertEqual((x.text(),x.toolTip(),x.iconSize().width()),('','',32))
        win.signed_in(api.account());wait(lambda:bool(win.threads))
        self.assertEqual(win.chat_badge.text(),'2'); self.assertEqual(win.follow_badge.text(),'1')
        win.open_thread(ID);wait(lambda:win.send.isEnabled())
        self.assertEqual(win.thread_label.text(),'好友');self.assertEqual(win.messages[0]['body'],'收到')
        win.editor.setText('跨端测试');QTest.mouseClick(win.send,Qt.MouseButton.LeftButton)
        wait(lambda:any(b.get('action')=='send' for _,b in api.writes))
        win.nav['discover'].click()
        self.assertEqual(win.heading.text(),'发现');self.assertEqual(win.right_stack.count(),0)
        for i in range(6):
            win.choose('tool',i);self.assertEqual(win.right_stack.count(),2)
        win.close_pane()
        self.assertEqual(win.list.count(),6);self.assertEqual(win.right_stack.count(),0)
        win.my_page();wait(lambda:win.active and win.active[0]=='profile' and win.right_stack.itemAt(1).widget().layout().count()>2)
        win.reset();self.assertEqual(win.right_stack.count(),0);win.close();win.pool.waitForDone(5000)

    def test_formats(self):
        self.assertEqual(merge_line([2,2,4,4]),([4,8,0,0],12))
        self.assertEqual(pdf_indices('1,3,2,4-5',5),[0,2,1,3,4])
        self.assertEqual(srt_parse('1\n00:00:00,000 --> 00:00:02,000\n测试')[0][1],'测试')

if __name__=='__main__':unittest.main()
