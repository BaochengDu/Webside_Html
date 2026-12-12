"""Qt integration test: sidebar placement, 30-min scheduling, and explicit restart."""
from pathlib import Path
from tempfile import TemporaryDirectory
import os
import threading
from unittest.mock import patch
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
from PySide6.QtCore import Qt
from PySide6.QtGui import QMovie
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication
from main import App
from update_core import Update,UpdateError
from update_client import Updates,QMessageBox,start_window

app=QApplication([])
chosen=[]
new=Update('0.4.14','https://example.invalid/payload.zip',123,'a'*64)
class Settings:
    def __init__(self,auto):self.auto=auto
    def value(self,key,default=None,**kwargs):return self.auto if key=='updates/automatic' else default
    def setValue(self,key,value):
        if key=='updates/automatic':self.auto=value

def wait(predicate,ticks=350):
    for _ in range(ticks):
        if predicate():return
        QTest.qWait(10)
    assert predicate()
def close_windows(w,c):
    c.close();w._force_exit=True;w.close()

def test_case(root,auto):
    w=App(autoplay=False);w.timer.stop();w.fast_chat_timer.stop();w.show()
    original=w.settings;w.settings=Settings(auto);w.quit_for_update=lambda:chosen.append('quit')
    found=[];queries=[];gate=threading.Event()
    def fetch():
        queries.append(True)
        item=found[-1] if found else None
        if isinstance(item,Exception):raise item
        return item
    def stage(info):
        assert info==new
        if not gate.wait(4):raise RuntimeError()
        loc=root/'stage';loc.mkdir();return loc
    c=Updates(w,root,'0.4.13',check=fetch,stage=stage,spawn=lambda n,p:chosen.append((n,p)))
    w._tongchat_updates=c
    assert c.interval.interval()==30*60*1000 and w.update_indicator.isHidden()
    assert w.update_indicator.movie.isValid()
    notes=[]
    def ask(parent,title,detail,*_):
        notes.append(title)
        return results.pop(0)
    results=[]
    with patch.object(QMessageBox,'question',side_effect=ask),patch.object(QMessageBox,'warning') as warning:
        # Simulate one boot failure then a new check through the real timer signal.
        c.start();found.append(UpdateError('暂时无法连接'))
        wait(lambda:len(queries)==1 and not c.busy)
        assert c.interval.isActive() and w.update_indicator.isHidden() and not warning.called
        found.append(None);c.interval.timeout.emit();wait(lambda:len(queries)==2 and not c.busy)
        assert w.update_indicator.isHidden() and not notes
        found.append(new);c.interval.timeout.emit()
        wait(lambda:c.state==('downloading' if auto else 'available'))
        assert w.update_indicator.isVisible()
        assert w.update_indicator.geometry().bottom()<w.nav['gear'].geometry().top()
        assert w.update_indicator.dot.isVisible()==(not auto)
        if not auto:
            # Declining disturbs nothing; a later click can start the download.
            results.append(QMessageBox.StandardButton.Cancel)
            QTest.mouseClick(w.update_indicator,Qt.MouseButton.LeftButton)
            assert c.state=='available' and c.busy is None
            results.append(QMessageBox.StandardButton.Ok)
            QTest.mouseClick(w.update_indicator,Qt.MouseButton.LeftButton)
        assert c.state=='downloading' and not w.update_indicator.dot.isVisible()
        assert w.update_indicator.movie.state()==QMovie.MovieState.Running
        before=w.update_indicator.movie.currentFrameNumber()
        wait(lambda:w.update_indicator.movie.currentFrameNumber()!=before)
        QTest.mouseClick(w.update_indicator,Qt.MouseButton.LeftButton)
        assert c.state=='downloading' and not chosen
        gate.set();wait(lambda:c.state=='ready')
        assert not chosen and w.update_indicator.movie.state()==QMovie.MovieState.NotRunning
        assert c.staged.is_dir()
        results.append(QMessageBox.StandardButton.Cancel)
        QTest.mouseClick(w.update_indicator,Qt.MouseButton.LeftButton)
        assert c.state=='ready' and c.staged.is_dir() and not chosen
        results.append(QMessageBox.StandardButton.Ok)
        QTest.mouseClick(w.update_indicator,Qt.MouseButton.LeftButton)
        assert c.state=='installing' and chosen==[(new,root/'stage'),'quit'] and c.staged is None
        assert notes==(['更新已就绪']*2 if auto else ['发现新版本']*2+['更新已就绪']*2)
    chosen.clear()
    w.settings=original;close_windows(w,c)

with TemporaryDirectory() as d:test_case(Path(d),False)
with TemporaryDirectory() as d:test_case(Path(d),True)

# Startup displays the real application before contacting the update service.
from unittest.mock import Mock
fake=Mock()
main=object()
with patch('update_client.update_controller',return_value=fake):
    start_window(app,'0.4.13',lambda:main)
    assert app._tongchat_main is main
    fake.start.assert_called_once()
print('PASS: real window sidebar, 30-minute polling, offline fallback, red dot, animated download, ready state and only confirmed restart.')
