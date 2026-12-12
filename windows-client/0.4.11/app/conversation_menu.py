"""Native chat-list actions; visibility/deletion never touch remote records."""
from PySide6.QtCore import QEvent, QObject, Qt
from PySide6.QtWidgets import QWidget
from dialog_chrome import MessageBox as QMessageBox

import chat_actions
import win_chat
from service import DM, ServiceError

PREFS='conversation-list-state-v1'


def state(app):
    # Detached windows share the same account-local state as their owner window.
    app=getattr(app,'_conversation_owner',None) or app
    if getattr(app,'_conversation_prefs',None) is None:
        saved=app.read_json(PREFS)
        app._conversation_prefs=saved if isinstance(saved,dict) else {}
    return app._conversation_prefs


def record(app,tid):
    existing=state(app).get(tid)
    return existing if isinstance(existing,dict) else {}


def change(app,tid,**changes):
    app=getattr(app,'_conversation_owner',None) or app
    prefs=state(app)
    new=dict(record(app,tid),**changes)
    new={k:v for k,v in new.items() if v not in (None,False)}
    if new:prefs[tid]=new
    else:prefs.pop(tid,None)
    app.write_json(PREFS,prefs)


def cutoff(app,tid):
    return win_chat.sort_stamp(record(app,tid).get('local_delete_through'))


def allowed_rows(app,tid,rows):
    threshold=cutoff(app,tid)
    if not threshold:return rows
    return [m for m in rows if win_chat.sort_stamp(m.get('created_at'))>threshold]


def visible(app,thread):
    threshold=record(app,thread['id']).get('hidden_through')
    if threshold is None:return True
    # Inbox updates may be presence/profile/request changes. Reappear only
    # once actual history confirms something newer than the stored watermark.
    brief=win_chat.briefs(app).get(thread['id']) or {}
    last=brief.get('last') or {}
    return bool(last.get('id') and win_chat.sort_stamp(last.get('created_at'))>win_chat.sort_stamp(threshold))


def _refresh(app):
    primary=getattr(app,'_conversation_owner',None) or app
    primary.set_badges()
    if primary.tab=='chat':primary.refresh_rows()


def opened(app,tid):
    if record(app,tid).get('forced_unread'):
        change(app,tid,forced_unread=False)
        _refresh(app)
    r=record(app,tid)
    if r.get('hidden_through') is not None:
        change(app,tid,hidden_through=None)
        _refresh(app)


def _local_marker(app,thread):
    newest=win_chat.fast_latest(app,thread).get('created_at')
    stamp=thread.get('updated_at')
    return max((t for t in (newest,stamp) if isinstance(t,str)),key=win_chat.sort_stamp,default='')


def _close_selected(app,tid):
    window=app._conversation_windows.get(tid)
    if window:window.close()
    if app.active==('thread',tid):app.close_route()


def hide(app,thread):
    ident=thread['id']
    change(app,ident,hidden_through=_local_marker(app,thread),forced_unread=False)
    _close_selected(app,ident)
    _refresh(app)


def _fully_discard(app,thread):
    ident=thread['id']
    # Persist the local cutoff first, so a concurrent sync cannot expose the
    # old history again. Never ask the API to delete a shared conversation.
    marker=_local_marker(app,thread)
    change(app,ident,hidden_through=marker,local_delete_through=marker,forced_unread=False)
    _close_selected(app,ident)
    snapshot=app.read_json('thread:'+ident) or {}
    media_ids={r['id'] for r in snapshot.get('messages',[]) if r.get('body') in ('[图片]','[照片]')}
    cache_slots=['thread:'+ident,'outbox:'+ident]
    for entry in media_ids:
        cache_slots.extend(f'{which}:{ident}:{entry}' for which in ('thumb','photo'))
        app.photos.pop((ident,entry),None)
        for variant in ('thumb','get'):
            app._photo_cache.pop((variant,ident,entry),None)
    forget=getattr(app.api,'forget_private',None)
    for slot in cache_slots:
        if forget:forget(app.owner['username'],slot)
        else:app.private_put(slot,b'')
    app.outboxes.pop(ident,None)
    win_chat.briefs(app).pop(ident,None)
    app.write_json('thread-briefs',win_chat.briefs(app))
    _refresh(app)


def confirm_delete(app,thread):
    detached=app._conversation_windows.get(thread['id'])
    working=[app]+([detached] if detached else [])
    if any(any(m.get('delivery')=='sending' for m in owner.load_outbox(thread['id']).values()) for owner in working):
        QMessageBox.information(app,'暂时不能删除','这个会话还有消息正在发送，请等发送完成后再试。')
        return
    account=app.owner.get('username');session=app.session
    reply=QMessageBox.question(app,'删除本机会话',
      f'从本机删除与「{win_chat.display_name(app,thread)}」的会话和本地聊天缓存吗？\n\n'
      '不会删除对方或服务器上的记录。本机尚未发送的消息也将清除；收到新消息后会话会重新出现。',
      QMessageBox.StandardButton.Yes|QMessageBox.StandardButton.No,QMessageBox.StandardButton.No)
    if reply==QMessageBox.StandardButton.Yes and app.session==session and app.owner.get('username')==account:
        _fully_discard(app,thread)


def mark_unread(app,thread):
    ident=thread['id']
    if app.active==('thread',ident):app.close_route()
    change(app,ident,forced_unread=True)
    _refresh(app)


def mark_read(app,thread):
    ident=thread['id']
    change(app,ident,forced_unread=False)
    _refresh(app)
    if not thread.get('unread'):return
    def work():
        read=getattr(app.api,'chat_read',app.api.call)
        data=read(DM,{'thread':ident},timeout=9)
        latest=(data.get('messages') or [None])[0]
        payload={'action':'read','id':ident}
        if latest and latest.get('id'):payload['message']=latest['id']
        confirmed=app.api.call(DM,body=payload)
        return latest,data.get('thread') or thread,confirmed
    def done(result,error):
        if error:app.notice(None,error);return
        latest,snapshot,_=result
        through=max(win_chat.sort_stamp((latest or {}).get('created_at')),win_chat.sort_stamp(snapshot.get('updated_at')))
        count=int(snapshot.get('unread') or 0)
        before=app._read_badge_until.get(ident,(0,0))
        if through>=before[0]:app._read_badge_until[ident]=(through,count)
        _refresh(app)
    app.job(work,done)


class RowMenu(QObject):
    """Handles context clicks even on the row's avatar and button children."""
    def __init__(self,app,row,tid):
        super().__init__(row)
        self.app=app;self.tid=tid;self.session=app.session
        self.widgets=[row,*row.findChildren(QWidget)]
        for w in self.widgets:w.installEventFilter(self)

    def eventFilter(self,widget,event):
        if event.type()==QEvent.Type.ContextMenu and self.app.tab=='chat' and self.app.session==self.session:
            open_menu(self.app,self.tid,event.globalPos())
            event.accept()
            return True
        return super().eventFilter(widget,event)


def open_menu(app,tid,pos):
    thread=next((t for t in app.threads if t.get('id')==tid),None)
    if thread is None:return
    account=app.owner.get('username');session=app.session
    menu=chat_actions.context_menu(app)
    conf=win_chat.config(app,thread['username'])
    def guarded(action):
        def invoke():
            if app.session==session and app.owner.get('username')==account:
                current=next((r for r in app.threads if r.get('id')==tid),None)
                if current:action(current)
        return invoke
    pin=conf.get('pinned')
    muted=conf.get('muted')
    marked=win_chat.visible_unread(app,thread)>0
    menu.addAction('取消置顶' if pin else '置顶聊天',guarded(lambda current:win_chat.update_config(app,current,'pinned',not pin)))
    menu.addAction('标为已读' if marked else '标为未读',guarded(lambda current:(mark_read if marked else mark_unread)(app,current)))
    menu.addAction('取消免打扰' if muted else '消息免打扰',guarded(lambda current:win_chat.update_config(app,current,'muted',not muted)))
    menu.addAction('在新窗口打开',guarded(lambda current:app.open_detached_thread(tid)))
    menu.addSeparator()
    menu.addAction('不显示该聊天',guarded(lambda current:hide(app,current)))
    menu.addAction('删除会话…',guarded(lambda current:confirm_delete(app,current)))
    menu.exec(pos);menu.deleteLater()
