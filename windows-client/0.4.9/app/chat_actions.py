"""Native Qt message context menu, quoting and guarded mutations."""
from datetime import datetime, timezone
from PySide6.QtCore import Qt, QObject, QEvent
from PySide6.QtWidgets import QApplication, QInputDialog, QMenu, QMessageBox, QWidget
from native_ui import button, panel, wrap
from PySide6.QtWidgets import QHBoxLayout
import avatar_voice

def outgoing(row):
    return bool(row.get('mine') or row.get('direction') in ('outgoing','out','sent'))


FIELDS=('reply_to_id','reply_preview','edited_at','recalled_at')
RECALLED='消息已撤回'


def enrich(source):
    values={k:source[k] for k in FIELDS if isinstance(source.get(k),str) and source[k]}
    target=source.get('_local_only')
    if target is True:values['_local_only']=True
    return values


def choose(current, incoming):
    # A delayed poll must not resurrect a retracted message or overwrite a fresh edit.
    if not current:return incoming
    if current.get('recalled_at') and not incoming.get('recalled_at'):return current
    def date(row):
        try:return datetime.fromisoformat((row.get('edited_at') or '').replace('Z','+00:00')).timestamp()
        except (ValueError,TypeError,OSError):return 0
    if not incoming.get('recalled_at') and date(current)>date(incoming):return current
    return incoming


def plain(row):
    if row.get('recalled_at'):return ''
    v=avatar_voice.metadata(row)
    if v:return str(v.get('transcript',''))
    if row.get('transfer') or row.get('attachment_type') or row.get('body') in ('[照片]','[图片]','[转账]','[语音]') or str(row.get('body') or '').lstrip().startswith('[['):return ''
    return str(row.get('body') or '')


def quote(row):
    if row.get('recalled_at'):return RECALLED
    if avatar_voice.metadata(row):return '[语音]'
    if row.get('transfer'):return '[转账]'
    return ' '.join((row.get('body') or '').split())[:120]


def controls(app, layout):
    app.message_quote=None
    app.message_mutations=set()
    app.recall_drafts={}
    widget,row=panel('BubbleIn',QHBoxLayout)
    row.setContentsMargins(9,2,4,2);row.setSpacing(5)
    app.quote_label=wrap('','Muted')
    row.addWidget(app.quote_label,1)
    close=button('×',lambda: clear_quote(app),'ChromeButton')
    close.setAccessibleName('取消引用');close.setFixedSize(24,24);row.addWidget(close)
    app.quote_widget=widget;widget.hide();layout.addWidget(widget)


def clear_quote(app):
    app.message_quote=None
    app.quote_widget.hide()


def start_reply(app,row):
    preview=quote(row)
    app.message_quote=(row['id'],preview)
    app.quote_label.setText('回复：'+preview)
    app.quote_widget.show();app.editor.setFocus()


def _menu(app,widget,point,row,route,view_epoch):
    if app.active!=route or row.get('recalled_at'):return
    menu=QMenu(app)
    snapshot=plain(row)
    if snapshot.strip():menu.addAction('复制消息',lambda:QApplication.clipboard().setText(snapshot))
    if not row.get('delivery'):
        if not row.get('transfer'):
            def reply():
                if app.active!=route or app.view_epoch!=view_epoch or not app.editor.isEnabled():return
                live=next((m for m in app.messages if m.get('id')==row['id']),None)
                if live and not live.get('recalled_at'):start_reply(app,live)
            reply_action=menu.addAction('引用回复',reply)
            reply_action.setEnabled(app.editor.isEnabled())
        if outgoing(row) and not row.get('transfer') and not row.get('attachment_type') and snapshot.strip():
            if menu.actions():menu.addSeparator()
            menu.addAction('编辑',lambda:app.change_chat_message(row,'edit'))
            menu.addAction('撤回',lambda:app.change_chat_message(row,'recall'))
    if menu.actions():
        menu.exec(widget.mapToGlobal(point))
    menu.deleteLater()


class BubbleMenu(QObject):
    """Handle the native context event on the bubble and child controls."""
    def __init__(self, app, bubble, row):
        super().__init__(bubble)
        self.app=app;self.row=row;self.route=app.active;self.view_epoch=app.view_epoch

    def eventFilter(self, widget, event):
        if event.type()==QEvent.Type.ContextMenu:
            if self.view_epoch==self.app.view_epoch:
                _menu(self.app,widget,event.pos(),self.row,self.route,self.view_epoch)
            event.accept()
            return True
        return super().eventFilter(widget,event)


def bind_bubble(app,bubble,row):
    listener=BubbleMenu(app,bubble,row)
    bubble._message_menu=listener
    for widget in [bubble,*bubble.findChildren(QWidget)]:
        widget.installEventFilter(listener)


def prepare(app,row,action):
    if action=='edit':
        text,ok=QInputDialog.getMultiLineText(app,'编辑消息','消息内容',plain(row))
        text=text.strip()
        if not ok or not text or text==plain(row):return None
        limit=12000 if app.active and app.active[0]=='ai' else 1000
        if len(text)>limit or '\0' in text or text.startswith('[[') or text in ('[照片]','[图片]','[转账]','[语音]'):
            app.hint.setText(f'请填写 1–{limit} 字的普通文字。');return None
        return text
    answer=QMessageBox.question(app,'撤回消息','撤回后，聊天里会显示「消息已撤回」。确认撤回？')
    return '' if answer==QMessageBox.StandardButton.Yes else None


def changed_locally(row,action,text):
    now=datetime.now(timezone.utc).isoformat(timespec='milliseconds')
    result=dict(row,body=RECALLED if action=='recall' else text)
    result['recalled_at' if action=='recall' else 'edited_at']=now
    return result


def open_search(app):
    search=getattr(app,'chat_find',None)
    return bool(app.active and app.active[0]=='thread' and search and not search.isHidden() and search.query.text().strip())
