"""Windows-native chat pacing/audio delivery and account scope, without a live API."""
import base64
from threading import Event
import unittest
from unittest.mock import patch

from PySide6.QtTest import QTest
from PySide6.QtWidgets import QLabel, QWidget

import avatar_voice
import smoke_account_ai as fixture
from smoke_account_ai import spin


class Voice(unittest.TestCase):
    buttons=fixture.Native.buttons
    labels=fixture.Native.labels
    send=fixture.Native.send

    def setUp(self):
        fixture.Native.setUp(self)
        self.voice_started = Event()
        self.release_voice = Event()
        self.release_voice.set()
        self.voice_calls = []
        self.api.avatar_voice = self.voice
        self.api.model_gate.set()
        self.api.ai_call = lambda *_,**__: {'reply':'第一句。第二句！'}
        self.a.open_ai('avatar')

    def tearDown(self):
        self.release_voice.set()
        fixture.Native.tearDown(self)

    def voice(self,kind,pick):
        self.voice_calls.append((kind,pick))
        self.voice_started.set()
        assert self.release_voice.wait(4)
        return {'transcript':'对了，今天过得怎么样？','duration_ms':1150,
                'mime':'audio/mpeg','audio_b64':base64.b64encode(b'ID3fixture').decode()}

    def test_units(self):
        self.assertEqual(avatar_voice.chunks('你好。今天怎么样！？'),['你好。','今天怎么样！？'])
        self.assertEqual(avatar_voice.chunks('精度 1.20 元。这样来。第三条。第四条。'),['精度 1.20 元。','这样来。','第三条。 第四条。'])
        self.assertEqual(avatar_voice.trigger('发条语音',29),'requested')
        self.assertEqual(avatar_voice.trigger('明天去哪？',30),'egg')
        self.assertIsNone(avatar_voice.trigger('别发语音',31))
        self.assertRaises(ValueError,avatar_voice.fetch,type('Bad',(),{'avatar_voice':lambda *_,**__:None})(),'egg',4)

    def test_two_bubbles_then_requested_audio_and_toggle(self):
        with patch('main.random.randint',return_value=2000),patch('main.random.uniform',return_value=0):
            self.send('发条语音呗')
            spin(lambda:'第一句。' in self.labels())
            self.assertNotIn('第二句！',self.labels())
            self.assertFalse(self.voice_started.is_set())
            QTest.qWait(1000)
            self.assertNotIn('第二句！',self.labels())
            spin(lambda:'第二句！' in self.labels())
            spin(lambda:bool(self.buttons('播放 AI 合成语音')))
            self.assertEqual(self.voice_calls[0][0],'requested')
            self.assertIn('AI 合成',self.labels())
            self.assertNotIn('对了，今天过得怎么样？',self.labels())
            toggle=self.buttons('转文字')[0]
            self.assertEqual(toggle.text(),'转')
            self.assertEqual((toggle.width(),toggle.height()),(24,24))
            self.assertEqual(toggle.accessibleName(),'转文字')
            toggle.click()
            self.assertIn('对了，今天过得怎么样？',self.labels())
            bubble=self.a.findChild(QWidget,'AvatarVoiceTranscript')
            self.assertTrue(bubble.isVisible())
            self.assertEqual(bubble.parentWidget().objectName(),'Canvas')
            label=bubble.findChild(QLabel)
            self.assertGreaterEqual(label.height(),label.heightForWidth(label.width()))
            self.buttons('转文字')[0].click()
            self.assertNotIn('对了，今天过得怎么样？',self.labels())
            self.assertTrue(self.a.ai_voice.cache)
            self.assertEqual(self.a.read_json('avatar-voice-user-count'),1)
            spin(lambda:len(self.api.history)==3)
            self.a.reset()
            self.a.owner={'username':'other'}
            self.assertIsNone(self.a.read_json('avatar-voice-user-count'))
            self.assertFalse(self.a.ai_voice.cache)

    def test_automatic_thirtieth_and_stale_navigation(self):
        self.api.ai_call=lambda *_,**__:{'reply':'回复。'}
        self.release_voice.clear()
        self.a.write_json('avatar-voice-user-count',29)
        with patch('main.random.uniform',return_value=0):
            self.send('今天天气如何')
            spin(self.voice_started.is_set)
            self.assertEqual(self.voice_calls[0][0],'egg')
            self.a.close_pane()
            self.release_voice.set()
            spin(lambda:not self.a.jobs)
        self.assertFalse(any('voice' in m for m in self.a.ai_records('avatar')))
        self.assertEqual(self.a.read_json('avatar-voice-user-count'),30)


if __name__=='__main__':
    import unittest
    unittest.main()
