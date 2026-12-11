"""Exercise the native Windows window via PySide6 offscreen; no account or model network."""
from collections import defaultdict
from pathlib import Path
from threading import Event
import json
import tempfile
import unittest

from PySide6.QtCore import QSettings, QThread
from PySide6.QtWidgets import QApplication, QLabel, QPushButton
from PySide6.QtTest import QTest
from main import App
from service import DM, SOCIAL, ServiceError

QT=QApplication([])
PREFERENCES=tempfile.TemporaryDirectory()
QSettings.setDefaultFormat(QSettings.Format.IniFormat)
QSettings.setPath(QSettings.Format.IniFormat,QSettings.Scope.UserScope,PREFERENCES.name)

def spin(fn,wait=2200):
    for _ in range(wait//10):
        if fn():return
        QTest.qWait(10)
    assert fn(), 'deadline expired'

class API:
    def __init__(self):
        self.cache={}
        self.requests=[]
        self.history_gate=Event();self.history_gate.set()
        self.history_started=Event()
        self.model_gate=Event()
        self.model_started=Event()
        self.count_gate=Event()
        self.model_failures=0
        self.history=[]
        self.followers={'':['alice','bob'],'bob':['cam']}
    def get_private(self,account,key):return self.cache.get((account,key))
    def save_private(self,account,key,data):self.cache[account,key]=data
    def ai_call(self,path,body):
        self.model_started.set();self.requests.append(('model',path,body))
        if not self.model_gate.wait(4):raise ServiceError('timeout')
        if self.model_failures:self.model_failures-=1;raise ServiceError('模拟错误')
        return {'answer':'客服回复'} if path.endswith('site-help') else {'reply':'分身回复'}
    def call(self,path,query=None,body=None,**kwargs):
        query=query or {}
        self.requests.append(('api',path,query,body))
        if path==DM and query.get('ai_sessions'):
            if body:
                self.history_started.set()
                if not self.history_gate.wait(4):raise ServiceError('timeout')
                self.history.append((query,body));return {}
            return {'messages':[]}
        if path==SOCIAL:
            if query.get('view')=='my_followers':
                after=query.get('after','')
                return {'items':[{'username':p,'nickname':p.upper()} for p in self.followers[after]],'has_more':after==''}
            if query.get('network'):
                if not self.count_gate.wait(4):raise ServiceError('count timeout')
                return {'username':query['user'],'nickname':'Sample','follower_count':19,'self':query['user']=='owner','following_count':3}
            return {'posts':2,'likes':9}
        if path=='/api/friend-media':return {'items':[]}
        return {}
    def record_ai_history(self,peer,rows):
        for row in rows:self.call(DM,{'ai_sessions':1},{'peer':peer,**{k:row[k] for k in ('id','body','mine')}})
    def account(self):return {'username':'owner','balance_quanta':0}
    def rpc(self,action,**kw):
        self.requests.append(('rpc',action,kw))
        if action=='complaint_results':
            return {'items':[{'category':'complaint','subject':'安装失败','id':'ticket-1','status':'resolved','resolution_reply':'已修复，有问题再联系。'},{'category':'suggestion','subject':'不显示我'}]}
        return {}

class Native(unittest.TestCase):
    def setUp(self):
        self.api=API();self.a=App(self.api,autoplay=False)
        self.a.timer.stop();self.a.fast_chat_timer.stop()
        self.a.owner={'username':'owner','nickname':'Owner'}
        self.a.avatar=lambda *_:None
        self.a.show()
    def tearDown(self):
        self.api.history_gate.set();self.api.model_gate.set();self.api.count_gate.set()
        spin(lambda:not self.a.jobs and not self.a.pool.activeThreadCount() and not self.a.ai_pool.activeThreadCount(),3000)
        self.a.hide();self.a.deleteLater();QTest.qWait(10)
    def buttons(self,text):
        return [b for b in self.a.findChildren(QPushButton) if b.isVisible() and lookup(b)==text]
    def labels(self):
        return [label.text() for label in self.a.findChildren(QLabel) if label.isVisible()]
    def send(self,text):
        self.a.editor.setPlainText(text);self.a.send.click()
    def test_optimistic_support_and_reply_before_history_sync(self):
        self.api.history_gate.clear()
        self.a.open_ai('support');self.send('请问安装怎么办')
        self.assertEqual(self.a.editor.toPlainText(),'')
        row=self.a.ai_records('support')[0]
        self.assertEqual(row['body'],'请问安装怎么办');self.assertEqual(row['delivery'],'sending')
        self.assertNotIn('客服回复',self.labels())
        spin(lambda:'请问安装怎么办' in self.labels())
        self.assertFalse(self.a.send.isEnabled())
        spin(self.api.model_started.is_set)
        self.api.model_gate.set()
        spin(lambda:'客服回复' in self.labels())
        self.assertTrue(self.a.send.isEnabled())
        self.assertEqual(self.api.history,[])
        self.assertIn('客服回复',str(self.a.read_json('ai:support')))
        self.api.history_gate.set()
        spin(lambda:len(self.api.history)==2)
        self.assertEqual(self.api.history[0][1]['id'],row['id'])
        self.assertTrue(any(p[:2]==('model','/api/site-help') for p in self.api.requests))
    def test_retry_same_message_and_room_switch(self):
        self.api.model_failures=1
        self.a.open_ai('avatar');self.send('我在分身页')
        ident=self.a.ai_records('avatar')[0]['id']
        self.api.model_gate.set()
        spin(lambda:self.a.ai_records('avatar')[0].get('delivery')=='failed')
        self.api.model_gate.clear()
        self.buttons('发送失败，点击重试')[0].click()
        self.a.open_ai('support')
        self.api.model_gate.set()
        spin(lambda:len(self.a.ai_records('avatar'))==2)
        self.assertNotIn('分身回复',self.labels())
        self.assertEqual(self.a.ai_records('avatar')[0]['id'],ident)
        self.assertEqual(sum(1 for r in self.a.ai_records('avatar') if r['mine']),1)
        self.assertTrue(any(p[:2]==('model','/api/deepseek-avatar') for p in self.api.requests))
    def test_account_followers_cache_fresh_value_and_pagination(self):
        self.a.write_json('own-follower-count',7)
        self.a.open_profile('owner')
        spin(lambda:bool(self.buttons('查看我的粉丝列表')))
        self.assertIn('7',self.buttons('查看我的粉丝列表')[0].text())
        self.api.count_gate.set()
        spin(lambda:'19' in self.buttons('查看我的粉丝列表')[0].text())
        self.assertEqual(self.a.read_json('own-follower-count'),19)
        self.buttons('查看我的粉丝列表')[0].click()
        spin(lambda:bool(self.buttons('BOB')))
        self.assertTrue(self.buttons('查看更多'))
        self.buttons('查看更多')[0].click()
        spin(lambda:bool(self.buttons('CAM')))
        self.a.go_back()
        self.assertEqual(self.a.active,('profile','owner'))
        self.a.open_profile('someone')
        spin(lambda:'粉丝' in self.labels())
        self.assertFalse(self.buttons('查看我的粉丝列表'))
        self.a.reset();self.a.owner={'username':'other'}
        self.assertIsNone(self.a.read_json('own-follower-count'))
    def test_about_child_uses_complaint_only_route(self):
        self.a.settings_page();spin(lambda:bool(self.buttons('关于潼Chat')));self.buttons('关于潼Chat')[0].click();spin(lambda:bool(self.buttons('投诉结果')));self.buttons('投诉结果')[0].click()
        spin(lambda:'安装失败' in self.labels())
        self.assertIn('已修复，有问题再联系。',self.labels())
        self.assertNotIn('不显示我',self.labels())
        self.assertEqual(self.a.active,('complaint_results',None))
        self.assertIn(('rpc','complaint_results',{}),self.api.requests)
        self.a.go_back();self.assertEqual(self.a.active,('about',None))
        self.a.go_back();self.assertEqual(self.a.active,('settings',None))

def lookup(button):
    return button.accessibleName() or button.text()
if __name__=='__main__':unittest.main()
