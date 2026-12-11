from datetime import datetime, timezone
from types import SimpleNamespace
import unittest

from membership import badge_text, fetch
from service import ServiceError

NOW=datetime(2030, 5, 30, tzinfo=timezone.utc)

class Membership(unittest.TestCase):
    def test_authoritative_bool_and_permanent(self):
        self.assertEqual(badge_text({'member':True,'permanent_member':True}, NOW),'会员 · 永久')
        for data in ({'member':False,'permanent_member':True},{'role':'member'},
                     {'member':'true','permanent_member':True}, {'member':1}, None):
            self.assertIsNone(badge_text(data,NOW))

    def test_finite_dates_and_unavailable_dates(self):
        self.assertEqual(badge_text({'member':True,'expires_at':'2030-06-02T12:43:57Z'},NOW),
                         '会员 · 2030-06-02 到期')
        self.assertIsNone(badge_text({'member':True,'expires_at':'2030-05-29T12:43:57Z'},NOW))
        for raw in ('never','infinity','2028-05-31',None):
            self.assertEqual(badge_text({'member':True,'expires_at':raw},NOW),'会员')

    def test_old_server_only_self_and_never_supplies_expiry(self):
        def missing(action):
            self.assertEqual(action,'membership_status')
            raise ServiceError('unknown action',400)
        old=SimpleNamespace(rpc=missing,account=lambda:{
            'username':'tester','member':True,'permanent_member':False,'expires_at':'forged'})
        self.assertEqual(fetch(old,'tester'),{'member':True,'permanent_member':False})
        self.assertIsNone(fetch(old,'other'))

    def test_never_falls_back_on_unauthorized(self):
        def stale(_):raise ServiceError('not signed in',401)
        def forbidden():self.fail('Must not resolve unauthorized membership from a fallback.')
        with self.assertRaises(ServiceError):fetch(SimpleNamespace(rpc=stale,account=forbidden),'tester')
