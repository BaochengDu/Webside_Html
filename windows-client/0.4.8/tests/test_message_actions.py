"""Offline regression for message merge and native chat transport."""
import json
import os
import sys
from pathlib import Path
from types import SimpleNamespace

os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'app'))
from PySide6.QtWidgets import QApplication, QMainWindow, QWidget, QVBoxLayout
from chat_actions import controls, start_reply, clear_quote, plain, quote
from ai_chat import merge_history, context
from service import Service, ServiceError, DM

app=QApplication.instance() or QApplication([])
base=dict(id='a',body='旧内容',mine=True,created_at='2026-12-12T02:00:00+08:00')
edit=dict(base,body='修改后的内容',edited_at='2026-12-12T02:10:00+08:00')
recall=dict(edit,body='消息已撤回',recalled_at='2026-12-12T02:11:00+08:00')
by_id=lambda r:r['id']
assert merge_history([base],[],by_id,[recall])==[recall]
assert merge_history([recall],[edit],by_id)==[recall]
assert merge_history([edit],[base],by_id)==[edit]
assert not merge_history([],[],by_id,[edit])
assert not context([recall],'new')
assert plain(recall)=='' and quote(recall)=='消息已撤回'

window=QMainWindow();root=QWidget();window.setCentralWidget(root)
layout=QVBoxLayout(root)
class TestEditor:
    def setFocus(self):self.focused=True
window.editor=TestEditor()
controls(window,layout)
assert window.quote_widget.isHidden()
start_reply(window,edit)
assert window.message_quote==('a','修改后的内容')
assert window.quote_label.text()=='回复：修改后的内容'
assert not window.quote_widget.isHidden()
clear_quote(window);assert window.quote_widget.isHidden()

svc=Service.__new__(Service)
svc.jar=SimpleNamespace(snapshot=lambda:[SimpleNamespace(name='__Host-bowen-cloud',value='test-access'),SimpleNamespace(name='refresh',value='never-copied')])
svc.call=lambda *a,**k:'fallback'
requests=[]
def exchange(opener,req,raw,timeout):
    requests.append(req)
    if len(requests)==2:raise ServiceError('expired',401)
    return {'messages':[]}
svc._exchange=exchange
assert svc.chat_read(DM,{'thread':'t'})=={'messages':[]}
assert requests[0].get_header('Cookie')=='__Host-bowen-cloud=test-access'
assert svc.chat_read(DM,{'thread':'t'})=='fallback'
svc._exchange=lambda opener,req,raw,timeout:requests.append(req)
svc._snapshot_opener=lambda:None
svc.record_ai_history('avatar',[dict(base,reply_to_id='m',reply_preview='仅供本地'),recall])
assert json.loads(requests[-1].data)==dict(peer='avatar',id='a',mine=True,body='旧内容',reply_to_id='m')
print('PASS Windows message actions: composer quote, stale persistence, scoped polling and AI reply wire.')

