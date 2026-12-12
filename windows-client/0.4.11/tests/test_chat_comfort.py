"""Real Qt panes and menu navigation against an account-scoped fake service."""
import json
import os
import sys
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'app'))
from PySide6.QtCore import QEvent, QPoint, QPointF, QTimer, Qt
from PySide6.QtGui import QContextMenuEvent, QMouseEvent
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QLabel, QMenu, QMessageBox, QPushButton, QWidget
from main import App, DM
from dialog_chrome import Dialog
import chat_actions, conversation_menu, win_chat

app=QApplication.instance() or QApplication([])
ts='2026-12-12T10:01:00+08:00'
new_ts='2026-12-12T10:02:00+08:00'
thread=dict(id='test-thread', username='alice', nickname='Alice', can_send=True, updated_at=ts, unread=0)
short=dict(id='small',body='好',mine=True,created_at=ts)
long=dict(id='long',body='很长的消息需要自然换行。'*35,mine=False,created_at=ts,reply_to_id='small',edited_at=ts)
token=dict(id='token',body='X'*500,mine=False,created_at=ts)
latest=dict(id='latest',body='后收到的新消息',mine=False,created_at=new_ts)

class Fake:
    def __init__(self):
        self.cache={};self.deleted=[];self.posts=[];self.rows=[long,short,token]
    def get_private(self,owner,key):return self.cache.get((owner,key))
    def save_private(self,owner,key,raw):self.cache[owner,key]=raw
    def forget_private(self,owner,key):
        self.deleted.append((owner,key));self.cache.pop((owner,key),None)
    def call(self,path,query=None,body=None,**kwargs):
        if body:
            self.posts.append((path,body));return dict(id=thread['id'])
        if path==DM and query and query.get('thread')==thread['id']:
            return dict(thread=dict(thread),messages=self.rows,has_more=False)
        return dict(items=[],counts={})
    def rpc(self,*_,**__):return dict(items=[])

api=Fake()
w=App(api,autoplay=False);w.show();w.timer.stop();w.fast_chat_timer.stop()
w.owner=dict(username='tester',nickname='Tester');w.threads=[thread]
w.avatar=lambda *_:None
jobs=[];w.job=lambda fn,done,*a,**k:jobs.append((fn,done))
def finish():
    fn,done=jobs.pop(0);done(fn(),None);app.processEvents()
w.open_thread('test-thread');finish();jobs.clear()
app.processEvents()
bubbles=dict(w._chat_widgets)
def bubble(row):
    return next(c for c in row.children() if isinstance(c,QWidget) and c.objectName() in ('BubbleIn','BubbleOut'))
small,long_bubble=map(bubble,(bubbles['small'],bubbles['long']))
assert small.width()<=114 and long_bubble.width()>small.width()*2,(small.width(),long_bubble.width())
assert long_bubble.height()>small.height()*2
assert bubble(bubbles['token']).height()>small.height()*2
quoted=long_bubble.findChild(QLabel,'ChatQuote')
assert quoted is not None and '好' in quoted.text()
assert any(x.text()=='已编辑' for x in long_bubble.findChildren(QLabel))
before=long_bubble.width()
w.resize(850,600);app.processEvents()
assert long_bubble.width()<before and small.width()<=114,(long_bubble.width(),before,small.width())

def row_item():
    return next((w.list.item(i) for i in range(w.list.count())
                 if w.list.item(i).data(Qt.ItemDataRole.UserRole)==('thread','test-thread')),None)

def context_widget(widget):
    point=widget.rect().center()
    QApplication.sendEvent(widget,QContextMenuEvent(QContextMenuEvent.Reason.Mouse,point,widget.mapToGlobal(point)))

def exercise_menu(widget, callback):
    result=[]
    def run():
        menu=app.activePopupWidget()
        try:
            assert isinstance(menu,QMenu) and menu.objectName()=='ChatContextMenu'
            callback(menu)
        except BaseException as err:result.append(err)
        finally:
            if isinstance(menu,QMenu):menu.close()
    QTimer.singleShot(0,run)
    context_widget(widget)
    if result:raise result[0]

def verify_action(menu, caption):
    action=next(a for a in menu.actions() if a.text()==caption)
    assert '::item:selected:enabled' in menu.styleSheet()
    for point in (QPoint(2,2),menu.actionGeometry(action).center()):
        event=QMouseEvent(QEvent.Type.MouseMove,QPointF(point),QPointF(menu.mapToGlobal(point)),
                          Qt.MouseButton.NoButton,Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier)
        QApplication.sendEvent(menu,event)
    app.processEvents()
    assert menu.activeAction()==action,(caption,menu.activeAction().text() if menu.activeAction() else None,menu.actionGeometry(action),menu.size())
    if menu.actions().index(action)==0:
        QTest.keyClick(menu,Qt.Key.Key_Down)
        assert menu.activeAction()!=action
    action.trigger()

exercise_menu(quoted,lambda m:verify_action(m,'复制消息'))
assert app.clipboard().text()==long['body']

def row_action(caption):
    item=row_item();assert item
    row=w.list.itemWidget(item)
    button=next(x for x in row.findChildren(QPushButton) if x.objectName()=='Row')
    exercise_menu(button,lambda m:verify_action(m,caption))

row_action('置顶聊天')
assert win_chat.config(w,'alice')['pinned']
row_action('标为未读')
assert conversation_menu.record(w,'test-thread')['forced_unread']
assert win_chat.visible_unread(w,thread)==1 and w.active is None
row_action('消息免打扰')
assert win_chat.config(w,'alice')['muted'] and win_chat.nav_unread(w)==(0,1)
row_action('标为已读')
assert not conversation_menu.record(w,'test-thread').get('forced_unread') and not api.posts
thread['unread']=2
w.refresh_rows();row_action('标为已读');finish()
assert api.posts[-1]==(DM,dict(action='read',id='test-thread',message='long'))
assert win_chat.visible_unread(w,thread)==0
thread['unread']=0

# Detached windows reuse the account/service, avoid duplicate tray/inbox, and
# closing them does not quit or close the primary window.
row_action('在新窗口打开')
child=w._conversation_windows['test-thread']
assert child.api is api and child.owner==w.owner and child.active==('thread','test-thread')
assert not child.timer.isActive() and child.tray is None and not child.list.isVisible()
child.close();app.processEvents()
assert w.isVisible() and not w._conversation_windows

# Hide after a snapshot; presence/list metadata alone must not redisplay it.
w.open_thread('test-thread');finish();jobs.clear()
row_action('不显示该聊天')
assert not row_item() and not w.active
thread['updated_at']=new_ts;w.refresh_rows()
assert not row_item()
win_chat.briefs(w)['test-thread']=dict(last=latest,stamp=new_ts)
w.refresh_rows();assert row_item()

def confirm_click(caption):
    dialog=app.activeModalWidget()
    assert isinstance(dialog,Dialog)
    assert '不会删除对方或服务器上的记录' in dialog.findChild(QLabel,'DialogText').text()
    next(b for b in dialog.findChildren(QPushButton) if b.text()==caption).click()

QTimer.singleShot(100,lambda:confirm_click('取消'))
row_action('删除会话…')
assert row_item() and not api.deleted
QTimer.singleShot(100,lambda:confirm_click('删除本机会话'))
row_action('删除会话…')
assert not row_item()
assert ('tester','thread:test-thread') in api.deleted and ('tester','outbox:test-thread') in api.deleted
assert [body['action'] for _,body in api.posts]==['read']
assert not conversation_menu.allowed_rows(w,thread['id'],[short,long,latest])
assert w.read_json('thread:test-thread') is None
print('PASS real-Qt chat sizing, selected/keyboard menus, pin, read and unread, mute, detached window, hide/reappear, and local-only delete.')
