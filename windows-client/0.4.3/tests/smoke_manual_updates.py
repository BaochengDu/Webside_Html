"""Native settings button → signed updater controller; network/storage isolated."""
from pathlib import Path
from threading import Event
from types import SimpleNamespace
from unittest.mock import patch
import tempfile
import unittest

from PySide6.QtCore import QSettings
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QMessageBox, QPushButton
import update_client as updater
from main import APP_VERSION, App
from update_core import UpdateError, parse_manifest

QT=QApplication([])
PREFERENCES=tempfile.TemporaryDirectory()
QSettings.setDefaultFormat(QSettings.Format.IniFormat)
QSettings.setPath(QSettings.Format.IniFormat,QSettings.Scope.UserScope,PREFERENCES.name)
YES,NO=QMessageBox.StandardButton.Yes,QMessageBox.StandardButton.No

def spin(fn):
    for _ in range(250):
        if fn():return
        QTest.qWait(10)
    assert fn(), 'deadline expired'

class ManualCheck(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup)
        self.root=Path(t.name);self.chat=self.root/'chat.jsonl';self.chat.write_bytes(b'unchanged-test-data')
        self.app=App(SimpleNamespace(),autoplay=False)
        self.app.timer.stop();self.app.fast_chat_timer.stop()
        self.app.show();self.app.settings_page()
        self.calls=[];self.answers=[];self.checked=[];self.staged=[];self.spawned=[]
        def capture(kind,*args):
            self.calls.append((kind,*args[1:3]))
            return self.answers.pop(0) if kind=='question' else NO
        for name in ('question','warning','information'):
            fake=lambda *a, name=name: capture(name,*a)
            context=patch.object(QMessageBox,name,fake);context.start();self.addCleanup(context.stop)
        os_patch=patch.object(updater,'os',SimpleNamespace(name='nt'))
        os_patch.start();self.addCleanup(os_patch.stop)
        roots=patch.object(updater,'portable_root',return_value=self.root)
        roots.start();self.addCleanup(roots.stop)
        stage=patch.object(updater,'stage_package',side_effect=self.stage)
        stage.start();self.addCleanup(stage.stop)
        worker=patch.object(updater,'start_worker',side_effect=lambda *a:self.spawned.append(a))
        worker.start();self.addCleanup(worker.stop)
        self.app.quit_for_update=lambda:self.calls.append(('quit',))
        spin(lambda:any(b.isVisible() and b.text()=='检查更新' for b in self.app.findChildren(QPushButton)))

    def tearDown(self):
        self.assertEqual(self.chat.read_bytes(),b'unchanged-test-data')
        self.app.hide();self.app.deleteLater();QTest.qWait(10)

    def stage(self,root,release):
        stage=root/'isolated-staged';stage.mkdir()
        self.staged.append((stage,release.version))
        return stage

    def click(self):
        b=next(b for b in self.app.findChildren(QPushButton) if b.isVisible() and b.text()=='检查更新')
        b.click()

    def check(self,fn):
        def checked(*args):
            self.checked.append(args)
            return fn(*args)
        context=patch.object(updater,'load_update',side_effect=checked);context.start();self.addCleanup(context.stop)

    def test_latest_with_automatic_disabled(self):
        self.app.settings.setValue('updates/automatic',False)
        self.check(lambda *_:None)
        self.click()
        spin(lambda:bool(self.calls))
        self.assertIn('没有发现新版本',self.calls[0][2])
        self.assertEqual(self.checked,[(updater.RELEASE_RSA_N,APP_VERSION)])
        self.assertEqual(self.staged,[])

    def test_connection_error_is_not_a_latest_result(self):
        self.check(lambda *_:self.raise_(UpdateError('暂时无法连接更新服务。')))
        self.click();spin(lambda:bool(self.calls))
        self.assertEqual(self.calls[0],('warning','检查更新失败','暂时无法连接更新服务。'))
        self.assertEqual(self.staged,[])

    def test_invalid_signature_never_downloads(self):
        self.check(lambda n,current:parse_manifest(b'{"payload":"e30","signature":"AQ"}',n,current))
        self.click();spin(lambda:bool(self.calls))
        self.assertIn('无法验证更新签名',self.calls[0][2])
        self.assertEqual(self.staged,[])

    def test_manual_with_auto_on_still_asks_before_downloading(self):
        self.app.settings.setValue('updates/automatic',True)
        self.answers=[NO]
        self.check(lambda *_:SimpleNamespace(version='0.4.3'))
        self.click();spin(lambda:bool(self.calls))
        self.assertIn('0.4.3',self.calls[0][2])
        self.assertEqual(self.staged,[])

    def test_verified_update_requires_restart_consent_and_hands_off(self):
        self.app.settings.setValue('updates/automatic',False)
        self.answers=[YES,YES]
        self.check(lambda *_:SimpleNamespace(version='0.4.3'))
        self.click();spin(lambda:bool(self.spawned))
        self.assertEqual([r[0] for r in self.calls],['question','question','quit'])
        self.assertIn('已下载并通过校验',self.calls[1][2])
        self.assertEqual(self.spawned[0][1],APP_VERSION)

    def test_declined_restart_removes_only_staged_files(self):
        self.answers=[YES,NO]
        self.check(lambda *_:SimpleNamespace(version='0.4.3'))
        self.click()
        spin(lambda:len(self.calls)==2 and not self.staged[0][0].exists())
        self.assertEqual(self.spawned,[])

    def test_manual_promotes_already_running_background_check(self):
        gate=Event()
        self.addCleanup(gate.set)
        def slow(*_):
            assert gate.wait(3)
            return None
        self.check(slow)
        updater.update_controller(self.app,APP_VERSION).check()
        self.click();gate.set()
        spin(lambda:bool(self.calls))
        self.assertEqual(len(self.checked),1)
        self.assertEqual(self.calls[0][0],'information')

    @staticmethod
    def raise_(error):raise error

if __name__=='__main__':unittest.main()
