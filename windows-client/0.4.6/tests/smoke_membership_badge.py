"""Actual own-profile Qt entry point with deferred server fixtures."""
from datetime import datetime,timedelta,timezone
from threading import Event
import sys
import unittest
from unittest.mock import patch

from PySide6.QtTest import QTest
from PySide6.QtWidgets import QLabel
from main import App
from service import ServiceError
from smoke_account_ai import API, spin

class MemberAPI(API):
    def __init__(self,initial):
        super().__init__();self.members=initial
        self.member_gate=Event();self.count_gate.set()
    def rpc(self,action,**args):
        if action=='membership_status':
            assert not args,'Membership RPC must query only the authenticated caller.'
            self.requests.append(('membership',action,args))
            data=self.members
            if not self.member_gate.wait(3):raise AssertionError('test gate')
            if isinstance(data,ServiceError):raise data
            return data
        return super().rpc(action,**args)

class OwnProfileBadge(unittest.TestCase):
    def setUp(self):
        self.qt_exceptions=[]
        hook=patch.object(sys,'excepthook',lambda *error:self.qt_exceptions.append(error))
        hook.start();self.addCleanup(hook.stop)
        self.api=MemberAPI({'member':True,'permanent_member':True})
        self.app=App(self.api,autoplay=False)
        self.app.timer.stop();self.app.fast_chat_timer.stop()
        self.app.owner={'username':'owner','nickname':'Own profile','member':True,'permanent_member':True}
        self.app.avatar=lambda *_:None
        self.app.show()
    def tearDown(self):
        self.api.member_gate.set();self.api.count_gate.set()
        spin(lambda:not self.app.jobs and not self.app.pool.activeThreadCount())
        self.app.hide();self.app.deleteLater();QTest.qWait(10)
        self.assertEqual(self.qt_exceptions,[])
    def visible_badges(self):
        return [w.text() for w in self.app.findChildren(QLabel) if w.isVisible() and w.objectName()=='MembershipBadge']

    def test_own_profile_renders_foreground_membership_after_server(self):
        self.app.my_page()
        spin(lambda:any(x[0]=='membership' for x in self.api.requests))
        spin(lambda:self.visible_badges()==['会员 · 永久'])
        self.api.member_gate.set()
        spin(lambda:self.visible_badges()==['会员 · 永久'])
        self.assertTrue('QLabel#MembershipBadge' in self.app.styleSheet())

    def test_endpoint_first_still_visible_after_profile_rebuild(self):
        self.app.owner.pop('member')
        self.api.count_gate.clear()
        self.api.member_gate.set()
        self.app.my_page()
        spin(lambda:any(x[0]=='membership' for x in self.api.requests))
        spin(lambda:self.visible_badges()==['会员 · 永久'])
        self.api.count_gate.set()
        spin(lambda:not self.app.jobs)
        self.assertEqual(self.visible_badges(),['会员 · 永久'])

    def test_finite_membership_and_signed_in_nonmember(self):
        expires=datetime.now(timezone.utc)+timedelta(days=19)
        self.api.members={'member':True,'permanent_member':False,'expires_at':expires.isoformat()}
        self.api.member_gate.set()
        self.app.my_page()
        spin(lambda:self.visible_badges()==['会员 · '+expires.astimezone().date().isoformat()+' 到期'])
        self.api.members={'member':False,'permanent_member':True}
        self.app.my_page()
        spin(lambda:not self.app.jobs)
        self.assertEqual(self.visible_badges(),[])

    def test_live_member_fallback_survives_endpoint_error(self):
        self.api.members=ServiceError('临时无法验证',503)
        self.app.owner.update(member=True,permanent_member=False,expires_at='2099-01-01T00:00:00Z')
        self.app.my_page()
        spin(lambda:self.visible_badges()==['会员'])
        self.api.member_gate.set()
        spin(lambda:not self.app.jobs)
        self.assertEqual(self.visible_badges(),['会员'])

    def test_snapshot_or_role_alone_cannot_claim_membership(self):
        self.api.members=ServiceError('临时无法验证',503)
        self.app.owner={'username':'owner','role':'owner','nickname':'Owner','is_member':True}
        self.app.my_page()
        self.assertEqual(self.visible_badges(),[])
        self.api.member_gate.set()
        spin(lambda:not self.app.jobs)
        self.assertEqual(self.visible_badges(),[])

    def test_nonmember_profile_never_requests_own_status(self):
        self.api.member_gate.set()
        self.app.open_profile('alice')
        spin(lambda:not self.app.jobs)
        self.assertFalse(any(x[0]=='membership' for x in self.api.requests))
        self.assertEqual(self.visible_badges(),[])

    def test_peer_visit_shows_expiry_and_server_confirmed_owner(self):
        original=self.api.call
        for target, packet, expected, owner in [
            ('alice',{'is_member':True,'membership':{'permanent':False,'expires_on':'2099-09-07'}},['会员 · 2099-09-07 到期'],False),
            ('bowen',{'is_member':True,'membership':{'permanent':True,'expires_on':None},'is_site_owner':True},['会员 · 永久'],True),
            ('spoof',{'is_member':False,'is_site_owner':'true'},[],False),
        ]:
            def call(path,query=None,body=None,**kwargs):
                d=original(path,query,body,**kwargs)
                if query and query.get('member_detail')==1:
                    return {**d,'username':target,**packet}
                return d
            self.api.call=call
            self.app.open_profile(target)
            spin(lambda:not self.app.jobs)
            self.assertEqual(self.visible_badges(),expected)
            self.assertEqual([w.text() for w in self.app.findChildren(QLabel)
                              if w.isVisible() and w.objectName()=='SiteOwnerBadge'], ['站长'] if owner else [])
        self.assertFalse(any(x[0]=='membership' for x in self.api.requests))

    def test_account_change_drops_previous_membership_result(self):
        self.app.my_page()
        spin(lambda:any(x[0]=='membership' for x in self.api.requests))
        self.app.reset()
        self.app.owner={'username':'tester','nickname':'Different user'}
        self.api.members={'member':False}
        self.app.my_page()
        self.api.member_gate.set()
        spin(lambda:not self.app.jobs)
        self.assertEqual(self.visible_badges(),[])

if __name__=='__main__':unittest.main()
