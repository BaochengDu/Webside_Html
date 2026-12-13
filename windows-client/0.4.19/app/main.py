import sys, time, json, hashlib, random
from collections import defaultdict
from html import escape
from PySide6.QtCore import QRect, QPoint, QEvent
from PySide6.QtGui import QGuiApplication
from shiboken6 import isValid
from assets import brand_icon
from screenshot import capture_region
from decimal import Decimal, InvalidOperation
from PySide6.QtCore import QSettings, QOperatingSystemVersion
from native_ui import *
from service import Service, ServiceError, DM, CLOUD, SOCIAL, MOMENTS
from theme import style
from window_resize import WindowResizeEdges
from social_native import ai_portrait, contact_sort_key, moment_photo, moment_comment
import ai_chat, membership, win_chat
import avatar_voice, chat_actions, conversation_menu

APP_VERSION='0.4.18'

TOOLS=[
 ('朋友圈','动态、点赞、回复和互动消息','flower'),
 ('图片工具','压缩、裁剪、调整尺寸和转格式','image'),
 ('PDF 工具','合并、拆分、抽页和图片转 PDF','pdf'),
 ('证件扫描','裁剪、滤镜及扫描导出','scan'),
 ('视频字幕','识别、编辑和导出字幕','caption'),
 ('小游戏','本地游玩与排行榜','game'),
 ('转写会议纪要','识别录音、整理纪要和下载','caption'),
 ('旅行行程','安排时间地点，与好友分享','discover'),
]
def message_order(row):
    value=row.get('created_at') or ''
    try:t=datetime.fromisoformat(value.replace('Z','+00:00')).timestamp()
    except (ValueError,TypeError,OSError):t=0
    return t,row.get('id','')

class DiscoverGrid(QWidget):
    def __init__(self):
        super().__init__()
        self.cards=[]
        self.columns=0
        self.grid=QGridLayout(self)
        self.grid.setContentsMargins(0,0,0,0);self.grid.setSpacing(10)

    def add_card(self,card):
        self.cards.append(card)
        self.grid.addWidget(card,(len(self.cards)-1)//2,(len(self.cards)-1)%2)

    def resizeEvent(self,event):
        super().resizeEvent(event)
        cols=3 if event.size().width()>=685 else 2 if event.size().width()>=335 else 1
        if self.columns==cols:return
        self.columns=cols
        for card in self.cards:self.grid.removeWidget(card)
        for column in range(3):self.grid.setColumnStretch(column,int(column<cols))
        for i,card in enumerate(self.cards):
            self.grid.addWidget(card,i//cols,i%cols)


class App(QMainWindow):
    def __init__(self, api=None, autoplay=True, conversation_owner=None):
        super().__init__()
        self._conversation_owner=conversation_owner;self._conversation_windows={};self._closed_conversations=[]
        self._conversation_prefs=None
        self.api=api or Service();self.setWindowTitle('潼Chat');self.setWindowIcon(brand_icon())
        self.setWindowFlags(Qt.WindowType.Window|Qt.WindowType.FramelessWindowHint)
        self.resize(1250,805) if not conversation_owner else self.resize(675,710)
        self.setMinimumSize(835,545) if not conversation_owner else self.setMinimumSize(380,370)
        self.settings=QSettings('TongChat','TongChatNative');self.owner={};self.session=0;self.view_epoch=0
        self.tab='chat';self.active=None;self.friends=[];self.threads=[];self.badges={};self.avatar_cache={};self.avatar_wait={}
        self.messages=[];self.cards=[];self.ai_threads={};self.sent_pending={};self.photos={};self.photo_pending=set();self.inbox_busy=False;self.chat_busy=False;self.login_open=False
        self.pool=QThreadPool(self);self.pool.setMaxThreadCount(4);self.ai_pool=QThreadPool(self);self.ai_pool.setMaxThreadCount(2);self.jobs=set();self.chat_pool=QThreadPool(self);self.chat_pool.setMaxThreadCount(2);self.recorder=None;self.routes=[];self.replay_route=False;self.avatar_checked={};self.outboxes={}
        self.root,self.outer=panel('Root');self.outer.setContentsMargins(1,1,1,1);self.outer.setSpacing(0);self.setCentralWidget(self.root)
        self._close_deciding=False;self._force_exit=False;self._backgrounded=False
        self.ai_pacing=set();self.ai_voice=avatar_voice.Playback(self)
        bar=Drag(self);bar.setObjectName('WindowBar');bar.setFixedHeight(38);bar.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        titlebar=QHBoxLayout(bar);titlebar.setContentsMargins(12,0,1,0);titlebar.setSpacing(0)
        icon_label=QLabel();icon_label.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        icon_label.setPixmap(brand_icon().pixmap(22,22));titlebar.addWidget(icon_label)
        title=wrap('  潼Chat','WindowName');title.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        titlebar.addWidget(title,1)
        for label,callback,access,kind in [('－',self.showMinimized,'最小化','ChromeButton'),('□',self.maximize,'最大化或还原','ChromeButton'),('×',self.close,'关闭窗口','WindowClose')]:
            b=button(label,callback,kind);b.setFixedSize(45,36);b.setAccessibleName(access);titlebar.addWidget(b)
        self.outer.addWidget(bar)
        self.split=QSplitter(Qt.Orientation.Horizontal);self.split.setChildrenCollapsible(False);self.outer.addWidget(self.split,1)
        rail,rl=panel('Rail');rail.setFixedWidth(78);rl.setContentsMargins(11,8,11,10);rl.setSpacing(10);self.split.addWidget(rail)
        self.mine=button('✦',self.my_page,'Avatar');self.mine.setFixedSize(52,52);self.mine.setAccessibleName('我的主页');rl.addWidget(self.mine)
        self.nav={}
        for key,cn in [('chat','聊天'),('people','通讯录'),('discover','发现'),('gear','设置')]:
            if key=='gear':
                rl.addStretch()
                # This keeps the update icon immediately above Settings, with
                # no blank slot when there isn't an update.
                from update_indicator import UpdateIndicator
                self.update_indicator=UpdateIndicator(rail)
                self.update_indicator.clicked.connect(self.open_update_status)
                rl.addWidget(self.update_indicator)
            b=button('',lambda k=key:self.switch(k),'RailIcon',key);b.setFixedSize(54,56);b.setIconSize(QSize(32,32));b.setCheckable(True);b.setAccessibleName(cn);rl.addWidget(b);self.nav[key]=b
        self._moment_bell_dot=None;self._moment_badge_revision=0;self._moment_seen_pending=set()
        self.chat_badge=QLabel('',self.nav['chat']); self.chat_badge.setObjectName('Badge'); self.chat_badge.hide()
        self.follow_badge=QLabel('',self.nav['people']); self.follow_badge.setObjectName('Badge'); self.follow_badge.hide()
        self.moment_badge=QLabel('',self.nav['discover']); self.moment_badge.setObjectName('Badge'); self.moment_badge.hide()
        left,ll=panel('Listing');left.setMinimumWidth(236);ll.setContentsMargins(14,6,14,10);self.split.addWidget(left)
        self.heading=wrap('聊天','Title');self.heading.installEventFilter(self);ll.addWidget(self.heading)
        find=QHBoxLayout();self.search=QLineEdit();self.search.setPlaceholderText('搜索聊天');self.search.textChanged.connect(self.refresh_rows);find.addWidget(self.search,1)
        self.add=button('＋',self.find_person);self.add.setFixedWidth(38);find.addWidget(self.add);ll.addLayout(find)
        self.list=QListWidget();self.list.setObjectName('NavigationList');self.list.setFrameShape(QFrame.Shape.NoFrame);self.list.setSpacing(3);self.list.setStyleSheet('QListWidget{background:transparent;outline:none;} QListWidget::item{padding:0;}');self.list.itemActivated.connect(self.activate);self.list.itemClicked.connect(self.activate);self.list.installEventFilter(self);self.list.viewport().installEventFilter(self);ll.addWidget(self.list,1)
        self.status=wrap('','Muted');ll.addWidget(self.status)
        self.right,self.right_stack=panel('RightSide');self.right_stack.setContentsMargins(0,0,0,0);self.right_stack.setSpacing(0);self.split.addWidget(self.right);self.split.setSizes([78,326,846]);self.split.setStretchFactor(2,1)
        win_chat.reset_state(self)
        if not conversation_owner:
            from travel_cache import TravelCache
            self.travel_cache=TravelCache()
            self.travel_cleanup=QTimer(self);self.travel_cleanup.setInterval(60_000)
            self.travel_cleanup.timeout.connect(self.purge_online_previews);self.travel_cleanup.start()
            QTimer.singleShot(0,self,self.purge_online_previews)
        self.apply_theme();self.switch('chat')
        if conversation_owner:
            rail.hide();left.hide()
            self.outboxes=conversation_owner.outboxes
            self._chat_configs=conversation_owner._chat_configs
        self.timer=QTimer(self);self.timer.timeout.connect(self.tick)
        if not conversation_owner:self.timer.start(6000)
        self.fast_chat_timer=QTimer(self);self.fast_chat_timer.timeout.connect(self.poll_open_chat);self.fast_chat_timer.start(1000)
        self.presence=0;self._inbox_extras_at=0
        self.last_notified=None
        self.tray=None
        if not conversation_owner and QSystemTrayIcon.isSystemTrayAvailable():
            self.tray=QSystemTrayIcon(brand_icon(),self);self.tray.setToolTip('潼Chat')
            self.tray.activated.connect(lambda reason: self.restore_window() if reason in (QSystemTrayIcon.ActivationReason.Trigger,QSystemTrayIcon.ActivationReason.DoubleClick) else None)
            menu=QMenu(self);menu.addAction('打开潼Chat',self.restore_window);menu.addAction('彻底退出',self.exit_app)
            self.tray.setContextMenu(menu);self.tray.show()
        self.resize_edges=WindowResizeEdges(self)
        if autoplay:QTimer.singleShot(20,self.connect_session)

    def apply_theme(self):
        mode=self.settings.value('theme','system'); dark=mode=='dark' or mode=='system' and QApplication.styleHints().colorScheme()==Qt.ColorScheme.Dark
        self.setProperty('tongDark',dark)
        self.setStyleSheet(style(dark))
        self.update_indicator.set_theme(dark)

    def statusBar(self):
        bar=super().statusBar()
        # Qt adds a grip when the updater creates its status bar on demand.
        # The main window already has our own single resize indicator.
        if bar.isSizeGripEnabled():
            bar.setSizeGripEnabled(False)
        if hasattr(self,'resize_edges'):
            self.resize_edges.refresh()
        return bar

    def maximize(self): self.showNormal() if self.isMaximized() else self.showMaximized()

    def eventFilter(self,obj,event):
        event_type=event.type()
        chat_scroll=getattr(self,'scroll',None)
        if isinstance(chat_scroll,QScrollArea) and isValid(chat_scroll) and obj in (chat_scroll.viewport(),chat_scroll.verticalScrollBar()):
            if event_type==QEvent.Type.Resize and obj is chat_scroll.viewport():self.size_chat_bubbles()
            elif event_type==QEvent.Type.Wheel:self._chat_scroll_pin=False
            return super().eventFilter(obj,event)
        listing=getattr(self,'list',None)
        if listing and obj in (listing,listing.viewport()):
            if event_type==QEvent.Type.ContextMenu and self.tab=='chat':
                item=listing.currentItem() if event.reason()==event.Reason.Keyboard else listing.itemAt(listing.viewport().mapFromGlobal(event.globalPos()))
                data=item.data(Qt.ItemDataRole.UserRole) if item else None
                if data and data[0]=='thread':
                    position=listing.viewport().mapToGlobal(listing.visualItemRect(item).topLeft()) if event.reason()==event.Reason.Keyboard else event.globalPos()
                    conversation_menu.open_menu(self,data[1],position)
                    return True
            return super().eventFilter(obj,event)
        if event_type==QEvent.Type.MouseButtonPress and event.button()==Qt.MouseButton.LeftButton and self.windowHandle():
            if self.windowHandle().startSystemMove():return True
        if event.type()==QEvent.Type.MouseButtonDblClick and event.button()==Qt.MouseButton.LeftButton:
            self.maximize();return True
        return super().eventFilter(obj,event)

    def keyPressEvent(self,event):
        if event.key()==Qt.Key.Key_Left and event.modifiers()==Qt.KeyboardModifier.AltModifier and self.routes:
            self.go_back();event.accept();return
        super().keyPressEvent(event)
    def job(self, fn, cb, scope='session',priority=0,pool=None):
        token=(self.session,self.view_epoch);job=None
        def checked():
            if scope!='global' and (token[0]!=self.session or scope=='view' and token[1]!=self.view_epoch):
                raise ServiceError('已离开该页面。')
            return fn()
        def done(data,error):
            self.jobs.discard(job)
            if scope!='global' and (token[0]!=self.session or scope=='view' and token[1]!=self.view_epoch):return
            cb(data,error)
        job=Job(checked,done);self.jobs.add(job);(self.pool if pool is None else pool).start(job,priority)

    def notice(self, data, error, cb=None):
        if error:
            self.status.setText(str(error))
            if error.status==401 and self.owner:self.reset()
        elif cb:cb(data)

    def reset(self):
        if self._conversation_owner:
            self.close()
            return
        for window in list(self._conversation_windows.values()):window.close()
        self._conversation_prefs=None
        self.ai_voice.close(logout=True);self.ai_pacing.clear()
        self.session+=1;self.owner={};self.friends=[];self.threads=[];self.badges={};self.inbox_busy=False;self._inbox_extras_at=0
        self._moment_badge_revision+=1;self._moment_seen_pending.clear()
        self.last_notified=None;self.avatar_cache={};self.avatar_wait={};self.avatar_checked={};self.photos={};self.photo_pending=set();self.sent_pending={};self.outboxes={};self.ai_threads={};self.routes=[];self.minutes_sessions={};self._native_subtitle_request=None
        win_chat.reset_state(self)
        self.mine.setIcon(QIcon());self.mine.setText('✦');self.close_pane();self.refresh_rows();self.set_badges()

    def connect_session(self):
        local=getattr(self.api,'last_account',lambda:None)()
        if isinstance(local,dict) and not self.owner and handle(local.get('username')):
            self.signed_in(local,offline=True)
        def done(data,error):
            if error:
                if error.status==401 and self.owner:self.reset()
                elif not self.owner and error.status!=401:self.status.setText(str(error))
                return
            self.signed_in(data)
        self.job(self.api.account,done)

    def signed_in(self,data,offline=False):
        if self.owner.get('username')!=data.get('username'):self.reset()
        self.owner=data;h=data['username'];self.mine.setText(name(data)[:1] or '✦');self.status.clear()
        cached=self.read_json('inbox') or {}
        threads=self.read_json('preview:threads')
        friends=self.read_json('preview:friends')
        badges=self.read_json('preview:badges')
        if threads is not None or friends is not None or badges is not None or cached:
            self.threads=threads if isinstance(threads,list) else cached.get('threads',[])
            self.friends=friends if isinstance(friends,list) else cached.get('friends',[])
            self.badges=badges if isinstance(badges,dict) else cached.get('badges',{})
            dm=self.read_json('preview:dm-unread')
            moment=self.read_json('preview:moment-unread')
            if type(dm) is int:self.badges['dm']=dm
            if type(moment) is int:self.badges['moments']=moment
            self.set_badges()
        self.avatar(h,lambda pix:self.face(self.mine,pix,52));self.refresh_rows()
        if not offline:self.tick()

    def sign_in_dialog(self, success=None):
        if self.login_open:return
        self.login_open=True
        d=QDialog(self);d.setWindowTitle('登录潼Chat');d.setMinimumWidth(365)
        f=QFormLayout(d);f.addRow(wrap('登录潼Chat','Title'))
        u=QLineEdit();u.setPlaceholderText('账号 ID');p=QLineEdit();p.setEchoMode(QLineEdit.EchoMode.Password)
        f.addRow('账号 ID',u);f.addRow('密码',p);message=wrap('使用与网页和安卓相同的账号。','Muted');f.addRow(message)
        sign=button('登录',lambda:attempt(),'Primary');f.addRow(sign)
        def register():
            from signup_native import register_dialog
            def registered(data):
                self.signed_in(data);d.accept()
                self.success_popup('注册成功','账号已创建并登录。')
                if success:success()
            register_dialog(self,d,registered)
        f.addRow(button('注册账号',register))
        def attempt():
            h=u.text().strip().lstrip('@').lower()
            if not handle(h) or not p.text():message.setText('请输入账号 ID 和密码。');return
            pwd=p.text();p.clear();sign.setEnabled(False)
            self.job(lambda:self.api.login(h,pwd),finished,'global')
        def finished(data,err):
            if err:message.setText(str(err));sign.setEnabled(True);return
            self.signed_in(data);d.accept()
            self.success_popup('登录成功','已登录 '+(name(data) or data['username'])+'。')
            if success:success()
        u.returnPressed.connect(p.setFocus);p.returnPressed.connect(attempt)
        d.finished.connect(lambda _:setattr(self,'login_open',False))
        d.open()

    def avatar(self,h,cb):
        if not handle(h) or not self.owner:return
        now=time.monotonic()
        recent=h in self.avatar_checked and now-self.avatar_checked[h]<180
        if recent and h in self.avatar_cache:
            cb(self.avatar_cache[h]);return
        raw=self.private_get('avatar:'+h)
        if raw:cb(cropped(raw))
        if h in self.avatar_wait:self.avatar_wait[h].append(cb);return
        self.avatar_wait[h]=[cb]
        def done(data,error):
            waiting=self.avatar_wait.pop(h,[])
            if error:return
            self.avatar_checked[h]=time.monotonic()
            pix=cropped(data) if data else QIcon();self.avatar_cache[h]=pix
            if data:self.private_put('avatar:'+h,data)
            for f in waiting:
                try:f(pix)
                except RuntimeError:pass
        self.job(lambda:self.api.call('/api/user-avatar',{'user':h},raw=True),done)

    def face(self,w,pix,n):
        if not pix.isNull():w.setText('');w.setIcon(pix);w.setIconSize(QSize(n,n))

    def portrait(self,row,n=42, link=True):
        h=row.get('username');b=button(name(row)[:1] or '✦',lambda:self.open_profile(h) if link and h else None,'Avatar');b.setFixedSize(n,n)
        self.avatar(h,lambda icon:self.face(b,icon,n));return b

    def set_badges(self):
        normal,muted=win_chat.nav_unread(self)
        if normal:win_chat.count_badge(self.chat_badge,normal)
        else:win_chat.red_dot(self.chat_badge)
        self.chat_badge.move(max(0,self.nav['chat'].width()-self.chat_badge.width()-4),4)
        self.chat_badge.setVisible(bool(normal or muted));self.chat_badge.raise_()
        for b,k in [(self.follow_badge,'follow'),(self.moment_badge,'moments')]:
            count=self.badges.get(k,0) or 0;b.setText(str(min(count,99))+('+' if count>99 else ''));b.move(31,2);b.adjustSize();b.setVisible(bool(count));b.raise_()
        self.update_moment_bell()

    def update_moment_bell(self):
        dot=self._moment_bell_dot
        if dot is not None and isValid(dot):
            showing=bool(self.badges.get('moments'))
            dot.setVisible(showing)
            dot.parentWidget().setAccessibleName('互动消息，有未读' if showing else '互动消息')
            dot.raise_()

    def set_moment_unread(self,count):
        changed=self.badges.get('moments',0)!=count
        self.badges['moments']=count
        self.set_badges()
        if changed and self.tab=='discover':self.refresh_rows()
        self.write_json('preview:moment-unread',count)

    def ack_moment_notices(self,ids):
        pending=set(ids)-self._moment_seen_pending
        if not pending:return
        # Mark the exact displayed events, not all notifications: concurrent
        # arrivals and unread older pages must keep the badge.
        self._moment_seen_pending.update(pending)
        def done(data,error):
            self._moment_seen_pending.difference_update(pending)
            if error:
                self.notice(data,error)
                return
            count=data.get('unread_count') if isinstance(data,dict) else None
            if type(count) is int and count>=0:
                self._moment_badge_revision+=1
                self.set_moment_unread(count)
        self.job(lambda:self.api.call(SOCIAL,{'network':1},{'action':'ack','view':'moment_notices','ids':sorted(pending)}),done)

    def tick(self):
        if not self.owner or self.inbox_busy:return
        self.inbox_busy=True
        now=time.monotonic()
        extras=not self._inbox_extras_at or now-self._inbox_extras_at>=28
        if extras:self._inbox_extras_at=now
        moment_revision=self._moment_badge_revision
        def work():
            data=win_chat.load_inbox(self)
            friends=badges=None
            if extras:
                try:friends=self.api.call(SOCIAL,{'network':1,'view':'friends'}).get('items',[])
                except ServiceError:pass
                try:badges=self.api.call(SOCIAL,{'network':1,'view':'inbox'}).get('counts',{})
                except ServiceError:pass
            return data,friends,badges
        def done(result,err):
            self.inbox_busy=False
            if err:
                if err.status==401:self.notice(None,err)
                return
            data,fr,b=result;threads=data.get('items',[])
            changed=threads!=self.threads or fr is not None and fr!=self.friends
            self.threads=threads
            if fr is not None:self.friends=fr
            previous_moments=self.badges.get('moments',0)
            if b is not None and moment_revision!=self._moment_badge_revision:
                b={**b,'moments':previous_moments}
            self.badges={**(b if b is not None else self.badges),'dm':data.get('unread',0)};self.set_badges();self.notify_new()
            if self.tab=='discover' and previous_moments!=self.badges.get('moments',0):self.refresh_rows()
            self.write_json('preview:threads',threads)
            self.write_json('preview:dm-unread',data.get('unread',0))
            if fr is not None:self.write_json('preview:friends',fr)
            if b is not None:
                self.write_json('preview:badges',b)
                if moment_revision==self._moment_badge_revision and type(b.get('moments')) is int:
                    self.write_json('preview:moment-unread',b['moments'])
            if changed and self.tab in ('chat','people'):self.refresh_rows()
            win_chat.preview_refresh(self)
        self.job(work,done)
        if self.active and self.active[0]=='thread' and not self.isActiveWindow() and not any(w.isActiveWindow() and w.active==self.active for w in self._conversation_windows.values()):self.load_chat()
        if self.isActiveWindow() and time.monotonic()-self.presence>35:
            self.presence=time.monotonic();self.job(lambda:self.api.call(DM,body={'action':'presence'}),lambda *_:None)

    def notify_new(self):
        win_chat.notify_new(self)

    def private_get(self,k):
        f=getattr(self.api,'get_private',None)
        return f(self.owner['username'],k) if f and self.owner else None

    def private_put(self,k,raw):
        f=getattr(self.api,'save_private',None)
        if f and self.owner:f(self.owner['username'],k,raw)

    def read_json(self,key):
        try:
            payload=self.private_get(key)
            return json.loads(payload) if payload else None
        except (TypeError,ValueError):return None

    def write_json(self,key,value):
        self.private_put(key,json.dumps(value,ensure_ascii=False,separators=(',',':')).encode())

    def purge_online_previews(self):
        self.travel_cache.purge()
        purge=getattr(self.api,'purge_previews',None)
        if purge:self.job(purge,lambda *_:None,'global',priority=-10)

    def cached_job(self,key,fn,cb,scope='view',public=False):
        if key=='wallet':
            # Financial aggregates are live-only, never reused as estimates.
            if self.owner:
                forget=getattr(self.api,'forget_private',None)
                if forget:forget(self.owner['username'],'read:wallet')
            self.job(fn,cb,scope)
            return
        label='read:'+key
        is_bytes=key.startswith(('image:','photo:','thumb:'))
        def read():
            raw=self.private_get(label)
            if raw is None and public and not self.owner:
                raw=getattr(self.api,'get_private',lambda *_:None)('_public',label)
            try:return raw if is_bytes else json.loads(raw) if raw else None
            except (TypeError,ValueError):return None
        old=read()
        if old is not None:cb(old,None)
        def done(value,error):
            if error:
                if error.status in (401,403,404):
                    forget=getattr(self.api,'forget_private',None)
                    if forget:
                        if self.owner:forget(self.owner['username'],label)
                        elif public:forget('_public',label)
                if old is None or error.status in (401,403,404):cb(value,error)
                return
            # Even a successful refresh returning identical data extends TTL.
            raw=value if is_bytes else json.dumps(value,ensure_ascii=False,separators=(',',':')).encode()
            if self.owner:self.private_put(label,raw)
            elif public:getattr(self.api,'save_private',lambda *_:None)('_public',label,raw)
            if value!=old and not (isinstance(value,tuple) and list(value)==old):cb(value,None)
        self.job(fn,done,scope)

    def switch(self,k):
        if self.tab!=k:self.routes.clear();self.close_pane()
        self.tab=k;self.search.clear();self.heading.setText({'chat':'聊天','people':'通讯录','discover':'发现','gear':'设置'}[k])
        self.search.setVisible(k!='gear');self.add.setVisible(k in ('chat','people'))
        self.search.setPlaceholderText({'chat':'搜索聊天','people':'搜索好友','discover':'搜索功能','gear':''}[k])
        for key,b in self.nav.items():b.setChecked(key==k)
        self.refresh_rows()
        if k=='gear':self.settings_page()
        elif k=='discover':self.discover_home()
        elif k in ('chat','people') and self.owner:self.tick()

    def add_row(self,title,subtitle,key,data=None,pict=None,count=0, avatar=None):
        q=self.search.text().strip().lower()
        if q and q not in (title+' '+subtitle).lower() and not (self.tab=='people' and key=='profile' and q in contact_sort_key(title)[2]):return
        row,rb=panel('DiscoverRow' if key=='tool' else 'Canvas',QHBoxLayout);rb.setContentsMargins(10,7,8,7);rb.setSpacing(11)
        if key=='tool':row.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        if key=='ai':
            glyph=ai_portrait(self,data,46,lambda:self.choose(key,data))
        elif pict:
            glyph=button('',lambda:self.choose(key,data),'Avatar',pict);glyph.setFixedSize(50,50);glyph.setIconSize(QSize(30,30))
            if key=='about':glyph.setAccessibleName('打开关于潼Chat')
        elif avatar:glyph=self.portrait(avatar,46)
        else:
            glyph=wrap('✦','PaneTitle');glyph.setFixedWidth(43);glyph.setAlignment(Qt.AlignmentFlag.AlignCenter)
        rb.addWidget(glyph)
        b=button('',lambda:self.choose(key,data),'Row');b.setFixedHeight(49)
        b.setAccessibleName(title)
        box=QVBoxLayout(b);box.setContentsMargins(5,3,5,3);box.setSpacing(1)
        a=wrap(title);a.setWordWrap(False);a.setFixedHeight(22)
        sub=wrap(subtitle,'Muted');sub.setWordWrap(False);sub.setFixedHeight(17)
        if key=='thread':
            for label in (a,sub):label.setSizePolicy(QSizePolicy.Policy.Ignored,QSizePolicy.Policy.Fixed)
        a.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents);sub.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        box.addWidget(a);box.addWidget(sub);rb.addWidget(b,1)
        if count:
            if key=='thread' and win_chat.config(self,(avatar or {}).get('username','')).get('muted'):
                badge=win_chat.red_dot(wrap(''))
            else:badge=win_chat.count_badge(wrap(''),count)
            rb.addWidget(badge)
        it=QListWidgetItem();it.setData(Qt.ItemDataRole.UserRole,(key,data));it.setSizeHint(QSize(180,67));self.list.addItem(it);self.list.setItemWidget(it,row)
        if key=='thread':row._conversation_menu=conversation_menu.RowMenu(self,row,data)

    def list_heading(self,title):
        item=QListWidgetItem(title)
        item.setFlags(Qt.ItemFlag.NoItemFlags)
        item.setSizeHint(QSize(180,29))
        self.list.addItem(item)

    def refresh_rows(self,*_):
        if self._conversation_owner:return
        scroll=self.list.verticalScrollBar()
        old=scroll.value()
        self.list.clear()
        if self.tab=='discover':
            groups=(('社交',(0,)),('生活',(7,)),('处理文件',(1,2,3)),('音视频',(4,6)),('休闲',(5,)))
            for tag,indices in groups:
                if not self.search.text().strip():self.list_heading(tag)
                for i in indices:
                    title,sub,pict=TOOLS[i]
                    self.add_row(title,sub,'tool',i,pict,count=self.badges.get('moments',0) if not i else 0)
        elif self.tab=='gear':
            self.add_row('通用','外观、通知与账号','settings',pict='gear')
            self.add_row('关于潼Chat','版本信息、更新与帮助','about',pict='info')
        else:
            if not self.owner:
                self.add_row('登录潼Chat','登录后使用聊天和通讯录','login',pict='people')
            if self.tab=='people' and self.owner:
                self.add_row('新关注','看看谁关注了你','followers',pict='people',count=self.badges.get('follow',0))
            self.add_row('网站客服','AI 会话','ai','support')
            self.add_row('Bowen 分身','AI 会话','ai','avatar')
            if self.tab=='chat':
                win_chat.show_threads(self)
            else:
                q=self.search.text().strip().casefold()
                prev=None
                for r in sorted(self.friends,key=lambda r:(contact_sort_key(name(r)),r.get('username',''))):
                    key=contact_sort_key(name(r))
                    if q and q not in (name(r)+' @'+r['username']).casefold() and q not in key[2]:
                        continue
                    group=key[1]
                    if group!=prev:
                        self.list_heading(group);prev=group
                    self.add_row(name(r),'@'+r['username'],'profile',r['username'],avatar=r)
        scroll.setValue(old)

    def activate(self,it):
        data=it.data(Qt.ItemDataRole.UserRole)
        if data:
            self.choose(*data)

    def choose(self,key,data):
        actions={'tool':lambda:self.open_tool(data),'settings':self.settings_page,'about':self.about_page,'thread':lambda:self.open_thread(data),'profile':lambda:self.open_profile(data),
        'followers':self.followers,'ai':lambda:self.open_ai(data),'login':self.sign_in_dialog}
        actions[key]()

    def close_pane(self):
        self.view_epoch+=1;self.cancel_voice();self.ai_voice.close();self.active=None;self.chat_busy=False;self._moment_bell_dot=None
        while self.right_stack.count():
            w=self.right_stack.takeAt(0).widget()
            if w:w.hide();w.deleteLater()

    def page(self,title,active=None,back=None):
        prior=self.active
        if not self.replay_route and prior and prior!=active:
            is_child=active and active[0] in ('profile','wallet','feedback','notices','complaint_results','own_followers') or active and active[0]=='moments' and prior[0] in ('profile','moments','notices')
            if is_child:
                if not self.routes or self.routes[-1]!=prior:self.routes.append(prior)
            elif active and active[0] in ('tool','thread','ai','settings','about','followers'):self.routes.clear()
        self.close_pane();self.active=active
        h,hl=panel('PageHeader',QHBoxLayout);hl.setContentsMargins(15,8,13,8)
        if back or self.routes:
            b=button('‹',back or self.go_back,'ChromeButton');b.setAccessibleName('返回上一级');b.setFixedSize(29,30);hl.addWidget(b)
        label=wrap(title,'PaneTitle');label.installEventFilter(self);hl.addWidget(label,1);end=button('×',self.close if self._conversation_owner else self.close_route,'ChromeButton');end.setFixedSize(30,30);end.setAccessibleName('关闭当前页面');hl.addWidget(end);self.right_stack.addWidget(h)
        body,layout=panel('Canvas');layout.setContentsMargins(19,14,19,14);self.right_stack.addWidget(body,1)
        return hl,label,layout

    def close_route(self):
        self.routes.clear()
        if self.tab=='discover' and self.active and self.active[0]!='discover_home':self.discover_home()
        else:self.close_pane()

    def go_back(self):
        prior=self.routes.pop() if self.routes else None
        if not prior:self.close_pane();return
        tup=tuple(prior); key,value=tup[:2]
        show={'thread':lambda:self.open_thread(value),'profile':lambda:self.open_profile(value),'moments':lambda:self.moments(value,tup[2] if len(tup)>2 else None),
            'notices':self.moment_notices,'discover_home':self.discover_home,'settings':self.settings_page,'about':self.about_page,
            'complaint_results':self.complaint_results,'own_followers':self.own_followers,'followers':self.followers,'tool':lambda:self.open_tool(value),'ai':lambda:self.open_ai(value)}
        self.replay_route=True
        try:show.get(key,self.close_pane)()
        finally:self.replay_route=False

    def find_person(self):
        if not self.owner:self.sign_in_dialog(self.find_person);return
        h=input_text(self,'查找账号','请输入对方账号 ID').lstrip('@').lower()
        if handle(h):self.open_profile(h)
        elif h:self.status.setText('请输入正确的账号 ID。')

    def open_detached_thread(self,tid):
        master=self._conversation_owner or self
        existing=master._conversation_windows.get(tid)
        if existing:
            existing.showNormal();existing.raise_();existing.activateWindow()
            return
        row=next((m for m in master.threads if m.get('id')==tid),None)
        if not row or not master.owner:return
        child=App(api=master.api,autoplay=False,conversation_owner=master)
        master._conversation_windows[tid]=child
        child._conversation_tid=tid
        child.owner=dict(master.owner);child.threads=master.threads
        child.setWindowTitle(win_chat.display_name(master,row)+' · 潼Chat')
        child.open_thread(tid);child.show()

    def open_thread(self,tid):
        conversation_menu.opened(self,tid)
        hl,self.thread_label,l=self.page('聊天',('thread',tid));self.thread_meta=None;self.last_render=None;self.messages=[];self.cards=[];self.before_more=False
        self.chat_rows={};self.chat_text_rows={};self.dm_page_cursor=None;self.dm_page_ready=False
        self.peer=button('✦',lambda:self.open_profile(self.thread_meta['username']) if self.thread_meta else None,'Avatar');self.peer.setFixedSize(38,38);hl.insertWidget(0,self.peer)
        self.flag=wrap('','Muted');hl.insertWidget(hl.count()-1,self.flag)
        self.options=button('⋯',self.chat_options);hl.insertWidget(hl.count()-1,self.options)
        self.chat_find=win_chat.ChatSearch(self,tid,l)
        self.older=button('加载更早消息',lambda:self.load_chat(True));self.older.hide();l.addWidget(self.older)
        self.make_conversation(l,True)
        for b in self.dm_controls:b.setEnabled(False)
        try:
            raw=self.private_get('thread:'+tid)
            if raw:
                d=json.loads(raw);self.thread_meta=d['thread'];self.messages=conversation_menu.allowed_rows(self,tid,d['messages']);self.cards=conversation_menu.allowed_rows(self,tid,d['cards'])
                cached_name=win_chat.display_name(self,self.thread_meta)
                self.thread_label.setText(cached_name)
                self.peer.setText(cached_name[:1]);self.avatar(self.thread_meta['username'],lambda pix:self.face(self.peer,pix,38))
                self.render_chat()
                for b in self.dm_controls:b.setEnabled(bool(self.thread_meta.get('can_send')))
        except (ValueError,KeyError,TypeError):pass
        self.load_outbox(tid);win_chat.clear_opened_badge(self,tid);self.render_chat();self.load_chat()

    def make_conversation(self,layout,real):
        self._chat_widgets=[];self._chat_order=[];self._chat_latest_order=None;self._chat_bubble_sizes={}
        self._quote_lookup=None;self._quote_highlight=None
        self._chat_scroll_pin=False;self._chat_scroll_revision=0
        self._ai_history_busy=False;self._ai_poll_after=0;self._chat_older_queued=False
        self._next_chat_try=0;self._chat_errors=0;self._cards_busy=False;self._cards_after=0;self._read_sent=None
        self.split_chat=QSplitter(Qt.Orientation.Vertical)
        self.split_chat.setChildrenCollapsible(False);self.split_chat.setHandleWidth(6)
        self.scroll=QScrollArea();self.scroll.setWidgetResizable(True);self.scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.timeline,self.lines=panel('Canvas');self.scroll.setWidget(self.timeline);self.split_chat.addWidget(self.scroll)
        self.scroll.viewport().installEventFilter(self)
        bar=self.scroll.verticalScrollBar();bar.installEventFilter(self)
        epoch=self.view_epoch
        def release_follow(*_):
            if self.view_epoch==epoch:self._chat_scroll_pin=False
        def keep_latest(_minimum,maximum):
            if self.view_epoch==epoch and self._chat_scroll_pin and not chat_actions.open_search(self):
                bar.setValue(maximum)
        bar.sliderPressed.connect(release_follow)
        bar.actionTriggered.connect(release_follow)
        bar.rangeChanged.connect(keep_latest)
        edit_box,edit_layout=panel('ComposerPanel');edit_layout.setContentsMargins(8,5,8,5);edit_layout.setSpacing(4);edit_box.setMinimumHeight(94)
        chat_actions.controls(self,edit_layout)
        self.editor=Composer();self.editor.setPlaceholderText('输入消息…');self.editor.setObjectName('ComposerInput');self.editor.send.connect(self.send_text);edit_layout.addWidget(self.editor,1)
        row=QHBoxLayout();row.setSpacing(7)
        self.dm_controls=[self.editor]
        def action(key,title,fn):
            b=button('',fn,'ComposerTool',key);b.setIconSize(QSize(23,23));b.setFixedSize(34,32);b.setAccessibleName(title);row.addWidget(b);self.dm_controls.append(b);return b
        if real:
            self.photo_btn=action('image','发送图片',self.send_photo)
            action('scan','区域截图',self.screenshot)
            action('transfer','转潼币',self.transfer)
        self.mic=action('mic','语音转文字',self.voice)
        self.hint=wrap('' if real else 'AI · 回答仅供参考','Muted');row.addWidget(self.hint,1)
        self.send=button('发送',self.send_text,'Primary');self.send.setAccessibleName('发送');self.send.setFixedSize(72,32);row.addWidget(self.send);self.dm_controls.append(self.send)
        edit_layout.addLayout(row);self.split_chat.addWidget(edit_box);self.split_chat.setStretchFactor(0,1);self.split_chat.setSizes([536,122]);layout.addWidget(self.split_chat,1)

    def poll_open_chat(self):
        if not self.owner or not self.active or not self.isActiveWindow():return
        now=time.monotonic()
        if self.active[0]=='thread' and now>=self._next_chat_try:self.load_chat()
        elif self.active[0]=='ai' and now>=self._ai_poll_after:self.poll_ai_chat()

    def load_cards(self,tid,force=False):
        if self.active!=('thread',tid) or self._cards_busy:return
        now=time.monotonic()
        if not force and now<self._cards_after:return
        self._cards_busy=True;self._cards_after=now+10
        def done(items,error):
            self._cards_busy=False
            if error:return
            known={r['id']:r for r in self.cards};known.update((r['id'],r) for r in conversation_menu.allowed_rows(self,tid,items))
            cards=list(known.values())
            if cards==self.cards:return
            self.cards=cards
            win_chat.remember_current(self,self.thread_meta,self.messages,self.cards)
            win_chat.persist_thread(self,self.thread_meta,self.messages,self.cards)
            self.render_chat();self.chat_find.refresh()
        self.job(lambda:self.api.rpc('credit_transfer_cards',thread=tid).get('items',[]),done,'view')

    def load_chat(self,older=False):
        if not self.active or self.active[0]!='thread':return
        if self.chat_busy:
            if older:self._chat_older_queued=True
            return
        tid=self.active[1];self.chat_busy=True
        if older and not self.dm_page_cursor:self.chat_busy=False;return
        cursor=self.dm_page_cursor if older else None
        def work():
            q={'thread':tid}
            if cursor:q.update(before=cursor['created_at'],prior=cursor['id'])
            read=getattr(self.api,'chat_read',self.api.call)
            return read(DM,q,timeout=9)
        def done(d,error):
            self.chat_busy=False
            older_pending=self._chat_older_queued;self._chat_older_queued=False
            if older_pending:
                view=self.view_epoch
                QTimer.singleShot(0,self,lambda:self.load_chat(True) if self.view_epoch==view else None)
            if error:
                self._chat_errors=min(self._chat_errors+1,4)
                self._next_chat_try=time.monotonic()+min(30,2**self._chat_errors)
                if error.status==401:self.notice(None,error)
                return
            self._chat_errors=0;self._next_chat_try=0
            t=d['thread'];old=self.thread_meta
            if old!=t:
                self.thread_meta=t;self.thread_label.setText(win_chat.display_name(self,t))
                self.flag.setText('在线' if t.get('online') else '可以聊天' if t.get('can_send') else '聊天请求')
                if not old or old.get('username')!=t.get('username'):
                    self.peer.setText(win_chat.display_name(self,t)[:1]);self.avatar(t['username'],lambda pix:self.face(self.peer,pix,38))
                for b in self.dm_controls:b.setEnabled(bool(t.get('can_send')))
            incoming=d['messages'];available=conversation_menu.allowed_rows(self,tid,incoming)
            lookup={m['id']:m for m in self.messages}
            changed=False
            for m in [*available,*(v for v in d.get('changes',[]) if v.get('id') in lookup)]:
                prior=lookup.get(m['id']);resolved=chat_actions.choose(prior,m)
                changed=changed or prior!=resolved;lookup[m['id']]=resolved
            self.messages=sorted(lookup.values(),key=message_order,reverse=True)
            pending=self.load_outbox(tid)
            if set(pending).intersection(lookup):
                for ident in set(pending).intersection(lookup):pending.pop(ident,None)
                self.store_outbox(tid)
            if older or not self.dm_page_ready:
                self.dm_page_ready=True
                self.dm_page_cursor=incoming[-1] if incoming and len(available)==len(incoming) and d.get('has_more',False) else None
                self.older.setVisible(bool(self.dm_page_cursor))
            if changed or old!=t:
                win_chat.remember_current(self,t,self.messages,self.cards)
                win_chat.persist_thread(self,t,self.messages,self.cards)
            self.render_chat(not older)
            if changed:self.chat_find.refresh()
            self.load_cards(tid)
            if self.isActiveWindow() and not older and incoming and t.get('unread'):
                newest=incoming[0];mid=newest['id']
                win_chat.clear_opened_badge(self,tid,newest.get('created_at'),t['unread'])
                if self._read_sent!=mid:
                    self._read_sent=mid;epoch=self.view_epoch
                    def read_done(_,err):
                        if err and self.view_epoch==epoch and self._read_sent==mid:self._read_sent=None
                    self.job(lambda:self.api.call(DM,body={'action':'read','id':tid,'message':mid}),read_done,'session',priority=1)
        self.job(work,done,'view',priority=3,pool=self.chat_pool)

    def render_chat(self,follow=True):
        data=self.messages+[dict(c, transfer=True) for c in self.cards]
        if self.active and self.active[0]=='thread':
            existing={m['id'] for m in self.messages}
            data += [m for i,m in self.load_outbox(self.active[1]).items() if i not in existing]
        ordered=sorted(data,key=message_order)
        rows_by_id={m['id']:m for m in ordered}
        identity=[repr((m,chat_actions.quote(rows_by_id[m['reply_to_id']]) if m.get('reply_to_id') in rows_by_id else None)) for m in ordered]
        if self.last_render==identity:return
        bar=self.scroll.verticalScrollBar()
        first=self.last_render is None
        previous_scroll=bar.value();previous_max=bar.maximum()
        prepended=bool(self._chat_widgets and ordered and self._chat_widgets[0][0]!=ordered[0]['id'] and not follow)
        seen={ident for ident,_ in self._chat_widgets}
        latest=self._chat_latest_order
        arrived=any(m['id'] not in seen and (latest is None or message_order(m)>latest) for m in ordered)
        # Pending local sends must not mask a newer server message. Message IDs
        # stay the same across a send acknowledgement or a recurring poll.
        self._chat_latest_order=max((message_order(m) for m in ordered if not m.get('delivery')),default=None)
        self.last_render=identity
        searching=chat_actions.open_search(self)
        if not follow or searching:self._chat_scroll_pin=False
        elif first or arrived:self._chat_scroll_pin=True
        self._chat_scroll_revision+=1;revision=self._chat_scroll_revision
        prefix=0
        for previous,current in zip(self._chat_order,identity):
            if previous!=current:break
            prefix+=1
        for ident,w in self._chat_widgets[prefix:]:
            self.chat_rows.pop(ident,None);self.chat_text_rows.pop(ident,None);self._chat_bubble_sizes.pop(ident,None)
            self.lines.removeWidget(w);w.hide();w.deleteLater()
        del self._chat_widgets[prefix:]
        if not self.lines.count():self.lines.addStretch()
        self._chat_order=identity
        for m in ordered[prefix:]:
            outgoing=chat_actions.outgoing(m)
            row,r=panel('Canvas',QHBoxLayout);r.setContentsMargins(1,3,1,3);r.setSpacing(8)
            if m.get('recalled_at'):
                r.addStretch();notice=wrap(chat_actions.RECALLED,'Muted')
                notice.setAlignment(Qt.AlignmentFlag.AlignCenter);r.addWidget(notice)
                if outgoing and m['id'] in self.recall_drafts:
                    again=button('重新编辑',lambda ident=m['id']:self.reuse_recalled(ident),'ChromeButton')
                    again.setAccessibleName('重新编辑已撤回的消息');r.addWidget(again)
                r.addStretch();self.lines.addWidget(row);self._chat_widgets.append((m['id'],row));continue
            voice=self.active==('ai','avatar') and avatar_voice.metadata(m)
            card,c=panel('Canvas' if voice else 'Coin' if m.get('transfer') else 'BubbleOut' if outgoing else 'BubbleIn')
            card.setMaximumWidth(max(450,self.right.width()-130));c.setContentsMargins(12,8,12,8);c.setSpacing(4)
            if voice:c.setContentsMargins(0,0,0,2);c.setSpacing(4)
            visible_text=win_chat.message_text(m);label=None;quote_text='';edited=None;natural_text=False
            if m.get('reply_to_id') or m.get('reply_preview'):
                target=rows_by_id.get(m.get('reply_to_id'))
                preview=chat_actions.quote(target) if target else m.get('reply_preview')
                quote_text='❝ '+(preview or '原消息暂不可见')
                quoted=wrap(quote_text,'ChatQuote')
                quoted.setStyleSheet('QLabel {border-left:2px solid palette(mid);padding:2px 5px;font-size:12px;}')
                quoted.setOpenExternalLinks(False)
                quoted.setTextFormat(Qt.TextFormat.RichText)
                quoted.setTextInteractionFlags(Qt.TextInteractionFlag.LinksAccessibleByMouse|Qt.TextInteractionFlag.LinksAccessibleByKeyboard)
                quoted.setText(f'<a href="#quoted" style="text-decoration:none">❝ {escape(win_chat.display_wrap(preview or "原消息暂不可见"))}</a>')
                quoted.setAccessibleName('跳到引用的原消息：'+(preview or '原消息暂不可见'))
                quoted.setCursor(Qt.CursorShape.PointingHandCursor)
                quoted.linkActivated.connect(lambda _href, source=m:self.jump_to_quote(source))
                c.addWidget(quoted)
            if m.get('transfer'):
                label=wrap('✦  潼币转账');c.addWidget(label);visible_text='✦  潼币转账'
                amount=m.get('amount_cents',0);c.addWidget(wrap(f'{Decimal(str(amount))/100:.2f} 潼币','PaneTitle'))
                c.addWidget(wrap('已转出' if outgoing else '已收到','Muted'))
            elif voice:
                self.ai_voice.bubble(c,m)
            elif self.active[0]=='thread' and (travel_id:=win_chat.trip_card_id(m.get('body'))):
                visible_text='[旅行行程]'
                heading=QHBoxLayout()
                mark=QLabel();mark.setPixmap(brand_icon().pixmap(34,34));heading.addWidget(mark)
                cached=self.travel_cache.get(self.owner.get('username',''),travel_id) if getattr(self,'travel_cache',None) and self.owner else None
                title=cached[0].get('title','旅行行程') if cached else '旅行行程'
                label=wrap(title,'PaneTitle');heading.addWidget(label,1);c.addLayout(heading)
                c.addWidget(button('查看行程  ›',lambda ident=travel_id:self.open_travel(ident),'DiscoverOpen'))
            elif m.get('body') in ('[照片]','[图片]') and self.active[0]=='thread':
                c.addWidget(win_chat.photo_button(self,self.active[1],m['id']));label=wrap('[图片]','Muted');c.addWidget(label)
            else:
                label=chat_actions.SelectableMessage(visible_text,win_chat.display_wrap(visible_text));natural_text=True
                text_line=QHBoxLayout();text_line.setContentsMargins(0,0,0,0);text_line.setSpacing(6)
                text_line.addWidget(label,1)
                if m.get('edited_at'):
                    edited=wrap('已编辑','Muted');edited.setWordWrap(False)
                    edited.setStyleSheet('font-size:10px;')
                    text_line.addWidget(edited,0,Qt.AlignmentFlag.AlignRight|Qt.AlignmentFlag.AlignBottom)
                c.addLayout(text_line)
            if self.active and self.active[0]=='thread' and label:
                self.chat_find.track(m['id'],row,label,visible_text)
            footer=QHBoxLayout();footer.setContentsMargins(0,0,0,0)
            clock=wrap(stamp(m.get('created_at')),'Muted');clock.setWordWrap(False);footer.addWidget(clock)
            c.addLayout(footer)
            if natural_text:
                # Text width is measured on actual Qt fonts. Clamp only the
                # card, leaving QLabel's height-for-width to wrap the contents.
                body_size=max((label.fontMetrics().horizontalAdvance(part) for part in visible_text.splitlines()),default=0)
                edit_size=edited.fontMetrics().horizontalAdvance(edited.text())+8 if edited else 0
                quote_size=quoted.fontMetrics().horizontalAdvance(quote_text)+14 if quote_text else 0
                natural=max(body_size+edit_size,clock.fontMetrics().horizontalAdvance(clock.text()),quote_size)+26
                self._chat_bubble_sizes[m['id']]=(card,natural)
                self.layout_chat_bubble(card,natural)
            chat_actions.bind_bubble(self,card,m,label if natural_text else None)
            if outgoing:r.addStretch()
            if not outgoing and self.thread_meta:r.addWidget(self.portrait(self.thread_meta,33),0,Qt.AlignmentFlag.AlignTop)
            elif not outgoing and self.active and self.active[0]=='ai':
                from social_native import ai_portrait
                r.addWidget(ai_portrait(self,self.active[1],33),0,Qt.AlignmentFlag.AlignTop)
            if m.get('delivery')=='failed':
                action=self.retry_ai if self.active[0]=='ai' else self.retry_delivery
                retry=button('!',lambda act=action,tid=self.active[1],ident=m['id']:act(tid,ident),'FailedMessage')
                retry.setAccessibleName('发送失败，点击重试');retry.setFixedSize(26,26);r.addWidget(retry,0,Qt.AlignmentFlag.AlignVCenter)
            elif m.get('delivery')=='sending':
                pending='等待 AI 回复…' if self.active[0]=='ai' else '发送中' if m.get('attachment_type')=='photo' else '…'
                r.addWidget(wrap(pending,'Muted'),0,Qt.AlignmentFlag.AlignVCenter)
            r.addWidget(card)
            if outgoing and self.owner:r.addWidget(self.portrait(self.owner,33),0,Qt.AlignmentFlag.AlignTop)
            if not outgoing:r.addStretch()
            self.lines.addWidget(row);self._chat_widgets.append((m['id'],row))
        if self.active and self.active[0]=='thread' and self.tab=='chat':self.refresh_rows()
        if not searching:
            epoch,view=self.view_epoch,self.active
            def restore():
                if (self.view_epoch==epoch and self.active==view and self._chat_scroll_revision==revision
                        and not chat_actions.open_search(self)):
                    self.lines.activate()
                    if self._chat_scroll_pin:self.scroll_bottom(bar)
                    elif prepended:bar.setValue(previous_scroll+max(0,bar.maximum()-previous_max))
                    elif not first and not arrived:bar.setValue(previous_scroll)
            QTimer.singleShot(0,self,restore)

    def layout_chat_bubble(self,card,natural):
        # Use the viewport, not the outer window/sidebar. Keep both outgoing
        # and incoming bubbles proportional as the window is resized.
        viewport=self.scroll.viewport().width()
        maximum=min(560,max(130,int(viewport*.70))) if viewport>0 else 500
        card.setFixedWidth(min(maximum,max(44,natural)))

    def size_chat_bubbles(self):
        for card,natural in getattr(self,'_chat_bubble_sizes',{}).values():
            if isValid(card):self.layout_chat_bubble(card,natural)

    def jump_to_quote(self,source):
        route=self.active;epoch=self.view_epoch;ident=source.get('reply_to_id')
        self._quote_lookup=None
        if not route or route[0] not in ('thread','ai'):return
        if ident and self.focus_quoted_message(ident):
            if '原消息' in self.hint.text():self.hint.clear()
            return
        if not ident or not self.owner or not source.get('id') or not source.get('created_at') or source.get('delivery'):
            self.hint.setText('找不到引用的原消息，可能已过期。')
            return
        request=object();self._quote_lookup=request
        self.hint.setText('正在查找引用的原消息…')
        def work():
            found=[]
            cursor=(source['created_at'],source['id'])
            deadline=time.monotonic()+12
            base={'thread':route[1]} if route[0]=='thread' else {'ai_sessions':1,'peer':'help' if route[1]=='support' else 'avatar'}
            read=getattr(self.api,'chat_read',self.api.call)
            for _ in range(10):
                remaining=deadline-time.monotonic()
                if remaining<=0 or self.view_epoch!=epoch or self._quote_lookup is not request:break
                d=read(DM,{**base,'before':cursor[0],'prior':cursor[1]},timeout=min(5,remaining))
                rows=d.get('messages') or []
                allowed=conversation_menu.allowed_rows(self,route[1],rows) if route[0]=='thread' else rows
                found.extend(allowed)
                if any(r.get('id')==ident for r in rows) or len(allowed)!=len(rows) or not rows or not d.get('has_more'):break
                next_cursor=(rows[-1]['created_at'],rows[-1]['id'])
                if next_cursor==cursor:break
                cursor=next_cursor
            return found
        def done(rows,error):
            if self._quote_lookup is not request:return
            self._quote_lookup=None
            if error:
                self.hint.setText('暂时找不到引用的原消息，请重试。')
                return
            if not any(r.get('id')==ident for r in rows):
                self.hint.setText('没找到引用的原消息，可能已过期。')
                return
            if route[0]=='thread':
                merged={m['id']:m for m in self.messages}
                for r in rows:merged[r['id']]=chat_actions.choose(merged.get(r['id']),r)
                self.messages=sorted(merged.values(),key=message_order,reverse=True)
                if self.thread_meta:
                    win_chat.remember_current(self,self.thread_meta,self.messages,self.cards)
                    win_chat.persist_thread(self,self.thread_meta,self.messages,self.cards)
                self.hint.clear()
                self.render_chat(False);self.chat_find.refresh()
            else:
                peer=route[1]
                self.ai_threads[peer]=ai_chat.merge_history(self.ai_records(peer),rows,message_order)
                self.write_json('ai:'+peer,self.ai_threads[peer]);self.draw_ai(peer)
            if not self.focus_quoted_message(ident):
                self.hint.setText('没找到引用的原消息，可能已过期。')
        self.job(work,done,'view',priority=4,pool=self.chat_pool)

    def focus_quoted_message(self,ident):
        row=next((w for key,w in self._chat_widgets if key==ident),None)
        if row is None:return False
        def target():
            return next((w for key,w in self._chat_widgets if key==ident),None)
        epoch=self.view_epoch
        self._chat_scroll_pin=False;self._chat_scroll_revision+=1
        def focus():
            if self.view_epoch!=epoch:return
            current=target()
            if current is None:return
            self.lines.activate()
            self.scroll.ensureWidgetVisible(current,8,60)
            panel_=next((w for w in current.children() if isinstance(w,QWidget) and w.objectName() in ('BubbleIn','BubbleOut','Coin')),current)
            if self._quote_highlight:
                old,style,_=self._quote_highlight
                if isValid(old):old.setStyleSheet(style)
            previous=panel_.styleSheet()
            selector='#'+panel_.objectName()
            panel_.setStyleSheet(previous+'\n'+selector+' {border:2px solid #d6a928;border-radius:11px;}')
            flag=object();self._quote_highlight=(panel_,previous,flag)
            def restore():
                if self.view_epoch==epoch and self._quote_highlight and self._quote_highlight[2] is flag:
                    if isValid(panel_):panel_.setStyleSheet(previous)
                    self._quote_highlight=None
            QTimer.singleShot(1700,self,restore)
        QTimer.singleShot(0,self,focus)
        return True

    def scroll_bottom(self,s):
        try:s.setValue(s.maximum())
        except RuntimeError:pass

    def chat_options(self):
        t=self.thread_meta
        if not t:return
        menu=chat_actions.context_menu(self)
        win_chat.install_menu(self,menu,t)
        actions=[('取消黑名单','unblock')] if t.get('blocked_by_me') else [('加入黑名单','block')]
        if t.get('status')=='pending' and t.get('direction')=='incoming':actions=[('同意聊天','accept'),('拒绝聊天','decline')]+actions
        for title,kind in actions:
            menu.addAction(title,lambda _checked=False,k=kind:self.job(lambda:self.api.call(DM,body={'action':k,'id':t['id']}),lambda d,e:self.notice(d,e,lambda _:self.load_chat()),'view'))
        menu.exec(self.options.mapToGlobal(self.options.rect().bottomLeft()))
        menu.deleteLater()

    def load_outbox(self,tid):
        if tid not in self.outboxes:
            raw=self.read_json('outbox:'+tid)
            rows=raw if isinstance(raw,dict) else {}
            self.outboxes[tid]={ident:{**row,'delivery':'failed'} for ident,row in rows.items() if isinstance(row,dict)}
        return self.outboxes[tid]

    def store_outbox(self,tid):
        self.write_json('outbox:'+tid,self.load_outbox(tid))

    def poll_ai_chat(self):
        if not self.active or self.active[0]!='ai' or not self.owner or self._ai_history_busy:return
        peer=self.active[1];self._ai_history_busy=True
        query={'ai_sessions':1,'peer':'help' if peer=='support' else 'avatar'}
        read=getattr(self.api,'chat_read',self.api.call)
        def done(d,e):
            self._ai_history_busy=False
            self._ai_poll_after=time.monotonic()+(7 if e else 3)
            if e or not isinstance(d,dict):return
            old=self.ai_records(peer)
            merged=ai_chat.merge_history(old,d.get('messages'),message_order,changes=d.get('changes'))
            if merged!=old:
                self.ai_threads[peer]=merged;self.write_json('ai:'+peer,merged);self.draw_ai(peer)
        self.job(lambda:read(DM,query,timeout=9),done,'view',priority=3,pool=self.chat_pool)

    def accept_chat_update(self, row):
        data={m['id']:m for m in self.messages}
        data[row['id']]=chat_actions.choose(data.get(row['id']),row)
        self.messages=sorted(data.values(),key=message_order,reverse=True)
        if self.thread_meta:
            win_chat.remember_current(self,self.thread_meta,self.messages,self.cards)
            win_chat.persist_thread(self,self.thread_meta,self.messages,self.cards)
        self.render_chat(False)
        self.chat_find.refresh()

    def change_chat_message(self, row, action):
        if action not in ('edit','recall') or not self.active:return
        ident=row.get('id');route=self.active;epoch=self.view_epoch;session=self.session
        row=next((m for m in self.messages if m['id']==ident),None)
        if not (row and chat_actions.outgoing(row) and not row.get('recalled_at') and not row.get('delivery')
                and chat_actions.plain(row).strip() and ident not in self.message_mutations):return
        if route[0]=='ai' and route[1] in self.ai_pacing:return
        text=chat_actions.prepare(self,row,action)
        if text is None or self.active!=route or self.view_epoch!=epoch or self.session!=session:return
        self.message_mutations.add(ident)
        query=None
        payload={'action':action,'message_id':ident}
        if action=='edit':payload['body']=text
        if route[0]=='ai':
            payload['peer']='help' if route[1]=='support' else 'avatar';query={'ai_sessions':1}
        else:
            payload['id']=route[1]
            if self.thread_meta and self.thread_meta.get('username'):payload['peer']=self.thread_meta['username']
        def done(d,e):
            if self.active!=route or self.view_epoch!=epoch:return
            self.message_mutations.discard(ident)
            canonical=d.get('message') if isinstance(d,dict) else None
            if e or not isinstance(canonical,dict) or canonical.get('id')!=ident:
                self.hint.setText(str(e or '消息未更新，请重试。'))
                return
            if action=='recall':
                # Only the sender may optionally reuse the text in this open pane; never sync it.
                self.recall_drafts[ident]=chat_actions.plain(row)
                if self.message_quote and self.message_quote[0]==ident:chat_actions.clear_quote(self)
            if route[0]=='ai':
                records=self.ai_records(route[1])
                self.ai_threads[route[1]]=[chat_actions.choose(m,canonical) if m['id']==ident else m for m in records]
                self.write_json('ai:'+route[1],self.ai_threads[route[1]]);self.draw_ai(route[1])
            else:
                self.accept_chat_update(canonical);self.hint.clear()
        if route[0]=='ai' and (not self.owner or row.get('_local_only')):
            done({'message':chat_actions.changed_locally(row,action,text)},None)
        else:
            self.job(lambda:self.api.call(DM,query,body=payload),done,'view',priority=6,pool=self.chat_pool)

    def reuse_recalled(self, ident):
        text=self.recall_drafts.get(ident)
        if not text:return
        if self.editor.toPlainText().strip():
            self.hint.setText('输入框已有草稿，请先发送或清空。');return
        self.editor.setPlainText(text);self.editor.setFocus()

    def send_text(self):
        if not self.active or not self.send.isEnabled():return
        text=self.editor.toPlainText().strip()
        if not text:return
        if len(text)>1000 or '\x00' in text:self.hint.setText('请填写 1–1000 字。');return
        if self.active[0]=='ai':self.send_ai(text);return
        tid=self.active[1];ident=uid()
        self.load_outbox(tid)[ident]={'id':ident,'body':text,'mine':True,'created_at':datetime.now().astimezone().isoformat(timespec='milliseconds'),'delivery':'queued'}
        if self.message_quote:
            ref,preview=self.message_quote
            self.load_outbox(tid)[ident].update(reply_to_id=ref,reply_preview=preview)
        self.editor.clear();chat_actions.clear_quote(self);self.transmit_text(tid,ident)
        self.scroll_bottom(self.scroll.verticalScrollBar())

    def retry_delivery(self,tid,ident):
        row=self.load_outbox(tid).get(ident)
        if row and row.get('attachment_type')=='photo':
            self.transmit_photo(tid,ident)
        else:
            self.transmit_text(tid,ident)

    def transmit_text(self,tid,ident):
        current=self.load_outbox(tid).get(ident)
        if not current or current.get('delivery') in ('sending','accepted'):return
        current['delivery']='sending';self.store_outbox(tid);self.render_chat()
        def done(data,error):
            sent=self.load_outbox(tid).get(ident)
            if not sent:return  # The server copy won the race.
            sent['delivery']='failed' if error else 'accepted'
            self.store_outbox(tid)
            if self.active==('thread',tid):
                canonical=data.get('message') if isinstance(data,dict) else None
                if error:self.hint.setText(str(error))
                elif isinstance(canonical,dict) and canonical.get('id')==ident:
                    self.accept_chat_update(canonical);self.hint.clear()
                else:self.hint.clear()
                self.render_chat()
                if not error:self.load_chat()
            if not error:self.tick()
        payload={'action':'send','id':tid,'message':ident,'body':current['body']}
        if current.get('reply_to_id'):payload['reply_to_id']=current['reply_to_id']
        self.job(lambda:self.api.call(DM,body=payload),done,'session',priority=5)

    def voice(self):
        if self.recorder and self.recorder.active:
            self.recorder.stop();return
        if self.recorder and self.recorder.busy:return
        epoch=self.view_epoch
        def recognized(text):
            if epoch!=self.view_epoch:return
            self.hint.clear();self.editor.insertPlainText(text);self.editor.setFocus()
        def failure(message):
            if epoch==self.view_epoch:self.hint.setText(str(message))
        try:
            from voice_local import LocalVoiceRecorder
            self.recorder=LocalVoiceRecorder(self,recognized,failure)
            messages={'starting':'正在打开麦克风…','recording':'录音中，再点一次停止。本机转写，不上传。','recognizing':'正在本机转写…'}
            recorder=self.recorder
            def state_changed(x):
                if epoch==self.view_epoch and x in messages:self.hint.setText(messages[x])
            recorder.state_changed.connect(state_changed)
            self.recorder.start()
        except (ImportError,OSError,RuntimeError) as exc:failure(str(exc))

    def cancel_voice(self):
        if self.recorder:
            try:self.recorder.cancel()
            except (AttributeError,RuntimeError):
                try:
                    if self.recorder.active:self.recorder.stop()
                except RuntimeError:pass
            self.recorder=None

    def screenshot(self):
        if not self.active or self.active[0]!='thread':return
        stage=self.view_epoch
        def chosen(image):
            if image is None or self.view_epoch!=stage:return
            try:raw=jpeg_image(image)
            except ValueError as e:self.hint.setText(str(e));return
            self.send_photo_bytes(raw)
        capture_region(self,chosen)

    def send_photo(self):
        if not self.active or self.active[0]!='thread':return
        f,_=QFileDialog.getOpenFileName(self,'选择照片','','照片 (*.png *.jpg *.jpeg *.webp)')
        if not f:return
        try:data=jpg(f)
        except (ValueError,OSError) as e:self.hint.setText(str(e));return
        self.send_photo_bytes(data)

    def send_photo_bytes(self,data):
        if not self.active or self.active[0]!='thread' or not self.owner:return
        tid=self.active[1];token=self.session
        if not preview(self,data,'确认发送照片（服务器最多保存 24 小时）'):return
        if self.session!=token or self.active!=('thread',tid):return
        ident=uid()
        self.photos[(tid,ident)]=data
        self.private_put('photo:'+tid+':'+ident,data)
        self.load_outbox(tid)[ident]={'id':ident,'body':'[图片]','mine':True,
            'attachment_type':'photo','created_at':datetime.now().astimezone().isoformat(timespec='milliseconds'),
            'delivery':'queued'}
        self.transmit_photo(tid,ident)
        self.scroll_bottom(self.scroll.verticalScrollBar())

    def transmit_photo(self,tid,ident):
        row=self.load_outbox(tid).get(ident)
        if not row or row.get('attachment_type')!='photo' or row.get('delivery') in ('sending','accepted'):return
        raw=self.photos.get((tid,ident)) or self.private_get('photo:'+tid+':'+ident)
        if not raw:
            row['delivery']='failed';self.store_outbox(tid)
            if self.active==('thread',tid):
                self.hint.setText('本地图片已找不到，请重新选择图片。');self.render_chat()
            return
        row['delivery']='sending';self.store_outbox(tid)
        if self.active==('thread',tid):self.hint.clear();self.render_chat()
        def done(data,error):
            sent=self.load_outbox(tid).get(ident)
            if not sent:return  # The server copy may already have replaced the local row.
            sent['delivery']='failed' if error else 'accepted'
            self.store_outbox(tid)
            if self.active==('thread',tid):
                if error:self.hint.setText(str(error))
                else:self.hint.clear()
                self.render_chat()
                if not error:self.load_chat()
            if not error:self.tick()
        # Keep the same attachment ID on retries and let the upload finish after changing conversations.
        self.job(lambda:self.api.photo('send',thread=tid,attachment=ident,data=fmt64(raw)),done,'session',priority=5)

    def receive_photo(self,mid,opened,cb=None):
        if not self.active or self.active[0]!='thread':return
        tid=self.active[1]
        if opened:
            dialog=win_chat.PhotoViewer(self,tid,mid);dialog.setModal(True);dialog.show()
        elif cb:
            win_chat.fetch_photo(self,'thumb',tid,mid,lambda raw,error:cb(raw) if not error else None)

    def transfer(self):
        t=self.thread_meta
        if not t:return
        a=input_text(self,'好友转账','转给 '+name(t)+' 的潼币数量（最多两位小数）')
        try:
            n=Decimal(a)
            if not re.fullmatch(r'\d{1,9}(?:\.\d{1,2})?',a) or n<=0:return
        except InvalidOperation:return
        if QMessageBox.question(self,'确认转账',f'转给 {name(t)} {n:.2f} 潼币？')!=QMessageBox.StandardButton.Yes:return
        recipient=t['username'];owner=self.owner['username'];pending='transfers/'+owner+'/'+recipient
        old=str(self.settings.value(pending,'')).split(':',1)
        if len(old)==2 and old[0]!=f'{n:.2f}':
            self.hint.setText('上次转账状态未确认。请先用相同金额查询或重试。');return
        request_id=old[1] if len(old)==2 else uid();self.settings.setValue(pending,f'{n:.2f}:{request_id}')
        def work():
            if self.api.account()['username']!=owner:raise ServiceError('当前账号已更换。',401)
            if len(old)==2:
                status=self.api.rpc('credit_transfer_status',request_id=request_id)
                if status.get('status')!='not_found':return status
            return self.api.rpc('credit_transfer',recipient=recipient,amount=f'{n:.2f}',request_id=request_id)
        def done(d,e):
            if e:self.hint.setText(str(e));return
            if d.get('status') in ('sent','rejected'):self.settings.remove(pending)
            self.hint.setText('转账完成' if d.get('status')=='sent' else d.get('error','转账未完成。'));self.load_cards(t['id'],True);self.load_chat()
        self.job(work,done,'view')

    def my_page(self):
        if not self.owner:self.sign_in_dialog(self.my_page);return
        self.open_profile(self.owner['username'])

    def open_profile(self,h):
        if not handle(h):return
        if not self.owner:self.sign_in_dialog(lambda:self.open_profile(h));return
        _,_,l=self.page('个人主页',('profile',h))
        own=h==self.owner['username']
        member={'text':membership.account_badge_text(self.owner,h) if own else None,'label':None}
        def update_member(payload,error):
            if error or not isinstance(payload,dict) or type(payload.get('member')) is not bool:return
            member['text']=membership.badge_text(payload)
            label=member['label']
            if label is not None:
                label.setText(member['text'] or '')
                label.setVisible(bool(member['text']))
        cached_count=self.read_json('own-follower-count') if own else None
        follower={'count':cached_count if type(cached_count) is int and cached_count>=0 else None,'button':None}
        def set_count(n):
            if type(n) is not int or n<0:return
            follower['count']=n
            if follower['button']:follower['button'].setText(f'粉丝  {n}  ›')
        def work():
            n=self.api.call(SOCIAL,{'network':1,'user':h})
            s=self.api.call(SOCIAL,{'user':h,'member_detail':1})
            posts=self.api.call('/api/friend-media',{'mode':'person','user':h,'limit':1}).get('items',[])
            return [n,s,posts]
        def done(d,e):
            if e:
                if e.status in (403,404):
                    self.clear_items(l);l.addWidget(wrap('这个主页暂不可查看。','Muted'))
                self.notice(d,e);return
            while l.count():
                w=l.takeAt(0).widget()
                if w:w.hide();w.deleteLater()
            n,s,posts=d
            bio,b=panel('Card',QHBoxLayout);b.setSpacing(14);b.addWidget(self.portrait(n,62,False))
            names=QVBoxLayout()
            title=QHBoxLayout();title.setSpacing(7)
            title.addWidget(wrap(win_chat.display_name(self,n,profile=True),'Title'))
            if any(data.get('username')==h and data.get('is_site_owner') is True for data in (n,s)):
                owner_badge=wrap('站长','SiteOwnerBadge')
                owner_badge.setWordWrap(False)
                title.addWidget(owner_badge,0,Qt.AlignmentFlag.AlignVCenter)
            badge_text=member['text'] if own else membership.profile_badge_text(s,h)
            badge=wrap(badge_text or '','MembershipBadge')
            badge.setWordWrap(False)
            title.addWidget(badge,0,Qt.AlignmentFlag.AlignVCenter)
            if own:member['label']=badge
            title.addStretch(1);names.addLayout(title)
            names.addWidget(wrap('@'+h,'Muted'));b.addLayout(names,1)
            if n.get('self'):
                b.addWidget(self.balance_card());b.addWidget(button('修改信息',self.edit_profile,'Primary'))
            else:
                b.addWidget(button('已关注' if n.get('following') else '回关' if n.get('follows_you') else '关注',lambda:self.follow(h,not n.get('following'))))
                b.addWidget(button('发消息',lambda:self.open_dm_from_profile(h,n),'Primary'))
            l.addWidget(bio)
            badge.setVisible(bool(badge_text))
            stat,x=panel('Card',QHBoxLayout)
            for title,count in [('关注',n.get('following_count',0)),('粉丝',n.get('follower_count',0)),('动态',s.get('posts',0)),('获赞',s.get('likes',0))]:
                if own and title=='粉丝':
                    if follower['count'] is None:set_count(n.get('follower_count'))
                    visible='—' if follower['count'] is None else str(follower['count'])
                    follow_button=button(f'粉丝  {visible}  ›',self.own_followers,'Row')
                    follow_button.setAccessibleName('查看我的粉丝列表')
                    x.addWidget(follow_button,1)
                    follower['button']=follow_button
                else:
                    cell,c=panel();c.addWidget(wrap(str(count),'PaneTitle'));c.addWidget(wrap(title,'Muted'));x.addWidget(cell,1)
            l.addWidget(stat)
            if not n.get('self'):
                l.addWidget(button('取消主页点赞' if s.get('liked') else '给主页点赞',lambda:self.job(lambda:self.api.call(SOCIAL,body={'user':h,'like':not s.get('liked')}),lambda d,e:self.notice(d,e,lambda _:self.open_profile(h)),'view')))
            if posts or n.get('self'):
                card,card_l=panel('Card')
                label='我的朋友圈' if n.get('self') else 'TA 的朋友圈'
                card_l.addWidget(button(label+'    ›',lambda:self.moments(person=h),'Row'))
                if posts:
                    item=posts[0];row=QHBoxLayout();text=QVBoxLayout()
                    body=item.get('body','')
                    text.addWidget(wrap(body[:180]+('…' if len(body)>180 else '')))
                    text.addWidget(wrap(stamp(item.get('created_at')),'Muted'))
                    row.addLayout(text,1)
                    for photo in item.get('photos',[])[:3]:
                        row.addWidget(moment_photo(self,photo,74,74))
                    card_l.addLayout(row)
                l.addWidget(card)
            l.addStretch()
        if own:
            if not self.read_json('read:profile:'+h):
                done([dict(self.owner,self=True,following_count='—'),{'posts':'—','likes':'—'},[]],None)
            def refreshed(n,error):
                if error or not isinstance(n,dict):return
                value=n.get('follower_count')
                if type(value) is int and value>=0:
                    self.write_json('own-follower-count',value);set_count(value)
            self.job(lambda:membership.fetch(self.api,h),update_member,'view',priority=4)
            self.job(lambda:self.api.call(SOCIAL,{'network':1,'user':h}),refreshed,'view',priority=3)
        self.cached_job('profile:'+h,work,done)

    def success_popup(self,title,message):
        QMessageBox.information(self,title,message)

    def balance_card(self):
        card,l=panel('ProfileBalance',QHBoxLayout);l.setContentsMargins(0,3,1,3);l.setSpacing(4)
        state={'visible':False,'data':None}
        text=wrap('剩余****潼币');text.setWordWrap(False)
        def toggle():
            state['visible']=not state['visible'];draw()
        eye=button('',toggle,'ChromeButton','eye_closed');eye.setFixedSize(31,31);eye.setIconSize(QSize(21,21));l.addWidget(eye)
        l.addWidget(text)
        def draw():
            show=state['visible'];d=state['data'];caption='****'
            if show:
                try:
                    if d and d.get('balance_quanta') is not None:
                        from decimal import ROUND_DOWN
                        val=(Decimal(str(d['balance_quanta']))/Decimal(str(d.get('units_per_coin') or 36000000000000))).quantize(Decimal('.0001'),rounding=ROUND_DOWN)
                    elif d and d.get('balance_cents') is not None:val=Decimal(d['balance_cents'])/100
                    else:val=None
                    if val is None:caption='暂不可用'
                    else:
                        caption=format(val,'f')
                        if '.' in caption:caption=caption.rstrip('0').rstrip('.')
                except (InvalidOperation,ValueError,ZeroDivisionError):caption='暂不可用'
            text.setText('余额暂不可用' if show and caption=='暂不可用' else '剩余'+caption+'潼币')
            eye.setIcon(icon('eye_open' if show else 'eye_closed'));eye.setAccessibleName('隐藏潼币余额' if show else '显示潼币余额')
        def done(d,error):
            # A fresh profile can rebuild the card without changing the view epoch.
            if not error and isValid(text) and isValid(eye):
                state['data']=d;draw()
        draw();self.cached_job('wallet',self.api.account,done,'view')
        return card

    def edit_profile(self):
        if not self.owner:return
        d=QDialog(self);d.setWindowTitle('修改信息');d.setMinimumWidth(380);l=QVBoxLayout(d)
        nickname=QLineEdit(name(self.owner));nickname.setMaxLength(40);l.addWidget(wrap('昵称'));l.addWidget(nickname)
        status=wrap('','Muted');l.addWidget(status)
        def busy(on):
            nickname.setEnabled(not on);pic.setEnabled(not on);save.setEnabled(not on)
        def saved(e,kind,new_value=None):
            busy(False)
            if e:status.setText(str(e));return
            h=self.owner.get('username')
            if kind=='昵称' and h:
                self.owner['nickname']=new_value
            if kind=='头像' and h:
                self.avatar_cache.pop(h,None);self.avatar_checked.pop(h,None)
                self.private_put('avatar:'+h,new_value)
            d.accept();self.success_popup(kind+'修改成功','新'+kind+'已保存。')
            self.connect_session();self.my_page()
        def new_picture():
            f,_=QFileDialog.getOpenFileName(d,'选择头像','','照片 (*.jpg *.jpeg *.png *.webp *.bmp)')
            if not f:return
            from avatar_crop import crop_avatar
            try:raw=crop_avatar(d,f)
            except (ValueError,OSError) as e:status.setText(str(e));return
            if raw is None:return
            busy(True)
            self.job(lambda:self.api.call('/api/user-avatar',body={'image':base64.b64encode(raw).decode()}),lambda _,e:saved(e,'头像',raw))
        def new_name():
            value=nickname.text().strip()
            if not value:status.setText('请输入昵称。');return
            busy(True)
            self.job(lambda:self.api.rpc('nickname_save',nickname=value),lambda _,e:saved(e,'昵称',value))
        pic=button('选择并裁剪头像',new_picture);save=button('保存昵称',new_name,'Primary')
        l.addWidget(pic);l.addWidget(save);d.exec()

    def wallet(self):
        _,_,l=self.page('钱包',('wallet',None))
        w=wrap('正在读取余额…','Title');l.addWidget(w)
        l.addWidget(wrap('潼币仅在站内使用。转账请点好友聊天输入框下方的转账图标。','Muted'));l.addStretch()
        def done(d,e):
            w.setText(str(e) if e else f"{Decimal(d.get('balance_cents',0))/100:.2f} 潼币")
        self.cached_job('wallet',self.api.account,done,'view')

    def follow(self,h,on,finished=None):
        self.job(lambda:self.api.call(SOCIAL,{'network':1},{'user':h,'follow':on}),lambda d,e:self.notice(d,e,lambda _: (finished() if finished else self.open_profile(h),self.tick())),'view')

    def open_dm_from_profile(self,h,d):
        tid=d.get('thread_id')
        if tid:self.switch('chat');self.open_thread(tid);return
        if not d.get('friend') and QMessageBox.question(self,'申请聊天','向 '+name(d)+' 发送聊天请求？')!=QMessageBox.StandardButton.Yes:return
        a='friend_open' if d.get('friend') else 'request'
        def ok(x):
            self.switch('chat');self.open_thread(x['id']);self.tick()
        self.job(lambda:self.api.call(DM,body={'action':a,'handle':h}),lambda r,e:self.notice(r,e,ok),'view')

    @staticmethod
    def clear_items(layout):
        while layout.count():
            item=layout.takeAt(0);w=item.widget()
            if w:w.hide();w.deleteLater()

    def followers(self):
        if not self.owner:self.sign_in_dialog(self.followers);return
        _,_,l=self.page('新关注我的',('followers',None));acknowledged=set()
        def done(d,e):
            if e:self.notice(d,e);return
            self.clear_items(l)
            unread=[]
            if not d['items']:l.addWidget(wrap('暂无新关注。','Muted'))
            for n in d['items']:
                row,r=panel('Card',QHBoxLayout);r.addWidget(self.portrait(n));r.addWidget(button(name(n),lambda h=n['username']:self.open_profile(h),'Row'),1)
                r.addWidget(wrap(stamp(n.get('followed_at')),'Muted'))
                if not n.get('following'):r.addWidget(button('回关',lambda h=n['username']:self.follow(h,True,self.followers),'Primary'))
                if n.get('unread') and n.get('event_id'):unread.append(n['event_id'])
                l.addWidget(row)
            l.addStretch()
            new=set(unread)-acknowledged
            if new:acknowledged.update(new);self.ack('followers',list(new))
        self.cached_job('followers',lambda:self.api.call(SOCIAL,{'network':1,'view':'followers'}),done)

    def own_followers(self):
        if not self.owner:self.sign_in_dialog(self.own_followers);return
        _,_,l=self.page('我的粉丝',('own_followers',None))
        scroll=QScrollArea();scroll.setWidgetResizable(True)
        scroll.setFrameShape(QFrame.Shape.NoFrame)
        pane,rows=panel('Canvas');scroll.setWidget(pane);l.addWidget(scroll,1)
        caption=wrap('','Muted');l.addWidget(caption)
        seen=set()
        state={'has_more':False,'after':None,'busy':False}
        def draw(payload,replace):
            items=payload.get('items',[]) if isinstance(payload,dict) else []
            if not isinstance(items,list):return
            if replace:seen.clear();self.clear_items(rows)
            valid=[p for p in items if isinstance(p,dict) and isinstance(p.get('username'),str) and handle(p['username'])]
            for person in valid:
                username=person['username']
                if username in seen:continue
                seen.add(username)
                row,r=panel('Card',QHBoxLayout);r.addWidget(self.portrait(person,42))
                r.addWidget(button(name(person),lambda h=username:self.open_profile(h),'Row'),1)
                r.addWidget(wrap('@'+username,'Muted'));rows.addWidget(row)
            state['after']=valid[-1]['username'] if valid else state['after']
            state['has_more']=bool(payload.get('has_more') and valid)
            caption.setText('暂无粉丝。' if not seen else '')
            more.setVisible(state['has_more'])
        def load(first):
            if state['busy']:return
            after=None if first else state['after']
            if not first and not after:return
            args={'network':1,'view':'my_followers'}
            if after:args['after']=after
            state['busy']=True;more.setEnabled(False)
            def done(d,e):
                state['busy']=False;more.setEnabled(True)
                if e:
                    if not seen:caption.setText(str(e))
                    elif not first:caption.setText('加载下一页失败，可以重试。')
                    return
                if not isinstance(d,dict) or not isinstance(d.get('items'),list):
                    if not seen:caption.setText('粉丝列表暂不可用。')
                    return
                if first:self.write_json('own-followers:first',d)
                draw(d,first)
                if after and state['after']==after:
                    state['has_more']=False;more.hide()
            self.job(lambda:self.api.call(SOCIAL,args),done,'view')
        more=button('查看更多',lambda:load(False));more.hide();l.addWidget(more)
        data=self.read_json('own-followers:first')
        if isinstance(data,dict):draw(data,True)
        load(True)

    def ack(self,view,ids):
        self.job(lambda:self.api.call(SOCIAL,{'network':1},{'action':'ack','view':view,'ids':ids}),lambda *_:self.tick(),'view')

    def section_scroll(self,layout,width=744,center=True):
        scroll=QScrollArea();scroll.setWidgetResizable(True)
        scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        view,outer=panel('Canvas');outer.setContentsMargins(0,2,6,8);outer.setSpacing(0)
        content,box=panel('Canvas')
        box.setContentsMargins(2,3,2,12);box.setSpacing(12)
        if center:
            rail=QHBoxLayout();rail.setSpacing(0);rail.addStretch(1)
            content.setMaximumWidth(width)
            rail.addWidget(content,14);rail.addStretch(1);outer.addLayout(rail)
        else:
            outer.addWidget(content)
        # Always put spare space below the content, even in a tall window.
        outer.addStretch(1)
        scroll.setWidget(view);layout.addWidget(scroll,1)
        return box

    def settings_card(self,layout,title,description=None):
        card,rows=panel('SettingCard');card.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        rows.setContentsMargins(15,12,15,13);rows.setSpacing(9)
        rows.addWidget(wrap(title,'SettingsTitle'))
        if description:rows.addWidget(wrap(description,'Muted'))
        layout.addWidget(card)
        return rows

    def settings_rule(self,rows):
        line=QFrame();line.setObjectName('SettingsRule');line.setFixedHeight(1);rows.addWidget(line)

    def settings_control(self,rows,title,description,control):
        row=QHBoxLayout();row.setSpacing(14)
        labels=QVBoxLayout();labels.setSpacing(2)
        labels.addWidget(wrap(title));labels.addWidget(wrap(description,'Muted'))
        row.addLayout(labels,1);row.addWidget(control)
        control.setAccessibleName(title)
        rows.addLayout(row)

    def settings_page(self):
        _,_,layout=self.page('通用',('settings',None))
        l=self.section_scroll(layout)
        general=self.settings_card(l,'外观')
        c=QComboBox();c.addItems(['跟随系统','浅色','深色']);c.setMinimumWidth(135)
        modes=['system','light','dark']
        c.setCurrentIndex(modes.index(self.settings.value('theme','system')) if self.settings.value('theme','system') in modes else 0)
        def change(i):
            if i<0:return
            self.settings.setValue('theme',modes[i]);self.apply_theme()
        c.currentIndexChanged.connect(change)
        self.settings_control(general,'颜色模式','切换浅色或深色主题。',c)
        notice=self.settings_card(l,'消息提醒','仅在潼Chat 运行期间生效。')
        for i,(key,label,detail) in enumerate([
            ('dm','聊天消息','收到新的聊天消息时提醒。'),
            ('follow','新关注','有人关注你时提醒。'),
            ('moments','朋友圈互动','收到点赞、评论或提及时提醒。')]):
            if i:self.settings_rule(notice)
            check=QCheckBox();check.setObjectName('SettingToggle')
            check.setCursor(Qt.CursorShape.PointingHandCursor)
            check.setChecked(self.settings.value('notice/'+key,True,type=bool))
            check.toggled.connect(lambda on,k=key:self.settings.setValue('notice/'+k,on))
            self.settings_control(notice,label,detail,check)
        window=self.settings_card(l,'窗口')
        actions=['每次询问','彻底退出软件','在后台继续运行'];values=['ask','exit','background']
        close=QComboBox();close.addItems(actions);close.setMinimumWidth(152);close.setCurrentIndex(values.index(self.close_mode()))
        close.currentIndexChanged.connect(lambda i:self.settings.setValue('window/close_action',values[i]) if i>=0 else None)
        self.settings_control(window,'点击关闭按钮时','设置关闭主窗口后的行为。',close)
        account=self.settings_card(l,'账号与反馈')
        account.addWidget(button('投诉与反馈  ›',self.feedback,'SettingsLink'))
        account.addWidget(button('退出登录',self.logout,'SettingsDanger') if self.owner else button('登录潼Chat  ›',self.sign_in_dialog,'SettingsLink'))

    def open_update_status(self):
        from update_client import update_controller
        controller=update_controller(self,APP_VERSION)
        if controller:controller.activate()

    def set_automatic_updates(self,enabled):
        self.settings.setValue('updates/automatic',enabled)
        controller=getattr(self,'_tongchat_updates',None)
        if controller:controller.preference_changed()

    def about_page(self):
        _,_,layout=self.page('关于潼Chat',('about',None))
        l=self.section_scroll(layout)
        hero,outer=panel('DiscoverHero');hero.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        outer.setContentsMargins(17,13,17,15);outer.setSpacing(3)
        outer.addWidget(wrap('WINDOWS 原生版','ToolEyebrow'));outer.addWidget(wrap('潼Chat','DiscoverTitle'))
        outer.addWidget(wrap('版本 '+APP_VERSION,'Muted'));l.addWidget(hero)
        version=self.settings_card(l,'版本更新')
        auto=QCheckBox();auto.setObjectName('SettingToggle');auto.setCursor(Qt.CursorShape.PointingHandCursor)
        auto.setChecked(self.settings.value('updates/automatic',True,type=bool))
        auto.toggled.connect(self.set_automatic_updates)
        self.settings_control(version,'发现新版本时自动更新','在后台下载；由你确认重启安装。',auto)
        self.settings_rule(version)
        from update_client import manual_update_check
        version.addWidget(button('检查更新  ›',lambda:manual_update_check(self,APP_VERSION),'SettingsLink'))
        help_card=self.settings_card(l,'潼Chat帮助','使用或更新遇到问题，可以直接问 AI 客服。')
        help_card.addWidget(button('询问客服  ›',self.open_support_from_settings,'SettingsLink'))
        help_card.addWidget(button('投诉结果  ›',self.complaint_results,'SettingsLink'))

    def open_support_from_settings(self):
        self.switch('chat')
        self.open_ai('support')

    def complaint_results(self):
        if not self.owner:self.sign_in_dialog(self.complaint_results);return
        _,_,l=self.page('投诉结果',('complaint_results',None))
        scroll=QScrollArea();scroll.setFrameShape(QFrame.Shape.NoFrame);scroll.setWidgetResizable(True)
        content,rows=panel('Canvas');scroll.setWidget(content)
        l.addWidget(scroll,1)
        label=wrap('正在查询…','Muted');rows.addWidget(label);rows.addStretch()
        states={'new':'已提交','in_review':'处理中','resolved':'已处理','closed':'已关闭'}
        def done(data,error):
            if error:label.setText(str(error));return
            if not isinstance(data,dict) or not isinstance(data.get('items'),list):
                label.setText('暂时无法查询投诉结果。');return
            self.clear_items(rows)
            valid=[r for r in data['items'] if isinstance(r,dict) and r.get('category') in ('complaint','appeal')]
            if not valid:rows.addWidget(wrap('暂无投诉记录。','Muted'))
            for entry in valid:
                box,card=panel('Card')
                title=entry.get('subject') or '投诉'
                card.addWidget(wrap(title,'PaneTitle'))
                card.addWidget(wrap(states.get(entry.get('status'),'状态未知')+'   '+stamp(entry.get('created_at')),'Muted'))
                if entry.get('id'):card.addWidget(wrap('编号 '+str(entry['id']),'Muted'))
                if entry.get('resolution_reply'):
                    card.addWidget(wrap('处理结果','PaneTitle'))
                    card.addWidget(wrap(entry['resolution_reply']))
                if entry.get('resolved_at'):card.addWidget(wrap('处理时间 '+stamp(entry['resolved_at']),'Muted'))
                rows.addWidget(box)
            rows.addStretch()
        self.job(lambda:self.api.rpc('complaint_results'),done,'view',priority=1)

    def logout(self):
        if QMessageBox.question(self,'退出登录','确定退出当前账号？')!=QMessageBox.StandardButton.Yes:return
        self.reset();self.job(self.api.logout,lambda *_:self.settings_page(),'global')

    def feedback(self):
        if not self.owner:self.sign_in_dialog(self.feedback);return
        _,_,layout=self.page('投诉与反馈',('feedback',None))
        l=self.settings_card(self.section_scroll(layout),'告诉我们遇到了什么','请不要填写密码或验证码。')
        category=QComboBox()
        for label,key in [('问题反馈','bug'),('功能建议','suggestion'),('投诉','complaint'),('其他','other')]:category.addItem(label,key)
        category.setAccessibleName('反馈类型');l.addWidget(category)
        title=QLineEdit();title.setPlaceholderText('标题');title.setAccessibleName('标题')
        body=QTextEdit();body.setPlaceholderText('请描述问题…');body.setAccessibleName('反馈内容');body.setMinimumHeight(125)
        l.addWidget(title);l.addWidget(body,1);status=wrap('','Muted');l.addWidget(status)
        def send():
            t,b=title.text().strip(),body.toPlainText().strip()
            if not t or not b:return
            def done(d,e):
                status.setText(str(e) if e else '反馈已提交。')
                if not e:title.clear();body.clear()
            self.job(lambda:self.api.rpc('feedback_create',category=category.currentData(),subject=t,body=b),done,'view')
        l.addWidget(button('提交',send,'Primary'))

    def moments(self,person=None,post=None):
        title=('朋友圈回复' if post else '个人朋友圈' if person else '朋友圈')
        hl,_,l=self.page(title,('moments',person,post),back=(lambda:self.go_back() if self.routes else self.moments(person)) if post else None)
        rows=[];more=False;latest_request=0;loading=False;first_loaded=False;stream=None
        def top(label,desc,fn):
            b=button('',fn,'Action',label);b.setIconSize(QSize(20,20));b.setFixedSize(38,35);b.setAccessibleName(desc)
            hl.insertWidget(max(0,hl.count()-1),b)
            return b
        top('social_refresh','刷新朋友圈',lambda:load(False,reload=True))
        if self.owner and not person and not post:
            bell=top('social_bell','互动消息',self.moment_notices)
            self._moment_bell_dot=win_chat.red_dot(QLabel('',bell))
            self._moment_bell_dot.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
            self._moment_bell_dot.move(bell.width()-12,4)
            self.update_moment_bell()
        if self.owner and (not person or post):
            top('social_compose','发表回复' if post else '发表动态',lambda:self.compose_moment(post,lambda:load(False,reload=True)))
        scroll=QScrollArea();scroll.setFrameShape(QFrame.Shape.NoFrame);scroll.setWidgetResizable(True)
        view,v=panel('Canvas');v.setSpacing(12);v.setContentsMargins(8,8,12,8);scroll.setWidget(view)
        if post:
            original,original_box=panel('Card')
            original.hide();l.addWidget(original)
            def post_header(d,e):
                if e or not d.get('item'):return
                item=d['item']
                while original_box.count():
                    w=original_box.takeAt(0).widget()
                    if w:w.hide();w.deleteLater()
                original_box.addWidget(wrap(name(item)+'  ·  '+stamp(item.get('created_at')),'Muted'))
                original_box.addWidget(wrap(item.get('body','')[:300]))
                original.show()
            self.cached_job('moment:'+post,lambda:self.api.call('/api/friend-media',{'post':post}),post_header)
        l.addWidget(scroll,1);hint=wrap('','Muted');hint.hide();l.addWidget(hint)
        cached_prefix='moments:'+('replies:'+post if post else 'person:'+person if person else 'feed')
        def load(append,reload=False):
            nonlocal loading,latest_request
            if stream is not None:
                if append:stream.append()
                else:stream.start(reuse_cache=not reload)
                return
            if append and (loading or not rows):return
            loading=True;latest_request+=1;request=latest_request
            cursor=rows[-1] if append else None
            q={'parent':post} if post else {'mode':'person','user':person,'limit':12} if person else {}
            if cursor:q.update(before=cursor['created_at'],prior=cursor['id'])
            def done(d,e):
                nonlocal loading,more,first_loaded
                if request!=latest_request:return
                loading=False
                if e:
                    if e.status in (401,403,404) and not append:
                        rows.clear()
                        self.clear_items(v)
                    if not first_loaded or e.status in (401,403,404):
                        hint.setText(str(e));hint.show()
                    return
                first_loaded=True;hint.hide()
                if not append:rows.clear()
                known={r['id'] for r in rows}
                rows.extend(r for r in d['items'] if r['id'] not in known)
                more=d.get('has_more',False);render()
            k=cached_prefix+(':'+cursor['id'] if cursor else '')
            self.cached_job(k,lambda:self.api.call('/api/friend-media' if person and not post else MOMENTS,q),done)
        def card_for(r):
            card,cl=panel('Card');cl.setContentsMargins(13,12,14,12);cl.setSpacing(6)
            content,row=panel('Canvas',QHBoxLayout);row.setContentsMargins(0,0,0,0);row.setSpacing(10)
            row.addWidget(self.portrait(r,38),0,Qt.AlignmentFlag.AlignTop)
            rest,r_l=panel('Canvas');r_l.setContentsMargins(0,0,0,0);row.addWidget(rest,1)
            r_l.addWidget(button(name(r),lambda h=r['username']:self.open_profile(h),'Row'),0,Qt.AlignmentFlag.AlignLeft)
            r_l.addWidget(wrap(r.get('body','')))
            if r.get('photos'):
                photos=QHBoxLayout();photos.setSpacing(8)
                for photo in r['photos']:
                    photos.addWidget(moment_photo(self,photo,185 if len(r['photos'])>1 else 365,185))
                photos.addStretch();r_l.addLayout(photos)
            controls=QHBoxLayout();controls.addWidget(wrap(stamp(r.get('created_at')),'Muted'));controls.addStretch()
            likes=button(('♥ ' if r.get('liked') else '♡ ')+str(r.get('likes',0)),lambda:None)
            def liked(_checked=False,r=r,b=likes):
                if not self.owner:self.sign_in_dialog();return
                b.setEnabled(False)
                def done(d,e):
                    try:
                        b.setEnabled(True)
                        if e:self.notice(d,e);return
                        r.update(d);b.setText(('♥ ' if r.get('liked') else '♡ ')+str(r.get('likes',0)))
                    except RuntimeError:pass
                self.job(lambda:self.api.call(MOMENTS,body={'action':'like','id':r['id'],'on':not r.get('liked')}),done,'view')
            likes.clicked.connect(liked)
            controls.addWidget(likes)
            controls.addWidget(button('评论 '+str(r.get('replies',0)),lambda id=r['id']:self.moments(person,post=id)))
            r_l.addLayout(controls)
            if not post and r.get('replies',0):
                comments,comment_rows=panel('BubbleIn')
                comment_rows.setContentsMargins(7,4,7,4)
                comments.hide();r_l.addWidget(comments)
                def display_comments(d,e,comments=comments,comment_rows=comment_rows):
                    if e:return
                    try:
                        moment_comment(self,panel,d.get('items',[]),comment_rows)
                        comments.setVisible(bool(d.get('items')))
                    except RuntimeError:pass
                comment_id=r['id']
                self.cached_job('moments:replies:'+comment_id,
                                lambda i=comment_id:self.api.call(MOMENTS,{'parent':i}),
                                display_comments)
            cl.addWidget(content)
            return card
        def render():
            bar=scroll.verticalScrollBar();y=bar.value()
            self.clear_items(v)
            if not rows:v.addWidget(wrap('还没有回复。','Muted'))
            for r in rows:v.addWidget(card_for(r))
            if more:v.addWidget(button('加载更多',lambda:load(True)),0,Qt.AlignmentFlag.AlignHCenter)
            v.addStretch()
            QTimer.singleShot(0,scroll,lambda:bar.setValue(y))
        if not post:
            from moment_stream import MomentStream
            scope='person:'+person if person else 'feed'
            endpoint='/api/friend-media' if person else MOMENTS
            cards={}
            empty=wrap('','Muted')
            more_button=button('加载下一条',lambda:load(True),'DiscoverOpen')
            v.addWidget(empty)
            v.addWidget(more_button,0,Qt.AlignmentFlag.AlignHCenter)
            v.addStretch()
            def render_stream(entries,has_next,busy,error):
                bar=scroll.verticalScrollBar();y=bar.value()
                ids={item['id'] for item in entries}
                for ident in tuple(cards):
                    if ident not in ids:
                        _,widget=cards.pop(ident);v.removeWidget(widget);widget.hide();widget.deleteLater()
                for pos,item in enumerate(entries):
                    ident=item['id']
                    current=cards.get(ident)
                    if not current or current[0]!=item:
                        if current:
                            widget=current[1];v.removeWidget(widget);widget.hide();widget.deleteLater()
                        widget=card_for(item)
                        cards[ident]=(item,widget)
                    else:
                        widget=current[1]
                        entries[pos]=current[0]  # Preserve callbacks tied to the rendered record.
                    if v.indexOf(widget)!=pos:
                        v.removeWidget(widget);v.insertWidget(pos,widget)
                empty.setText('正在载入朋友圈…' if busy else '暂无动态。')
                empty.setVisible(not entries and not error)
                more_button.setVisible(has_next and bool(entries))
                more_button.setEnabled(not busy)
                more_button.setText('加载下一条' if not busy else '正在加载…')
                hint.setText(error);hint.setVisible(bool(error))
                v.activate()
                bar.setValue(y)
            def load_card(cursor,callback):
                q={'mode':'person','user':person,'limit':1} if person else {'limit':1}
                if cursor:q.update(before=cursor['created_at'],prior=cursor['id'])
                self.job(lambda:self.api.call(endpoint,q),callback,'view',priority=2)
            def forget_card(key):
                forget=getattr(self.api,'forget_private',None)
                if forget and self.owner:forget(self.owner['username'],key)
            def read_card(key):
                return self.read_json(key[5:]) if self.owner else None
            def write_card(key,value):
                if self.owner:self.write_json(key[5:],value)
            def scroll_gap(position):
                widgets=(widget for _,widget in cards.values())
                card=next((widget for widget in sorted(widgets,key=lambda w:w.y())
                           if widget.y()+widget.height()>position),None)
                return max(64,(card.height() if card else 72)+v.spacing())
            stream=MomentStream(scroll,scope,request=load_card,read=read_card,write=write_card,
                                forget=forget_card,render=render_stream,gap=scroll_gap)
        load(False)

    def compose_moment(self,post,refresh):
        from moment_compose import compose_moment
        return compose_moment(self,post,refresh)

    def moment_notices(self):
        _,_,l=self.page('互动消息',('notices',None))
        shown=[];state={'busy':False,'cursor':None,'has_more':False}
        items_widget,items_layout=panel('Canvas')
        scroller=QScrollArea();scroller.setWidgetResizable(True);scroller.setWidget(items_widget)
        l.addWidget(scroller,1)
        def draw():
            self.clear_items(items_layout)
            for r in shown:
                desc='赞了你的动态' if r['type']=='moment_like' else '提到了你'
                lnk=button(name(r)+' '+desc,lambda p=r.get('root_id') or r.get('post_id'):self.moments(post=p))
                items_layout.addWidget(lnk)
            if not shown:items_layout.addWidget(wrap('暂无互动消息。','Muted'))
            items_layout.addStretch()
            more.setVisible(state['has_more'])
        def load(append=False):
            if state['busy'] or append and not state['cursor']:return
            state['busy']=True;more.setEnabled(False)
            query={'network':1,'view':'moment_notices'}
            if append:query.update(before=state['cursor'][0],prior=state['cursor'][1])
            def done(d,e):
                state['busy']=False;more.setEnabled(True)
                if e:self.notice(d,e);return
                incoming=d['items']
                if not append:self.write_json('read:moment-notices',d);shown.clear()
                seen={r['id'] for r in shown}
                shown.extend(r for r in incoming if r['id'] not in seen)
                state['has_more']=bool(d.get('has_more') and incoming)
                state['cursor']=(incoming[-1]['created_at'],incoming[-1]['id']) if state['has_more'] else None
                draw()
                unread=[r['id'] for r in incoming if r.get('unread')]
                if unread:self.ack_moment_notices(unread)
                elif not append:
                    count=d.get('unread_count')
                    if type(count) is int and count>=0:
                        self._moment_badge_revision+=1;self.set_moment_unread(count)
            self.job(lambda:self.api.call(SOCIAL,query),done,'view')
        more=button('加载更早互动',lambda:load(True));more.hide();l.addWidget(more)
        cached=self.read_json('read:moment-notices')
        if isinstance(cached,dict):
            shown.extend(cached.get('items',[]));draw()
        load()

    def ai_records(self,peer):
        if peer not in self.ai_threads:
            self.ai_threads[peer]=ai_chat.normalized(self.read_json('ai:'+peer),recovering=True)
        return self.ai_threads[peer]

    def draw_ai(self,peer,hint=None):
        if self.active!=('ai',peer):return
        self.messages=self.ai_records(peer)
        waiting=peer in self.ai_pacing or any(m.get('delivery')=='sending' for m in self.messages)
        self.send.setEnabled(not waiting)
        if hint is not None:self.hint.setText(hint)
        elif peer in self.ai_pacing:self.hint.setText('AI 正在回复…')
        elif waiting:self.hint.setText('等待 AI 回复…')
        else:self.hint.setText('AI · 回答仅供参考')
        self.render_chat()

    def open_ai(self,peer):
        hl,_,l=self.page('网站客服' if peer=='support' else 'Bowen 分身',('ai',peer))
        hl.insertWidget(0,ai_portrait(self,peer,36))
        self.thread_meta=None;self.last_render=None;self.messages=[];self.cards=[]
        self.chat_rows={};self.chat_text_rows={}
        self.make_conversation(l,False)
        self.draw_ai(peer)
        self.poll_ai_chat()

    def send_ai(self,question):
        peer=self.active[1];records=self.ai_records(peer)
        if peer in self.ai_pacing or any(m.get('delivery')=='sending' for m in records):return
        new=self.ai_row(question,True,records)
        if not self.owner:new['_local_only']=True
        if self.message_quote:
            ref,preview=self.message_quote
            new.update(reply_to_id=ref,reply_preview=preview)
        if peer=='avatar' and self.owner:
            saved=self.read_json('avatar-voice-user-count')
            count=(saved if type(saved) is int and saved>=0 else 0)+1
            self.write_json('avatar-voice-user-count',count)
            kind=avatar_voice.trigger(question,count)
            if kind:new['voice_trigger']=kind
        records.append(new)
        self.editor.clear();chat_actions.clear_quote(self)
        self.transmit_ai(peer,new)

    @staticmethod
    def ai_row(msg,mine,records):
        now=datetime.now().astimezone()
        latest=max((message_order(r)[0] for r in records),default=0)
        if latest>=now.timestamp()-.002:
            now=datetime.fromtimestamp(latest+.002,tz=now.tzinfo)
        return {'id':uid(),'body':msg,'mine':mine,'created_at':now.isoformat(timespec='milliseconds')}

    def retry_ai(self,peer,ident):
        if self.active!=('ai',peer):return
        records=self.ai_records(peer)
        if peer in self.ai_pacing or any(m.get('delivery')=='sending' for m in records):return
        row=next((m for m in records if m['id']==ident and m.get('delivery')=='failed'),None)
        if row:self.transmit_ai(peer,row)

    def transmit_ai(self,peer,row):
        ident=row['id'];row['delivery']='sending'
        question=row['body'];signed=bool(self.owner)
        if row.get('reply_preview'):
            question='引用（聊天原文）：'+row['reply_preview']+'\n回复：'+question
        history=ai_chat.context(self.ai_records(peer),ident)
        model=self.api.ai_call
        self.draw_ai(peer)
        self.write_json('ai:'+peer,self.ai_records(peer))
        def done(answer,error):
            records=self.ai_records(peer)
            current=next((m for m in records if m['id']==ident and m.get('delivery')=='sending'),None)
            if current is None:return
            if error:
                current['delivery']='failed'
                self.write_json('ai:'+peer,records)
                self.draw_ai(peer,'AI 回复失败，点消息旁的红色感叹号重试。')
                return
            current.pop('delivery',None)
            parts=(avatar_voice.chunks(answer) if peer=='avatar' else [answer]) or [answer]
            self.pace_ai(peer,current,parts,signed)
        self.job(lambda:ai_chat.model_reply(model,peer,question,history),done,'session',priority=5,pool=self.ai_pool)

    def pace_ai(self,peer,question,parts,signed):
        session,epoch=self.session,self.view_epoch
        exchange=[dict(question)]
        if not signed:question['_local_only']=True
        self.ai_pacing.add(peer)
        def show(index):
            if self.session!=session:return
            records=self.ai_records(peer)
            reply=self.ai_row(parts[index],False,records)
            if not signed:reply['_local_only']=True
            records.append(reply)
            exchange.append(reply)
            last=index+1==len(parts)
            if last:self.ai_pacing.discard(peer)
            self.write_json('ai:'+peer,records)
            self.draw_ai(peer)
            if not last:
                QTimer.singleShot(random.randint(2000,5000),self,lambda:show(index+1))
            else:
                if signed:self.sync_ai(peer,exchange)
                kind=question.get('voice_trigger')
                if signed and peer=='avatar' and kind and self.view_epoch==epoch and self.active==('ai',peer):
                    self.queue_avatar_voice(kind,session,epoch)
        show(0)

    def queue_avatar_voice(self,kind,session,epoch):
        pick=random.randrange(2**31)
        due=time.monotonic()+random.uniform(10,20)
        def ready(clip,error):
            if error:return # Text was already sent. A missed audio clip can't block chat.
            def display():
                if (session,epoch)!=(self.session,self.view_epoch) or self.active!=('ai','avatar'):return
                records=self.ai_records('avatar')
                row=self.ai_row('［AI 合成语音］',False,records)
                row['voice']=clip.meta
                records.append(row)
                self.ai_voice.remember(row['id'],clip)
                self.write_json('ai:avatar',records)
                self.draw_ai('avatar')
            QTimer.singleShot(max(0,round((due-time.monotonic())*1000)),self,display)
        self.job(lambda:avatar_voice.fetch(self.api,kind,pick),ready,'view',priority=2,pool=self.ai_pool)

    def sync_ai(self,peer,rows):
        endpoint_peer='help' if peer=='support' else 'avatar'
        def write():
            return self.api.record_ai_history(endpoint_peer,rows)
        def done(_, error):
            if error and self.active==('ai',peer) and self.send.isEnabled():
                self.hint.setText('AI 历史暂未同步，已保存在本机。')
        self.job(write,done,'session',priority=-2)

    def discover_home(self):
        _,_,layout=self.page('发现',('discover_home',None))
        box=self.section_scroll(layout,1160,False)
        hero,hl=panel('DiscoverHero');hero.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        hl.setContentsMargins(18,14,18,15);hl.setSpacing(4)
        hl.addWidget(wrap('潼Chat · 发现','ToolEyebrow'))
        hl.addWidget(wrap('发现工具和新动态','DiscoverTitle'))
        hl.addWidget(wrap('看看朋友圈，或者处理图片、文件和音视频。','Muted'))
        box.addWidget(hero)
        tiles=DiscoverGrid()
        tags=('社交','图片','文档','文档','音视频','休闲','音视频','生活')
        for index in (0,7,1,2,3,4,5,6):
            title,desc,pict=TOOLS[index]
            card,cl=panel('DiscoverCard');card.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
            cl.setContentsMargins(13,11,13,12);cl.setSpacing(6)
            header=QHBoxLayout()
            mark=QLabel();mark.setPixmap(icon(pict,23).pixmap(QSize(23,23)))
            header.addWidget(mark);header.addWidget(wrap(tags[index],'ToolEyebrow'),1)
            cl.addLayout(header)
            cl.addWidget(wrap(title,'ToolTitle'))
            description=wrap(desc,'Muted');description.setMinimumHeight(33)
            description.setSizePolicy(QSizePolicy.Policy.Ignored,QSizePolicy.Policy.Minimum)
            cl.addWidget(description,1)
            open_button=button('打开  ›',lambda n=index:self.open_tool(n),'DiscoverOpen')
            open_button.setAccessibleName('打开'+title);cl.addWidget(open_button)
            tiles.add_card(card)
        box.addWidget(tiles)

    def open_travel(self,ident=None):
        if self._conversation_owner:
            self._conversation_owner.restore_window()
            self._conversation_owner.open_travel(ident);return
        if not self.owner:
            self.sign_in_dialog(lambda:self.open_travel(ident));return
        from travel_native import Travel
        from trip_remote import RemoteStore
        def back():
            if prior and prior[0]=='thread':self.open_thread(prior[1])
            else:self.discover_home()
        prior=self.active
        _,_,layout=self.page('旅行行程',('tool',7),back=back)
        view=Travel(None,self,app=self)
        layout.addWidget(view,1)
        view.store=RemoteStore(self,view)
        QTimer.singleShot(0,view,lambda:view.open(ident) if ident else view.draw())

    def open_tool(self,num):
        if num==7:self.open_travel();return
        if num==0:self.moments();return
        header,_,layout=self.page(TOOLS[num][0],('tool',num),back=self.discover_home)
        mark=QLabel();mark.setPixmap(icon(TOOLS[num][2],22).pixmap(QSize(22,22)));header.insertWidget(1,mark)
        if num==6:
            from minutes_native import install_minutes
            install_minutes(self,layout);return
        from tools_ui import install
        install(self,num,layout)

    def close_mode(self):
        mode=self.settings.value('window/close_action','ask')
        return mode if mode in ('ask','exit','background') else 'ask'

    def restore_window(self):
        self._backgrounded=False
        if self.isMinimized():self.showNormal()
        else:self.show()
        self.raise_();self.activateWindow()

    def quit_for_update(self):
        self.settings.sync();self.exit_app()

    def exit_app(self):
        self._force_exit=True
        self.close()
        QApplication.quit()

    def choose_close(self):
        d=QDialog(self);d.setWindowTitle('关闭潼Chat');layout=QVBoxLayout(d)
        layout.addWidget(wrap('你想怎么关闭潼Chat？','PaneTitle'))
        bg=QRadioButton('在后台继续运行');ex=QRadioButton('彻底退出软件')
        layout.addWidget(bg);layout.addWidget(ex)
        if self.settings.value('window/last_close','background')=='exit':ex.setChecked(True)
        else:bg.setChecked(True)
        keep=QCheckBox('不再询问');layout.addWidget(keep)
        controls=QHBoxLayout();controls.addStretch();controls.addWidget(button('取消',d.reject));controls.addWidget(button('确定',d.accept,'Primary'));layout.addLayout(controls)
        if d.exec()!=QDialog.DialogCode.Accepted:return 'cancel'
        answer='background' if bg.isChecked() else 'exit'
        self.settings.setValue('window/last_close',answer)
        if keep.isChecked():self.settings.setValue('window/close_action',answer)
        return answer

    def closeEvent(self,event):
        if self._conversation_owner:
            master=self._conversation_owner
            self.cancel_voice();self.ai_voice.close();self.fast_chat_timer.stop()
            self.session+=1;self.view_epoch+=1;self.active=None
            if master._conversation_windows.get(getattr(self,'_conversation_tid',None)) is self:
                master._conversation_windows.pop(self._conversation_tid,None)
            if self not in master._closed_conversations:master._closed_conversations.append(self)
            def dispose():
                if not isValid(master) or not isValid(self):return
                if self.jobs or self.pool.activeThreadCount() or self.chat_pool.activeThreadCount():
                    QTimer.singleShot(150,master,dispose)
                    return
                if self in master._closed_conversations:master._closed_conversations.remove(self)
                self.deleteLater()
            QTimer.singleShot(0,master,dispose)
            super().closeEvent(event)
            return
        if self._close_deciding:event.ignore();return
        mode='exit' if self._force_exit else self.close_mode()
        if mode=='ask':
            self._close_deciding=True
            try:mode=self.choose_close()
            finally:self._close_deciding=False
        if mode=='cancel':event.ignore();return
        if mode=='background':
            self.cancel_voice();self._backgrounded=True;event.ignore()
            if self.tray:self.hide()
            else:self.showMinimized()
            return
        for window in list(self._conversation_windows.values()):window.close()
        self.cancel_voice()
        if self.tray:self.tray.hide()
        super().closeEvent(event)

def run():
    if os.name=='nt':
        ctypes.windll.shell32.SetCurrentProcessExplicitAppUserModelID('TongChat.Windows.Native')
    app=QApplication(sys.argv);app.setApplicationName('潼Chat');app.setWindowIcon(brand_icon())
    def show_main():
        win=App()
        app.styleHints().colorSchemeChanged.connect(lambda *_:win.apply_theme())
        win.show()
        return win
    from update_client import start_window
    start_window(app,APP_VERSION,show_main)
    sys.exit(app.exec())

if __name__=='__main__':run()
