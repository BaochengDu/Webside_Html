"""Exercise the real chat and Moments panes with an offline transport."""
import json
import os
import sys
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
from PySide6.QtCore import QPoint, QTimer, Qt
from PySide6.QtGui import QContextMenuEvent
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QLabel, QMenu, QPushButton
from main import App, DM, SOCIAL

app = QApplication.instance() or QApplication([])
ts = "2026-12-12T10:08:00+08:00"
thread = dict(id="chatroom", username="alice", nickname="Alice", can_send=True)
own = dict(id="own", body="Edited my message", created_at=ts, edited_at=ts, mine=True)
other = dict(id="peer", body="Quoted you", created_at=ts, reply_to_id="own")
recall = dict(id="undo", body="Hidden", created_at=ts, recalled_at=ts)
remote_source = dict(id="quoted-remote", body="Reply citing older history", created_at="2026-12-12T10:09:00+08:00",
                     reply_to_id="older-target", reply_preview="Earlier on another device")
remote_target = dict(id="older-target", body="Earlier on another device", created_at="2026-12-12T10:01:00+08:00")
filler = [dict(id=f"filler-{n:02}",body=f"Intermediate {n}",created_at=ts) for n in range(45)]
cached = dict(items=[dict(id="old-cache", type="moment_like", post_id="p1",
                          nickname="Old", created_at=ts, unread=True)])
notice = dict(id="seen", type="moment_like", post_id="p2",
              nickname="Alice", created_at=ts, unread=True)
notice2 = dict(notice, id="seen2", type="mention")

class Offline:
    def __init__(self):
        self.saved = {"read:moment-notices": json.dumps(cached).encode()}
        self.notice_feed = dict(items=[notice], unread_count=2, has_more=True)
        self.acknowledged = [];self.history_reads=[];self.mutations=[]
        self.ack_remaining = 1

    def get_private(self, owner, key):
        return self.saved.get(key)

    def save_private(self, owner, key, value):
        self.saved[key] = value

    def call(self, path, query=None, body=None, **kwargs):
        if path == DM and body and body.get('action') not in ('read','presence'):
            self.mutations.append(body)
        if path == DM and query and (query.get("thread") or query.get("ai_sessions")):
            if query.get("before"):
                self.history_reads.append(query)
                return dict(thread=thread,messages=[remote_target],has_more=False)
            return dict(thread=thread, messages=[own, other, recall, remote_source, *filler])
        if path == SOCIAL and body and body.get("action") == "ack":
            self.acknowledged.extend(body["ids"])
            return dict(unread_count=self.ack_remaining)
        if path == SOCIAL and query.get("view") == "moment_notices":
            return self.notice_feed
        if path == SOCIAL and query.get("view") == "inbox":
            return dict(counts=dict(dm=0, follow=0, moments=2))
        return dict(items=[])

    def rpc(self, *args, **kwargs):
        return dict(items=[])

api = Offline()
window = App(api, autoplay=False)
window.timer.stop()
window.fast_chat_timer.stop()
window.show()
window.owner = dict(username="tester", nickname="Tester")
window.avatar = lambda *_: None
jobs = []
window.job = lambda action, done, *args, **kwargs: jobs.append((action, done))

def complete(idx=0):
    call, done = jobs.pop(idx)
    done(call(), None)
    app.processEvents()

window.open_thread("chatroom")
complete()
app.processEvents()
rows = dict(window._chat_widgets)
assert "消息已撤回" in [l.text() for l in rows["undo"].findChildren(QLabel)]
quoted = rows["peer"].findChild(QLabel, "ChatQuote")
assert quoted is not None and "Edited my message" in quoted.text()
edited = next(l for l in rows["own"].findChildren(QLabel) if l.text() == "已编辑")
assert edited.parentWidget().objectName() == "BubbleOut"
assert edited.parentWidget().layout().itemAt(0).layout().itemAt(1).widget() is edited

menus = []
def trigger_reply():
    menu = QApplication.activePopupWidget()
    if not isinstance(menu,QMenu):return
    labels = [a.text() for a in menu.actions()]
    menus.append(labels)
    action = next((a for a in menu.actions() if a.text() == "引用回复" and a.isEnabled()),None)
    if action:action.trigger()
    menu.close()

for ident in ("own", "peer"):
    child = next(l for l in rows[ident].findChildren(QLabel) if l.text() in ("Edited my message", "Quoted you"))
    point = child.rect().center()
    QTimer.singleShot(0, trigger_reply)
    QApplication.sendEvent(child, QContextMenuEvent(QContextMenuEvent.Reason.Mouse, point, child.mapToGlobal(point)))
    assert window.message_quote[0] == ident
    assert not window.quote_widget.isHidden()
assert "编辑" in menus[0] and "撤回" in menus[0]
assert "编辑" not in menus[1] and "撤回" not in menus[1]

def click_quote(label):
    window.scroll.ensureWidgetVisible(label)
    app.processEvents()
    QTest.mouseClick(label, Qt.MouseButton.LeftButton, pos=QPoint(12,label.height()//2))
    app.processEvents()

click_quote(quoted)
assert window._quote_highlight and window._quote_highlight[0] is edited.parentWidget()
assert not api.history_reads and not api.mutations
remote_quote=rows["quoted-remote"].findChild(QLabel,"ChatQuote")
saved_draft="Do not touch the draft"
window.editor.setPlainText(saved_draft)
jobs.clear()
click_quote(remote_quote)
assert "正在查找" in window.hint.text()
assert len(jobs)==1
complete()
assert api.history_reads[0]["prior"] == "quoted-remote"
assert api.history_reads[0]["thread"] == "chatroom"
assert not api.mutations and window.editor.toPlainText() == saved_draft
target=dict(window._chat_widgets)["older-target"]
assert window._quote_highlight[0].parentWidget() is target
assert "#d6a928" in window._quote_highlight[0].styleSheet()
in_view=target.mapTo(window.scroll.viewport(),QPoint(0,0)).y()
assert 0<=in_view<window.scroll.viewport().height(), in_view
QTest.qWait(1800)
assert window._quote_highlight is None

# The AI pane has no “load earlier” button, but supports the same scoped lookup.
window.ai_threads["support"]=[remote_source]
window.open_ai("support")
app.processEvents()
jobs.clear()
ai_quote=dict(window._chat_widgets)["quoted-remote"].findChild(QLabel,"ChatQuote")
click_quote(ai_quote)
complete()
assert api.history_reads[-1]["peer"]=="help" and api.history_reads[-1]["ai_sessions"]==1
assert "older-target" in dict(window._chat_widgets) and window._quote_highlight
window.jump_to_quote(dict(remote_source,reply_to_id="gone"))
complete()
assert "可能已过期" in window.hint.text()
assert not api.mutations

jobs.clear()
window.switch("discover")
window.set_moment_unread(2)
window.refresh_rows()
window.moments()
app.processEvents()
assert window._moment_bell_dot.isVisible()
assert window.moment_badge.isVisible()
jobs.clear()
window._moment_bell_dot.parentWidget().click()
assert not api.acknowledged  # Cached unread events cannot be acknowledged.
assert len(jobs) == 1
complete()  # Fetch latest and render it before acknowledging.
assert len(jobs) == 1 and not api.acknowledged
complete()
assert api.acknowledged == ["seen"]
assert window.badges["moments"] == 1
assert window.moment_badge.isVisible()
api.notice_feed = dict(items=[notice2], unread_count=1)
api.ack_remaining = 0
# A poll started before ACK may still deliver an old unread count afterward.
window.tick()
poll_action, poll_done = jobs.pop(0)
old_inbox = poll_action()
jobs.clear()
load_more = next(b for b in window.right.findChildren(QPushButton)
                 if b.text() == "加载更早互动")
load_more.click()
complete()
complete()
assert api.acknowledged == ["seen", "seen2"]
assert window.badges["moments"] == 0
poll_done(old_inbox, None)
app.processEvents()
assert window.badges["moments"] == 0
assert not window.moment_badge.isVisible()
window.go_back()
app.processEvents()
assert window.active == ("moments", None, None)
assert not window._moment_bell_dot.isVisible()
assert window._moment_bell_dot.parentWidget().accessibleName() == "互动消息"
print("PASS Windows real-pane offline regression: own and peer context reply, edited inside bubble, clickable loaded/older quote with temporary highlight and no send, recall, Moments badge read/clear/pagination.")
