"""Native Qt chat preferences, history find and lazy photo delivery.

Only a small relay thumbnail is requested for a message row. Opening a preview
or choosing Save explicitly authorizes retrieving that message's full photo.
"""
import html
from time import monotonic
from PySide6.QtCore import Qt, QTimer, QRectF
from PySide6.QtGui import QShortcut, QKeySequence, QPen
from native_ui import *
from service import DM


def config(app, peer):
    key = (app.owner.get('username', ''), peer)
    cache = getattr(app, '_chat_configs', None)
    if cache is None:
        app._chat_configs = cache = {}
    if key not in cache:
        data = app.read_json('chat-preferences:' + peer) if key[0] and handle(peer) else None
        cache[key] = data if isinstance(data, dict) else {}
    return cache[key]


def reset_state(app):
    app._chat_configs = {}
    app._briefs = None
    app._brief_busy = False
    app._brief_fail = {}
    app._last_dm_notified = None
    app._read_badge_until = {}
    app._inbox_tail = []
    app._inbox_checked = 0.0
    app._inbox_key = ()
    app._photo_cache = {}
    app._photo_wait = {}
    app._photo_fail = {}


def update_config(app, thread, kind, value):
    peer = thread.get('username')
    if not handle(peer) or not app.owner:
        return
    record = config(app, peer)
    record[kind] = value
    app.write_json('chat-preferences:' + peer, record)
    if app.active == ('thread', thread['id']):
        app.thread_label.setText(display_name(app, thread))
    if kind=='muted':app.set_badges()
    app.refresh_rows()


def display_name(app, row, profile=False):
    original = name(row)
    alias = config(app, str(row.get('username') or '')).get('alias') or ''
    if profile:
        return f'{original}（{alias}）' if alias and alias != original else original
    return alias or original


def install_menu(app, menu, thread):
    menu.addAction('搜索聊天记录  Ctrl+F', app.chat_find.show_find)
    def ask_alias():
        old = config(app, thread['username']).get('alias', '')
        value, accepted = QInputDialog.getText(app, '设置备注', '为这个联系人设置备注，留空可清除：', text=old)
        if accepted:
            cleaned = ' '.join(value.split())
            if len(cleaned) > 40:
                QMessageBox.information(app, '设置备注', '备注不能超过 40 个字。')
                return
            update_config(app, thread, 'alias', cleaned)
    menu.addAction('设置备注', ask_alias)
    for title, kind in [('消息免打扰','muted'), ('置顶聊天','pinned')]:
        action = menu.addAction(title)
        action.setCheckable(True)
        action.setChecked(bool(config(app, thread['username']).get(kind)))
        action.triggered.connect(lambda checked, k=kind: update_config(app, thread, k, bool(checked)))
    menu.addSeparator()


def sort_stamp(value):
    try:
        return datetime.fromisoformat(value.replace('Z', '+00:00')).timestamp()
    except (AttributeError, ValueError, TypeError, OSError, OverflowError):
        return 0.0


def order_messages(row):
    return sort_stamp(row.get('created_at')), str(row.get('id',''))


def message_text(row):
    if row.get('recalled_at'):return '消息已撤回'
    if row.get('transfer'):
        return '[转账]'
    value = str(row.get('body') or '')
    return '[图片]' if value in ('[照片]', '[图片]') else value


def latest_row(raw=None, cards=None, pending=None):
    candidates = [*(raw or []), *(dict(c, transfer=True) for c in (cards or [])), *(pending or [])]
    return max(candidates, key=order_messages) if candidates else {}


def briefs(app):
    if getattr(app, '_briefs', None) is None:
        value = app.read_json('thread-briefs') if app.owner else None
        app._briefs = value if isinstance(value, dict) else {}
    return app._briefs


def fast_latest(app, row):
    tid = row['id']
    brief = briefs(app).get(tid, {})
    last = brief.get('last') or {}
    if not last:
        snapshot = app.read_json('thread:' + tid) or {}
        last = latest_row(snapshot.get('messages'), snapshot.get('cards'))
    if app.active == ('thread', tid):
        present = latest_row(app.messages, app.cards, list(app.load_outbox(tid).values()))
        if present and order_messages(present) >= order_messages(last):
            last = present
    return last


def show_threads(app):
    threads = sorted(
        app.threads, key=lambda r: (
            max(sort_stamp(r.get('updated_at')), order_messages(fast_latest(app, r))[0]),
            r.get('id', ''),
        ), reverse=True
    )
    pinned = [r for r in threads if config(app, r['username']).get('pinned')]
    regular = [r for r in threads if not config(app, r['username']).get('pinned')]
    filt = app.search.text().strip().casefold()
    def show(group):
        n = 0
        for row in group:
            title = display_name(app, row)
            body = ' '.join(message_text(fast_latest(app, row)).split())[:140]
            if filt and filt not in (title + ' ' + body).casefold():
                continue
            app.add_row(title, body, 'thread', row['id'], count=visible_unread(app,row), avatar=row)
            n += 1
        return n
    if show(pinned) and any(not filt or filt in (display_name(app,r)+' '+message_text(fast_latest(app,r))).casefold() for r in regular):
        wrap_line = QFrame(); wrap_line.setStyleSheet('background:#ad95c9;border-radius:1px;')
        wrap_line.setFixedHeight(3)
        holder = QWidget(); layout = QVBoxLayout(holder);layout.setContentsMargins(8,3,8,3);layout.addWidget(wrap_line)
        item = QListWidgetItem();item.setFlags(Qt.ItemFlag.NoItemFlags);item.setSizeHint(QSize(180,9))
        app.list.addItem(item);app.list.setItemWidget(item,holder)
    show(regular)


def remember_current(app, thread, messages, cards):
    ident = thread.get('id')
    if not ident:
        return
    current = briefs(app).get(ident, {})
    candidate = {'stamp':thread.get('updated_at'), 'last':latest_row(messages,cards)}
    if candidate != current:
        briefs(app)[ident] = candidate
        app.write_json('thread-briefs',briefs(app))
        if app.tab == 'chat':
            app.refresh_rows()


def persist_thread(app, thread, messages, cards):
    key='thread:'+thread['id']
    keep=app.read_json(key) or {}
    merged={r['id']:r for r in keep.get('messages',[])}
    merged.update((r['id'],r) for r in messages)
    transfers={r['id']:r for r in keep.get('cards',[])}
    # Search-only decorated entries are normalized back to the API card shape.
    for card in cards:
        transfers[card['id']]={k:v for k,v in card.items() if k!='transfer'}
    fresh={'thread':thread,
           'messages':sorted(merged.values(),key=order_messages,reverse=True)[:3000],
           'cards':sorted(transfers.values(),key=order_messages,reverse=True)[:3000]}
    if fresh!=keep:app.write_json(key,fresh)


def load_inbox(app):
    session=app.session
    first=app.api.call(DM)
    rows=list(first.get('items',[]))
    key=tuple((r.get('id'), r.get('updated_at')) for r in rows)
    if not first.get('has_more'):
        tail=[]
    elif app._inbox_tail and monotonic()-app._inbox_checked<150:
        tail=app._inbox_tail
    else:
        tail=[]
        cursor=rows[-1] if rows else None
        complete=False
        for _ in range(50):
            if app.session!=session or not cursor or not cursor.get('updated_at') or not cursor.get('id'):
                break
            try: response=app.api.call(DM, {'before':cursor['updated_at'],'prior':cursor['id']})
            except ServiceError: break
            part=response.get('items',[])
            tail.extend(part)
            if not response.get('has_more'):
                complete=True; break
            if not part or part[-1].get('id')==cursor['id']:break
            cursor=part[-1]
        if complete and app.session==session:
            app._inbox_tail=tail;app._inbox_key=key;app._inbox_checked=monotonic()
        else:
            # Do not drop older cached conversations on a transient network error.
            tail.extend(app._inbox_tail or app.threads)
    dedup={}
    for row in [*rows,*tail]:dedup.setdefault(row['id'],row)
    return {**first,'items':list(dedup.values())}


def preview_refresh(app):
    if getattr(app,'_brief_busy',False) or not app.owner:
        return
    state = briefs(app)
    fails = getattr(app,'_brief_fail',{})
    active = app.active
    requests = [
        r for r in app.threads
        if active != ('thread',r['id'])
        and (r['id'] not in state or state[r['id']].get('stamp')!=r.get('updated_at'))
        and monotonic() >= fails.get(r['id'], 0)
    ][:3]  # Keep periodic inbox polling responsive on slow networks.
    if not requests:
        return
    app._brief_busy = True
    def work():
        result = []
        for r in requests:
            ident = r['id']
            try:
                page = app.api.call(DM, {'thread':ident})
                items = app.api.rpc('credit_transfer_cards', thread=ident).get('items',[])
                result.append((ident, {'stamp':r.get('updated_at'), 'last':latest_row(page.get('messages'),items)}))
            except ServiceError:
                result.append((ident, None))
        return result
    def done(rows, error):
        app._brief_busy = False
        if error: return
        changed = False
        for ident, value in rows:
            if value is None:
                fails[ident] = monotonic() + 60
                continue
            fresh = state.get(ident, {})
            if order_messages(fresh.get('last',{})) > order_messages(value['last']):
                continue
            state[ident] = value
            changed = True
        if changed:
            app.write_json('thread-briefs',state)
            if app.tab == 'chat': app.refresh_rows()
    app.job(work, done)


def notify_new(app):
    counts = app.badges.copy()
    prior = app.last_notified
    app.last_notified = counts
    current = {t['id']:int(t.get('unread') or 0) for t in app.threads}
    old_dm = getattr(app,'_last_dm_notified',None)
    app._last_dm_notified = current
    if prior is None or not app.tray or app.isActiveWindow():
        return
    kinds = []
    if (old_dm is not None and app.settings.value('notice/dm',True,type=bool) and
        any(current[t['id']]>old_dm.get(t['id'],0) and not config(app,t['username']).get('muted') for t in app.threads)):
        kinds.append('聊天消息')
    for key, label in [('follow','新关注'),('moments','朋友圈互动')]:
        if app.settings.value('notice/'+key,True,type=bool) and counts.get(key,0)>prior.get(key,0):
            kinds.append(label)
    if kinds: app.tray.showMessage('潼Chat','你有新的'+'、'.join(kinds),QSystemTrayIcon.MessageIcon.Information,4500)


def visible_unread(app,row):
    count=max(0,int(row.get('unread') or 0))
    marker=getattr(app,'_read_badge_until',{}).get(row.get('id'))
    if not count:return 0
    if marker and int(count)<=marker[1] and sort_stamp(row.get('updated_at'))<=marker[0]:return 0
    return count


def clear_opened_badge(app,tid, newest=None, advertised_count=0):
    source=next((r for r in app.threads if r.get('id')==tid),None) or {}
    marker=(max(sort_stamp(source.get('updated_at')),sort_stamp(newest)),
            max(int(source.get('unread') or 0),int(advertised_count or 0)))
    if marker[1]<=0:return
    seen=app._read_badge_until
    prior=seen.get(tid)
    if prior:
        marker=(max(marker[0],prior[0]),max(marker[1],prior[1]))
    if prior!=marker:
        seen[tid]=marker
        app.set_badges()
        if app.tab=='chat':app.refresh_rows()


def nav_unread(app):
    rows=app.threads
    raw_total=max(0,int(app.badges.get('dm') or 0))
    covered=sum(max(0,int(row.get('unread') or 0)) for row in rows)
    ordinary=max(0,raw_total-covered)
    muted=0
    for row in rows:
        count=visible_unread(app,row)
        if config(app,str(row.get('username') or '')).get('muted'):muted+=count
        else:ordinary+=count
    return ordinary,muted


def count_badge(label,count):
    label.setObjectName('Badge')
    label.setStyleSheet('')
    text=str(min(count,99))+('+' if count>99 else '')
    label.setText(text)
    label.setFixedSize(20 if len(text)==1 else 31,20)
    label.setAlignment(Qt.AlignmentFlag.AlignCenter)
    label.setAccessibleName(f'{count} 条未读消息')
    return label


def red_dot(label):
    label.setText('')
    label.setFixedSize(8,8)
    label.setStyleSheet('background:#e85569;border:0;border-radius:4px;')
    label.setAccessibleName('有未读消息')
    return label


def history_job(app, tid, session, epoch):
    def collect(get_page, field, transfer=False):
        result={};cursor=None;complete=False
        for _ in range(500):
            if app.session!=session or app.view_epoch!=epoch: break
            query={}
            if cursor:query.update(before=cursor[0],prior=cursor[1])
            try:data=get_page(query)
            except ServiceError:break
            rows=data.get(field,[])
            complete=not data.get('has_more')
            result.update((r['id'],dict(r,transfer=True) if transfer else r) for r in rows if r.get('id'))
            if not rows or complete:break
            last=rows[-1]
            next_cursor=last.get('created_at'),last.get('id')
            if None in next_cursor or next_cursor==cursor:break
            cursor=next_cursor
        return result, complete
    text,text_complete=collect(lambda q:app.api.call(DM,{'thread':tid,**q}),'messages')
    cards,card_complete=collect(lambda q:app.api.rpc('credit_transfer_cards',thread=tid,**q),'items',True)
    return list(text.values()),list(cards.values()),text_complete and card_complete


class ChatSearch(QWidget):
    """In-pane Ctrl+F, sorted oldest first; search can start from cached history."""
    def __init__(self, app, tid, layout):
        super().__init__(layout.parentWidget())
        self.app=app;self.tid=tid;self.rows={};self.cards={};self.loading=False;self.complete=False;self.tried=False
        self.hits=[];self.index=-1;self.focus=None;self.paint_progress=0.0
        self.setObjectName('ChatSearch')
        bar=QHBoxLayout(self);bar.setContentsMargins(3,0,3,0)
        self.query=QLineEdit();self.query.setPlaceholderText('搜索聊天记录');self.query.setMaxLength(160);bar.addWidget(self.query,1)
        self.label=wrap('','Muted');bar.addWidget(self.label)
        self.prev=button('上一个',lambda:self.go(-1));self.nxt=button('下一个',lambda:self.go(1));bar.addWidget(self.prev);bar.addWidget(self.nxt)
        bar.addWidget(button('×',self.close_find));layout.addWidget(self);self.hide()
        self.shortcut=QShortcut(QKeySequence('Ctrl+F'), self.parentWidget())
        self.shortcut.setContext(Qt.ShortcutContext.WindowShortcut)
        self.shortcut.activated.connect(self.show_find)
        # The Ctrl+F default is forward navigation on Enter; Shift+Enter goes back.
        self.query.returnPressed.connect(lambda:self.go(-1 if QApplication.keyboardModifiers() & Qt.KeyboardModifier.ShiftModifier else 1))
        self.query.textChanged.connect(lambda _: self.refresh(True))
        self.delay=QTimer(self);self.delay.setSingleShot(True);self.delay.timeout.connect(self.start_fade)
        self.fader=QTimer(self);self.fader.setInterval(45);self.fader.timeout.connect(self.fade)
    def show_find(self):
        self.show();self.query.setFocus();self.query.selectAll()
        self.refresh()
    def close_find(self):
        self.hide();self.clear_mark();self.app.editor.setFocus()
    def clear_mark(self):
        self.delay.stop();self.fader.stop()
        prior=self.focus
        self.focus=None
        if prior:self.draw_mark(prior)
    def refresh(self, query_changed=False):
        if self.isHidden(): return
        query=self.query.text().strip()
        prev_id=self.hits[self.index]['id'] if self.hits and self.index>=0 and not query_changed else None
        self.hits=[]
        if not query:
            self.index=-1;self.clear_mark();self.label.clear();self.prev.setEnabled(False);self.nxt.setEnabled(False)
            return
        rows={**self.rows, **self.cards, **{r['id']:r for r in self.app.messages},
              **{r['id']:dict(r,transfer=True) for r in self.app.cards}}
        self.hits=sorted((r for r in rows.values() if query.casefold() in message_text(r).casefold()),key=order_messages)
        self.index=next((i for i,r in enumerate(self.hits) if r['id']==prev_id),0) if self.hits else -1
        self.update_count()
        if self.hits and (query_changed or not prev_id): self.jump()
        elif not self.hits:self.clear_mark()
        if not self.tried:
            self.tried=True;self.loading=True;self.update_count()
            s=self.app.session; v=self.app.view_epoch
            self.app.job(lambda:history_job(self.app,self.tid,s,v),self.loaded,'view')
    def loaded(self, value, error):
        self.loading=False
        if not error and value:
            rows,cards,self.complete=value
            self.rows.update((r['id'],r) for r in rows)
            self.cards.update((r['id'],r) for r in cards)
            if self.app.thread_meta:
                persist_thread(self.app,self.app.thread_meta,[*self.app.messages,*self.rows.values()],[*self.app.cards,*self.cards.values()])
        self.index=-1
        self.refresh(True) # The first server-wide result is really the oldest.
    def update_count(self):
        n=len(self.hits)
        if n:
            suffix=' · 搜索中…' if self.loading else (' · 本机及已读取' if not self.complete and self.tried else '')
            text=f'{self.index+1}/{n}'+suffix
        else:
            text='搜索中…' if self.loading else ('没有找到' if self.complete else '已读取记录中没有找到')
        self.label.setText(text)
        self.prev.setEnabled(self.index>0);self.nxt.setEnabled(0<=self.index<n-1)
    def go(self, direction):
        target=self.index+direction
        if 0<=target<len(self.hits):
            self.index=target;self.update_count();self.jump()
    def jump(self):
        if self.index<0:return
        current=self.hits[self.index]
        target=current['id']
        if target not in self.app.chat_rows and current.get('transfer'):
            self.app.cards.append(current);self.app.render_chat(False)
        elif target not in self.app.chat_rows:
            present={r['id']:r for r in self.app.messages}
            history=sorted(self.rows.values(),key=order_messages)
            idx=next((i for i,r in enumerate(history) if r['id']==target),-1)
            if idx>=0:
                # Render context around an old result; keep the original paging
                # cursor separate, so jumping never skips more recent history.
                for r in history[max(0,idx-8):idx+9]:present.setdefault(r['id'],r)
                self.app.messages=sorted(present.values(),key=order_messages,reverse=True)
                self.app.render_chat(False)
        self.clear_mark();self.focus=target;self.paint_progress=1.0;self.draw_mark(target)
        row=self.app.chat_rows.get(target)
        if row:QTimer.singleShot(30,self,lambda:self.app.scroll.ensureWidgetVisible(row,8,65) if self.app.chat_rows.get(target) is row else None)
        self.delay.start(5000)
    def track(self, ident, row, label, raw):
        self.app.chat_rows[ident]=row
        self.app.chat_text_rows[ident]=(label,raw)
        if self.focus==ident:self.draw_mark(ident)
    def start_fade(self):
        if self.focus:self.fader.start()
    def fade(self):
        if not self.focus:
            self.fader.stop();return
        self.paint_progress=max(0.0,self.paint_progress-.085)
        if self.paint_progress==0.0:self.clear_mark()
        else:self.draw_mark(self.focus)
    def draw_mark(self, ident):
        record=self.app.chat_text_rows.get(ident)
        if not record:return
        label, raw=record
        query=self.query.text().strip() if self.focus==ident else ''
        if not query:
            label.setTextFormat(Qt.TextFormat.PlainText);label.setText(raw);return
        strength=self.paint_progress
        dark=label.palette().window().color().lightness()<126
        palette_bg=(61,47,87) if dark else (249,244,253)
        fade=lambda start,target:round(start*strength+target*(1-strength))
        yellow='#%02x%02x%02x'%tuple(fade(a,b) for a,b in zip((255,220,49),palette_bg))
        color='#%02x%02x%02x'%tuple(fade(a,b) for a,b in zip((48,32,0),(234,224,255) if dark else (37,29,55)))
        markup=lambda s:html.escape(s).replace('\n','<br>')
        parts=re.split('('+re.escape(query)+')',raw,flags=re.I)
        formatted=''.join(markup(part) if i%2==0 else '<span style="background-color:'+yellow+'; color:'+color+';">'+markup(part)+'</span>' for i,part in enumerate(parts))
        label.setTextFormat(Qt.TextFormat.RichText);label.setText(formatted)


def image_from(raw):
    if not raw:return QPixmap()
    buffer=QBuffer()
    buffer.setData(QByteArray(raw));buffer.open(QIODevice.OpenModeFlag.ReadOnly)
    reader=QImageReader(buffer);reader.setAutoTransform(True)
    size=reader.size()
    if not size.isValid() or size.width()*size.height()>25_000_000:return QPixmap()
    picture=reader.read()
    return QPixmap.fromImage(picture) if not picture.isNull() else QPixmap()


def _photo_slot(variant, tid, mid):
    return ('thumb:' if variant=='thumb' else 'photo:')+tid+':'+mid


def local_photo(app, variant, tid, mid):
    key = variant, tid, mid
    cache = app._photo_cache
    if key in cache: return cache[key]
    raw = app.private_get(_photo_slot(variant,tid,mid))
    if not raw and variant=='get':raw=app.photos.get((tid,mid))
    if not raw and variant=='thumb':
        # A previous version may have already downloaded this exact photo. A
        # private on-disk copy is not a new server download.
        full = app.photos.get((tid,mid)) or app.private_get(_photo_slot('get',tid,mid))
        image = image_from(full)
        if not image.isNull():
            for edge, quality in [(160,53),(128,44),(96,37),(64,35)]:
                result=image.scaled(edge,edge,Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
                buffer=QBuffer();buffer.open(QIODevice.OpenModeFlag.WriteOnly)
                result.save(buffer,'JPEG',quality)
                if len(buffer.data())<10000:
                    raw=bytes(buffer.data())
                    app.private_put(_photo_slot(variant,tid,mid),raw)
                    break
    if raw:cache[key]=raw
    return raw


def fetch_photo(app, variant, tid, mid, callback, user_action=False):
    key=variant,tid,mid
    found=local_photo(app,variant,tid,mid)
    if found:
        callback(found,None);return
    pending=app.load_outbox(tid).get(mid)
    if pending and pending.get('attachment_type')=='photo' and pending.get('delivery')!='accepted':
        callback(None,ServiceError('本地图片暂不可用。'));return
    if key in app._photo_wait:
        app._photo_wait[key].append(callback);return
    if not user_action and monotonic()<app._photo_fail.get(key,0):
        return
    app._photo_wait[key]=[callback]
    def work():
        data=app.api.photo(variant, thread=tid, attachment=mid)
        try: raw=un64(data['data'])
        except (TypeError,ValueError,KeyError):raise ServiceError('照片响应不完整。')
        if variant=='thumb' and (len(raw)>=10000 or not raw.startswith(b'\xff\xd8\xff')):
            raise ServiceError('缩略图格式无效。')
        return raw
    def done(raw, error):
        callbacks=app._photo_wait.pop(key,[])
        if raw and not error:
            while len(app._photo_cache)>=180:app._photo_cache.pop(next(iter(app._photo_cache)))
            app._photo_cache[key]=raw;app.private_put(_photo_slot(variant,tid,mid),raw)
        elif error:app._photo_fail[key]=monotonic()+120
        for cb in callbacks:
            try:cb(raw,error)
            except RuntimeError:pass
    app.job(work,done,'session')


def save_photo(parent, raw, mid):
    if not raw:return
    f,_=QFileDialog.getSaveFileName(parent,'保存图片','潼Chat-'+mid[:8]+'.jpg','JPEG 图片 (*.jpg *.jpeg)')
    if not f:return
    try:
        path=Path(f)
        if not path.suffix:path=path.with_suffix('.jpg')
        path.write_bytes(raw)
    except OSError:QMessageBox.warning(parent,'保存图片','无法写入该位置。')


class Spinner(QWidget):
    def __init__(self,parent):
        super().__init__(parent);self.setFixedSize(58,58);self.frame=0
        self.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        self.timer=QTimer(self);self.timer.setInterval(55);self.timer.timeout.connect(self.step);self.timer.start()
    def step(self):
        self.frame=(self.frame+1)%12;self.update()
    def paintEvent(self,_):
        p=QPainter(self);p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor(20,16,32,160));p.drawEllipse(QRectF(0,0,58,58))
        pen=QPen(QColor('#ffe56a'),4);pen.setCapStyle(Qt.PenCapStyle.RoundCap);p.setPen(pen)
        p.drawArc(QRectF(10,10,38,38),self.frame*-480,76*16)


class PhotoViewer(QDialog):
    def __init__(self,app,tid,mid):
        super().__init__(app);self.app=app;self.tid=tid;self.mid=mid;self.raw=None
        self.setAttribute(Qt.WidgetAttribute.WA_DeleteOnClose)
        self.setWindowTitle('查看图片');self.resize(720,585)
        outer=QVBoxLayout(self);visual=QWidget();stack=QStackedLayout(visual);stack.setStackingMode(QStackedLayout.StackingMode.StackAll)
        self.scroll=QScrollArea();self.scroll.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.label=QLabel();self.label.setAlignment(Qt.AlignmentFlag.AlignCenter);self.scroll.setWidget(self.label);stack.addWidget(self.scroll)
        mask=QWidget();mask.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents);lay=QVBoxLayout(mask);lay.addStretch()
        self.spinner=Spinner(mask);lay.addWidget(self.spinner,0,Qt.AlignmentFlag.AlignHCenter);lay.addStretch()
        stack.addWidget(mask);stack.setCurrentWidget(mask);outer.addWidget(visual,1)
        bar=QHBoxLayout();outer.addLayout(bar)
        self.message=wrap('正在加载原图…','Muted');bar.addWidget(self.message,1)
        self.zoom=QCheckBox('原尺寸');self.zoom.setEnabled(False);self.zoom.toggled.connect(lambda _: self.show_image(self.raw));bar.addWidget(self.zoom)
        self.save=button('保存图片',self.save_now,'Primary');self.save.setEnabled(False);bar.addWidget(self.save)
        self.retry=button('重试',self.start);self.retry.hide();bar.addWidget(self.retry)
        bar.addWidget(button('关闭',self.close))
        self.label.setContextMenuPolicy(Qt.ContextMenuPolicy.CustomContextMenu)
        self.label.customContextMenuRequested.connect(self.context)
        raw=local_photo(app,'thumb',tid,mid)
        self.show_image(raw)
        if not raw:fetch_photo(app,'thumb',tid,mid,self.thumb)
        QTimer.singleShot(0,self,self.start)
    def start(self):
        self.retry.hide();self.spinner.show();self.spinner.timer.start();self.message.setText('正在加载原图…')
        fetch_photo(self.app,'get',self.tid,self.mid,self.loaded,True)
    def thumb(self,raw,err):
        if raw and not self.raw:self.show_image(raw)
    def loaded(self,raw,error):
        self.spinner.hide();self.spinner.timer.stop()
        if error or image_from(raw).isNull():
            self.message.setText('原图无法加载（可能已过期）。');self.retry.show();return
        self.raw=raw;self.zoom.setEnabled(True);self.save.setEnabled(True);self.message.clear();self.show_image(raw)
    def show_image(self, raw):
        pix=image_from(raw)
        if pix.isNull():return
        thumb=raw is not self.raw
        mode=Qt.AspectRatioMode.KeepAspectRatio
        fit=self.scroll.viewport().size()
        if fit.width()<200 or fit.height()<140:fit=QSize(660,445)
        scale=thumb or not self.zoom.isChecked() and (pix.width()>fit.width() or pix.height()>fit.height())
        result=pix.scaled(fit,mode,Qt.TransformationMode.SmoothTransformation) if scale else pix
        self.label.setPixmap(result);self.label.resize(result.size())
    def save_now(self):
        save_photo(self,self.raw,self.mid)
    def context(self,point):
        if not self.raw:return
        m=QMenu(self);m.addAction('保存图片',self.save_now);m.exec(self.label.mapToGlobal(point))


class PhotoThumbButton(QPushButton):
    def __init__(self, fetch, show):
        super().__init__('查看图片')
        self.request=fetch;self.requested=False
        self.setMinimumSize(120,82);self.setCursor(Qt.CursorShape.PointingHandCursor)
        self.setAccessibleName('查看图片')
        self.clicked.connect(show)
    def paintEvent(self, event):
        super().paintEvent(event)
        if not self.requested:
            self.requested=True
            QTimer.singleShot(0,self,self.request)


def photo_button(app,tid,mid):
    def show():
        dialog=PhotoViewer(app,tid,mid);dialog.setModal(True);dialog.show()
    def draw(raw,err):
        if err or not raw:return
        pix=image_from(raw)
        if pix.isNull():return
        pix=pix.scaled(QSize(210,158),Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
        b.setIcon(QIcon(pix));b.setIconSize(pix.size());b.setText('')
    b=PhotoThumbButton(lambda:fetch_photo(app,'thumb',tid,mid,draw),show)
    def context(point):
        menu=QMenu(b)
        def save():
            def loaded(raw, err):
                if err or not raw:QMessageBox.warning(app,'保存图片','原图无法加载（可能已过期）。')
                else:save_photo(app,raw,mid)
            fetch_photo(app,'get',tid,mid,loaded,True)
        menu.addAction('保存图片',save)
        menu.exec(b.mapToGlobal(point))
    b.setContextMenuPolicy(Qt.ContextMenuPolicy.CustomContextMenu);b.customContextMenuRequested.connect(context)
    return b
