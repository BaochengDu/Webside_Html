"""Native Qt profile entry points, driven by strict official owner flag."""
from PySide6.QtWidgets import QLabel
from smoke_account_ai import App, API, SOCIAL, spin
from PySide6.QtTest import QTest
import unittest

class ProfileAPI(API):
    def __init__(self):
        super().__init__(); self.count_gate.set()
        self.profiles={
            'bowen': {'is_site_owner': True, 'nickname': '站长本人'},
            'lookalike': {'is_site_owner': False, 'nickname': 'bowen'},
            'imposter': {'is_site_owner': 'true', 'nickname': '站长'},
            'legacy': {'nickname': 'bowen'},
        }
    def call(self,path,query=None,body=None,**kwargs):
        data=super().call(path,query,body,**kwargs)
        if path==SOCIAL and query and query.get('network'):
            return {**data, **self.profiles[query['user']], 'self': self.me==query['user']}
        return data
    def account(self):
        return {'username':self.me,'balance_quanta':0}
    def rpc(self,action,**kwargs):
        if action=='membership_status':return {'member':True,'permanent_member':True}
        return super().rpc(action,**kwargs)

class SiteOwnerProfile(unittest.TestCase):
    def setUp(self):
        self.api=ProfileAPI()
        self.app=App(self.api,autoplay=False)
        self.app.timer.stop(); self.app.fast_chat_timer.stop()
        self.app.avatar=lambda *_:None
        self.account('lookalike')
        self.app.show()
    def account(self,user):
        self.api.me=user
        self.app.owner={'username':user,'nickname':'bowen'}
    def flush(self):
        spin(lambda:not self.app.jobs and not self.app.pool.activeThreadCount())
    def tearDown(self):
        self.flush()
        self.app.hide(); self.app.deleteLater(); QTest.qWait(10)
    def labels(self,role):
        return [w.text() for w in self.app.findChildren(QLabel) if w.isVisible() and w.objectName()==role]
    def test_peer_owner_only_and_route_switch(self):
        self.app.open_profile('bowen')
        self.flush()
        self.assertEqual(self.labels('SiteOwnerBadge'),['站长'])
        self.assertEqual(self.labels('MembershipBadge'),[])
        for name in ('lookalike','imposter','legacy'):
            self.app.open_profile(name)
            self.flush()
            self.assertEqual(self.labels('SiteOwnerBadge'),[])
    def test_my_owner_and_membership_coexist(self):
        self.account('bowen')
        self.app.mine.click()
        self.flush()
        self.assertEqual(self.labels('SiteOwnerBadge'),['站长'])
        self.assertEqual(self.labels('MembershipBadge'),['会员 · 永久'])
        self.assertIn('background:#d60b39;color:#ffffff',self.app.styleSheet())
