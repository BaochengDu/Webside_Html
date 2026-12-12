"""Exercise Qt DM/AI ingestion, layout, selection, quote jumps and the header menu."""
import os
import sys
from datetime import datetime, timezone, timedelta
from pathlib import Path

os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'app'))
from PySide6.QtCore import QEvent,QPoint,QPointF,QTimer,Qt
from PySide6.QtGui import QContextMenuEvent,QMouseEvent
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication,QMenu
from main import App,DM,message_order
from chat_actions import SelectableMessage

app=QApplication([])
now=datetime(2026,12,12,tzinfo=timezone.utc)
def msg(i,body=None,mine=False):
    return dict(id=f'id-{i:03d}',body=body or '用于测试聊天滚动。'*10,mine=mine,created_at=(now+timedelta(seconds=i)).isoformat())
rows=[msg(i) for i in range(1,35)]
thread=dict(id='t',username='alice',nickname='Alice',can_send=True,unread=0)
class Fake:
    def __init__(self):self.private={};self.dm=rows[:];self.ai=rows[:]
    def get_private(self,owner,key):return self.private.get((owner,key))
    def save_private(self,owner,key,raw):self.private[owner,key]=raw
    def call(self,path,query=None,**kw):
        if path==DM and query:
            if query.get('thread'):return dict(thread=thread,messages=sorted(self.dm,key=message_order,reverse=True),has_more=False)
            if query.get('ai_sessions'):return dict(messages=self.ai)
        return {}
    def rpc(self,*_,**__):return {}
api=Fake();window=App(api,autoplay=False);window.show();window.activateWindow()
window.owner=dict(username='tester',nickname='Tester');window.threads=[thread];window.avatar=lambda *_:None
window.fast_chat_timer.stop();window.timer.stop()
jobs=[];window.job=lambda fn,done,*a,**kw:jobs.append((fn,done))
def finish():
    fn,done=jobs.pop(0);done(fn(),None)
    QTest.qWait(60)
def bottom():
    bar=window.scroll.verticalScrollBar()
    assert bar.maximum()>0 and bar.value()==bar.maximum(),(window.active,bar.value(),bar.maximum())
    last=window._chat_widgets[-1][1]
    assert last.mapTo(window.scroll.viewport(),last.rect().bottomLeft()).y()<=window.scroll.viewport().height()
def up():
    bar=window.scroll.verticalScrollBar()
    # Move using a native scrollbar action, the same signal as a user scroll.
    bar.triggerAction(bar.SliderAction.SliderToMinimum)
    assert bar.value()==0

window.open_thread('t');finish();jobs.clear();bottom()
up()
text='前缀🙂 ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890\n要复制这些字 后缀'
new=msg(35,text);api.dm.append(new)
window.load_chat();finish();jobs.clear();bottom()
label=dict(window._chat_widgets)[new['id']].findChild(SelectableMessage)
# Select using real drag for a simple visible substring, then test exact
# copy across Unicode, wrapping hints and an explicit line break.
QTest.mousePress(label,Qt.MouseButton.LeftButton,pos=QPoint(1,label.fontMetrics().height()//2))
QTest.mouseMove(label,QPoint(36,label.fontMetrics().height()//2))
QTest.mouseRelease(label,Qt.MouseButton.LeftButton,pos=QPoint(36,label.fontMetrics().height()//2))
assert label.hasSelectedText() and 0<len(label.clipboard_selection())<len(text)
label.setFocus()
start=label.display.index('ABC')
end=label.display.index(' 后缀')
def utf16(s):return len(s.encode('utf-16-le'))//2
label.setSelection(utf16(label.display[:start]),utf16(label.display[start:end]))
expected='ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890\n要复制这些字'
QTest.keyClick(label,Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()==expected,repr(app.clipboard().text())
def exercise(open_menu,entry,trigger=False):
    errors=[]
    def verify():
        menu=app.activePopupWidget()
        try:
            assert isinstance(menu,QMenu) and menu.objectName()=='ChatContextMenu'
            assert '::item:selected:enabled' in menu.styleSheet()
            action=next(a for a in menu.actions() if a.text()==entry)
            p=menu.actionGeometry(action).center()
            e=QMouseEvent(QEvent.Type.MouseMove,QPointF(p),QPointF(menu.mapToGlobal(p)),Qt.MouseButton.NoButton,Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier)
            QApplication.sendEvent(menu,e)
            assert menu.activeAction() is action
            if trigger:action.trigger()
        except BaseException as e:errors.append(e)
        finally:
            if isinstance(menu,QMenu):menu.close()
    QTimer.singleShot(0,verify);open_menu()
    if errors:raise errors[0]
def body_menu():
    p=label.rect().center()
    QApplication.sendEvent(label,QContextMenuEvent(QContextMenuEvent.Reason.Mouse,p,label.mapToGlobal(p)))
exercise(body_menu,'复制所选文字',True)
assert app.clipboard().text()==expected
exercise(body_menu,'复制消息',True)
assert app.clipboard().text()==text
exercise(window.options.click,'搜索聊天记录  Ctrl+F')
up();window.load_chat();finish();jobs.clear()
assert window.scroll.verticalScrollBar().value()==0,'unchanged poll should not jump'
assert window.focus_quoted_message(rows[4]['id']);QTest.qWait(70)
assert window.scroll.verticalScrollBar().value()<window.scroll.verticalScrollBar().maximum()
for peer in ('support','avatar'):
    window.open_ai(peer);finish();jobs.clear();bottom();up()
    api.ai=[*rows,msg(36,f'{peer} 新消息')]
    window._ai_poll_after=0
    window.poll_ai_chat();finish();jobs.clear();bottom()
    up()
    outgoing=msg(37,'我刚发的消息',True)
    window.ai_threads[peer]=[*window.messages,outgoing];window.draw_ai(peer)
    QTest.qWait(60);bottom();up()
    window.ai_threads[peer]=[*window.messages,msg(38,'AI 连着回复第二条')]
    window.draw_ai(peer);window.resize(950,670);QTest.qWait(60);bottom()
    api.ai=rows[:]
print('PASS real Qt: DM/AI arrival from scrolled history, delayed layout and resize, quote jump, drag + exact partial and full copy, header hover.')
