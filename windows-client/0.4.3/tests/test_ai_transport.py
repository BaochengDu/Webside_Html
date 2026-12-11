import concurrent.futures
import http.cookiejar
import json
from threading import Event
import unittest
from service import Service

def cookie(value):
    return http.cookiejar.Cookie(0,'__Host-bowen-cloud',value,None,False,'duyuetong.com',False,False,'/',True,True,None,True,None,None,{},False)

def token(opener):
    jar=next(h.cookiejar for h in opener.handlers if hasattr(h,'cookiejar'))
    return [(c.name,c.value) for c in jar]

class Transport(unittest.TestCase):
    def test_model_does_not_wait_for_chat_holding_its_transport(self):
        api=Service();api.jar.set_cookie(cookie('account-a'))
        started=Event();release=Event()
        def exchange(opener, req, raw, timeout):
            if '/direct-messages' in req.full_url:
                started.set();release.wait(3);return {}
            self.assertEqual(req.full_url,'https://duyuetong.com/api/site-help')
            self.assertEqual(token(opener),[('__Host-bowen-cloud','account-a')])
            return {'answer':'ok'}
        api._exchange=exchange
        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            busy=pool.submit(api.call,'/api/direct-messages')
            try:
                self.assertTrue(started.wait(1))
                model=pool.submit(api.ai_call,'/api/site-help',{'question':'test'})
                self.assertEqual(model.result(timeout=.8),{'answer':'ok'})
                self.assertFalse(busy.done())
            finally:release.set()

    def test_background_history_writes_keep_one_account(self):
        api=Service();api.jar.set_cookie(cookie('account-a'))
        seen=[]
        def exchange(opener, req, raw, timeout):
            seen.append((json.loads(req.data)['id'],token(opener)))
            api.jar.clear();api.jar.set_cookie(cookie('account-b'))
            return {}
        api._exchange=exchange
        api.record_ai_history('help',[{'id':'one','body':'x','mine':True},{'id':'two','body':'y','mine':False}])
        self.assertEqual(seen,[('one',[('__Host-bowen-cloud','account-a')]),('two',[('__Host-bowen-cloud','account-a')])])
        with self.assertRaises(ValueError):api.ai_call('/api/account-login',{})
        with self.assertRaises(ValueError):api.record_ai_history('untrusted',[])
