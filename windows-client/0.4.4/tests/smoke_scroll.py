"""Qt desktop smoke: App.open_thread → DM callback → real scrollbar."""
import datetime
import unittest
from types import SimpleNamespace
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication
from main import App

QT = QApplication([])
BASE = datetime.datetime(2026, 12, 11, tzinfo=datetime.timezone.utc)


def row(n, ident=None, **data):
    return dict(id=ident or f'msg-{n}', created_at=(BASE+datetime.timedelta(seconds=n)).isoformat(), body=f'Test message {n}', **data)


class ScrollTests(unittest.TestCase):
    def setUp(self):
        self.a = App(SimpleNamespace(ai_call=lambda *_: {}), autoplay=False)
        self.a.timer.stop()
        self.a.fast_chat_timer.stop()
        self.a.owner = {'username':'me'}
        self.a.avatar = lambda *_: None
        self.a.private_get = lambda *_: None
        self.a.private_put = lambda *_: None
        self.a.read_json = lambda *_: {}
        self.a.write_json = lambda *_: None
        self.jobs = []
        self.a.job = lambda work, done, scope, **kw: self.jobs.append((scope, self.a.view_epoch, done))
        self.a.load_cards = lambda *args: None
        self.a.show()
        self.a.open_thread('one')
        self.receive([row(n) for n in range(100, 30, -1)], more=True)
        self.bar = self.a.scroll.verticalScrollBar()
        self.assertGreater(self.bar.maximum(), 100)
        self.assertEqual(self.bar.value(), self.bar.maximum())
        self.bar.setValue(100)

    def tearDown(self):
        self.a.hide()
        self.a.deleteLater()
        QTest.qWait(5)

    def receive(self, rows, *, thread='one', more=False, wait=True):
        scope, epoch, callback = self.jobs.pop(0)
        if scope!='view' or epoch==self.a.view_epoch:
            callback(dict(thread=dict(id=thread, username='alice', can_send=True, unread=0), messages=rows, has_more=more), None)
        if wait: QTest.qWait(75)

    def test_new_message_while_reading_history(self):
        self.a.poll_open_chat()
        self.receive([row(101), row(100)])
        self.assertEqual(self.bar.value(), self.bar.maximum())

    def test_duplicate_refresh_edit_and_manual_older_page_dont_jump(self):
        self.a.load_chat()
        self.receive([row(100)])
        self.assertEqual(self.bar.value(), 100)
        self.a.load_chat()
        changed = row(100)
        changed['body'] = 'An edit, not a new chat row'
        self.receive([changed])
        self.assertNotEqual(self.bar.value(), self.bar.maximum())
        self.assertLess(self.bar.value(), self.bar.maximum()-75)
        self.a.load_chat(older=True)
        self.receive([row(n) for n in range(30, 1, -1)])
        self.assertLess(self.bar.value(), self.bar.maximum()-75)

    def test_delayed_scroll_does_not_call_after_switch(self):
        self.a.load_chat()
        self.receive([row(101)], wait=False)
        calls = []
        self.a.scroll_bottom = calls.append
        self.a.open_thread('two')
        QTest.qWait(75)
        self.assertNotIn(self.bar,calls)
        self.assertEqual(calls, [self.a.scroll.verticalScrollBar()])
        self.assertEqual(self.a.active, ('thread','two'))
        self.assertEqual(self.a.messages, [])

    def test_pending_message_does_not_hide_incoming_and_ack_is_not_new(self):
        self.a.load_outbox('one')['pending']=row(1000,'pending',delivery='sending',mine=True)
        self.a.render_chat(False)
        self.bar.setValue(100)
        self.a.load_chat()
        self.receive([row(101)])
        self.assertEqual(self.bar.value(), self.bar.maximum())
        self.bar.setValue(100)
        self.a.load_chat()
        self.receive([row(1001,'pending',mine=True),row(101)])
        self.assertLess(self.bar.value(), self.bar.maximum()-75)

    def test_ai_replies_follow(self):
        self.a.open_ai('support')
        _,_,cb=self.jobs.pop(0)
        cb({'messages':[row(n,mine=bool(n%2)) for n in range(20)]},None)
        QTest.qWait(70)
        bar=self.a.scroll.verticalScrollBar()
        self.assertGreater(bar.maximum(), 100)
        bar.setValue(0)
        self.a.send_ai('test AI')
        _,_,cb=self.jobs.pop(0)
        cb('AI fixture reply',None)
        QTest.qWait(75)
        self.assertEqual(bar.value(),bar.maximum())

if __name__ == '__main__':
    unittest.main()
