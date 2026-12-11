import sys, time, json
from decimal import Decimal, InvalidOperation
from PySide6.QtCore import QSettings, QOperatingSystemVersion
from native_ui import *
from service import Service, DM, CLOUD, SOCIAL, MOMENTS
from theme import style

TOOLS=[
 ('朋友圈','动态、点赞、回复和互动消息','flower'),
 ('图片工具','压缩、裁剪、调整尺寸和转格式','image'),
 ('PDF 工具','合并、拆分、抽页和图片转 PDF','pdf'),
 ('证件扫描','裁剪、滤镜及扫描导出','scan'),
 ('视频字幕','识别、编辑和导出字幕','caption'),
 ('小游戏','本地游玩与排行榜','game'),
]
class App(QMainWindow):
    def __init__(self, api=None, autoplay=True):
        super().__init__()
        self.api=api or Service();self.setWindowTitle('潼Chat')
        self.setWindowFlags(Qt.WindowType.Window|Qt.WindowType.FramelessWindowHint)
        self.resize(1250,805);self.setMinimumSize(835,545)
        self.settings=QSettings('TongChat','TongChatNative');self.owner={};self.session=0;self.view_epoch=0
        self.tab='chat';self.active=None;self.friends=[];self.threads=[];self.badges={};self.avatar_cache={};self.avatar_wait={}
        self.messages=[];self.cards=[];self.sent_pending={};self.photos={};self.photo_pending=set();self.inbox_busy=False;self.chat_busy=False;self.login_open=False
        self.pool=QThreadPool(self);self.pool.setMaxThreadCount(4);self.jobs=set();self.audio=Audio()
        self.root,self.outer=panel('Root');self.outer.setContentsMargins(1,1,1,1);self.outer.setSpacing(0);self.setCentralWidget(self.root)
        drag=Drag(self);bar=QHBoxLayout(drag);bar.setContentsMargins(0,0,6,0);bar.setSpacing(2);bar.addStretch()
        for title,f in [('−',self.showMinimized),('□',self.maximize),('×',self.close)]:
            b=button(title,f,'ChromeButton');b.setFixedSize(42,30);bar.addWidget(b)
        self.outer.addWidget(drag)
        self.split=QSplitter(Qt.Orientation.Horizontal);self.split.setChildrenCollapsible(False);self.outer.addWidget(self.split,1)
        rail,rl=panel('Rail');rail.setFixedWidth(78);rl.setContentsMargins(11,8,11,10);rl.setSpacing(10);self.split.addWidget(rail)
        self.mine=button('✦',self.my_page,'Avatar');self.mine.setFixedSize(52,52);self.mine.setAccessibleName('我的主页');rl.addWidget(self.mine)
        self.nav={}
        for key,cn in [('chat','聊天'),('people','通讯录'),('discover','发现'),('gear','设置')]:
            if key=='gear':rl.addStretch()
            b=button('',lambda k=key:self.switch(k),'RailIcon',key);b.setFixedSize(54,56);b.setIconSize(QSize(32,32));b.setCheckable(True);b.setAccessibleName(cn);rl.addWidget(b);self.nav[key]=b
        self.chat_badge=QLabel('',self.nav['chat']); self.chat_badge.setObjectName('Badge'); self.chat_badge.hide()
        self.follow_badge=QLabel('',self.nav['people']); self.follow_badge.setObjectName('Badge'); self.follow_badge.hide()
        self.moment_badge=QLabel('',self.nav['discover']); self.moment_badge.setObjectName('Badge'); self.moment_badge.hide()
        left,ll=panel('Listing');left.setMinimumWidth(236);ll.setContentsMargins(14,6,14,10);self.split.addWidget(left)
        self.heading=wrap('聊天','Title');ll.addWidget(self.heading)
        find=QHBoxLayout();self.search=QLineEdit();self.search.setPlaceholderText('搜索聊天');self.search.textChanged.connect(self.refresh_rows);find.addWidget(self.search,1)
        self.add=button('＋',self.find_person);self.add.setFixedWidth(38);find.addWidget(self.add);ll.addLayout(find)
        self.list=QListWidget();self.list.setFrameShape(QFrame.Shape.NoFrame);self.list.setSpacing(3);self.list.setStyleSheet('QListWidget{background:transparent;outline:none;} QListWidget::item{padding:0;}');self.list.itemActivated.connect(self.activate);self.list.itemClicked.connect(self.activate);ll.addWidget(self.list,1)
        self.status=wrap('','Muted');ll.addWidget(self.status)
        self.right,self.right_stack=panel('RightSide');self.right_stack.setContentsMargins(0,0,0,0);self.right_stack.setSpacing(0);self.split.addWidget(self.right);self.split.setSizes([78,326,846]);self.split.setStretchFactor(2,1)
        self.apply_theme();self.switch('chat')
        self.timer=QTimer(self);self.timer.timeout.connect(self.tick);self.timer.start(6000)
        self.presence=0
        self.last_notified=None
        self.tray=None
        if QSystemTrayIcon.isSystemTrayAvailable():
            self.tray=QSystemTrayIcon(icon('chat'),self);self.tray.setToolTip('潼Chat')
            self.tray.activated.connect(lambda _: (self.showNormal(),self.activateWindow()))
            self.tray.show()
        self.grip=QSizeGrip(self.root);self.grip.setFixedSize(14,14)
        if autoplay:QTimer.singleShot(20,self.connect_session)

    def apply_theme(self):
        mode=self.settings.value('theme','system'); dark=mode=='dark' or mode=='system' and QApplication.styleHints().colorScheme()==Qt.ColorScheme.Dark
        self.setStyleSheet(style(dark))

    def resizeEvent(self,event):
        super().resizeEvent(event)
        if hasattr(self,'grip'):
            self.grip.move(self.root.width()-15,self.root.height()-15);self.grip.raise_()
            self.grip.setVisible(not self.isMaximized())

    def maximize(self): self.showNormal() if self.isMaximized() else self.showMaximized()
    def job(self, fn, cb, scope='session'):
        token=(self.session,self.view_epoch);job=None
        def checked():
            if scope!='global' and (token[0]!=self.session or scope=='view' and token[1]!=self.view_epoch):
                raise ServiceError('已离开该页面。')
            return fn()
        def done(data,error):
            self.jobs.discard(job)
            if scope!='global' and (token[0]!=self.session or scope=='view' and token[1]!=self.view_epoch):return
            cb(data,error)
        job=Job(checked,done);self.jobs.add(job);self.pool.start(job)

    def notice(self, data, error, cb=None):
        if error:
            self.status.setText(str(error))
            if error.status==401 and self.owner:self.reset()
        elif cb:cb(data)

    def reset(self):
        self.session+=1;self.owner={};self.friends=[];self.threads=[];self.badges={};self.inbox_busy=False
        self.last_notified=None;self.avatar_cache={};self.avatar_wait={};self.photos={};self.photo_pending=set();self.sent_pending={}
        self.mine.setIcon(QIcon());self.mine.setText('✦');self.close_pane();self.refresh_rows();self.set_badges()

    def connect_session(self):
        def done(data,error):
            if error:
                if error.status!=401:self.status.setText(str(error))
                return
            self.signed_in(data)
        self.job(self.api.account,done)

    def signed_in(self,data):
        if self.owner.get('username')!=data.get('username'):self.reset()
        self.owner=data;h=data['username'];self.mine.setText(name(data)[:1] or '✦');self.status.clear()
        self.avatar(h,lambda pix:self.face(self.mine,pix,52));self.tick()

    def sign_in_dialog(self, success=None):
        if self.login_open:return
        self.login_open=True
        d=QDialog(self);d.setWindowTitle('登录潼Chat');d.setMinimumWidth(365)
        f=QFormLayout(d);f.addRow(wrap('登录潼Chat','Title'))
        u=QLineEdit();u.setPlaceholderText('账号 ID');p=QLineEdit();p.setEchoMode(QLineEdit.EchoMode.Password)
        f.addRow('账号 ID',u);f.addRow('密码',p);message=wrap('使用与网页和安卓相同的账号。','Muted');f.addRow(message)
        sign=button('登录',lambda:attempt(),'Primary');f.addRow(sign)
        def attempt():
            h=u.text().strip().lstrip('@').lower()
            if not handle(h) or not p.text():message.setText('请输入账号 ID 和密码。');return
            pwd=p.text();p.clear();sign.setEnabled(False)
            self.job(lambda:self.api.login(h,pwd),finished,'global')
        def finished(data,err):
            if err:message.setText(str(err));sign.setEnabled(True);return
            self.signed_in(data);d.accept()
            if success:success()
        u.returnPressed.connect(p.setFocus);p.returnPressed.connect(attempt)
        d.finished.connect(lambda _:setattr(self,'login_open',False))
        d.open()

    def avatar(self,h,cb):
        if not handle(h) or not self.owner:return
        if h in self.avatar_cache:cb(self.avatar_cache[h]);return
        if h in self.avatar_wait:self.avatar_wait[h].append(cb);return
        self.avatar_wait[h]=[cb]
        def done(data,error):
            waiting=self.avatar_wait.pop(h,[])
            if error and error.status!=404:return
            pix=cropped(data) if data else QIcon();self.avatar_cache[h]=pix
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
        for b,k in [(self.chat_badge,'dm'),(self.follow_badge,'follow'),(self.moment_badge,'moments')]:
            count=self.badges.get(k,0) or 0;b.setText(str(min(count,99))+('+' if count>99 else ''));b.move(31,2);b.adjustSize();b.setVisible(bool(count));b.raise_()

    def tick(self):
        if not self.owner or self.inbox_busy:return
        self.inbox_busy=True
        def work():
            data=self.api.call(DM)
            try:friends=self.api.call(SOCIAL,{'network':1,'view':'friends'}).get('items',[])
            except ServiceError:friends=None
            try:badges=self.api.call(SOCIAL,{'network':1,'view':'inbox'}).get('counts',{})
            except ServiceError:badges={}
            return data,friends,badges
        def done(result,err):
            self.inbox_busy=False
            if err:self.notice(None,err);return
            data,fr,b=result;threads=data.get('items',[])
            changed=threads!=self.threads or fr is not None and fr!=self.friends
            self.threads=threads
            if fr is not None:self.friends=fr
            self.badges={**b,'dm':data.get('unread',0)};self.set_badges();self.notify_new()
            if changed and self.tab in ('chat','people'):self.refresh_rows()
        self.job(work,done)
        if self.active and self.active[0]=='thread':self.load_chat()
        if self.isActiveWindow() and time.monotonic()-self.presence>35:
            self.presence=time.monotonic();self.job(lambda:self.api.call(DM,body={'action':'presence'}),lambda *_:None)

    def notify_new(self):
        counts=self.badges.copy()
        prior=self.last_notified
        self.last_notified=counts
        if prior is None or not self.tray or self.isActiveWindow():return
        kinds=[label for key,label in [('dm','聊天消息'),('follow','新关注'),('moments','朋友圈互动')]
               if self.settings.value('notice/'+key,True,type=bool) and counts.get(key,0)>prior.get(key,0)]
        if kinds:self.tray.showMessage('潼Chat','你有新的'+'、'.join(kinds),QSystemTrayIcon.MessageIcon.Information,4500)

    def private_get(self,k):
        f=getattr(self.api,'get_private',None)
        return f(self.owner['username'],k) if f and self.owner else None

    def private_put(self,k,raw):
        f=getattr(self.api,'save_private',None)
        if f and self.owner:f(self.owner['username'],k,raw)

    def switch(self,k):
        if self.tab!=k:self.close_pane()
        self.tab=k;self.search.clear();self.heading.setText({'chat':'聊天','people':'通讯录','discover':'发现','gear':'设置'}[k])
        self.search.setVisible(k!='gear');self.add.setVisible(k in ('chat','people'))
        self.search.setPlaceholderText({'chat':'搜索聊天','people':'搜索好友','discover':'搜索功能','gear':''}[k])
        for key,b in self.nav.items():b.setChecked(key==k)
        self.refresh_rows()
        if k=='gear':self.settings_page()
        elif k in ('chat','people') and self.owner:self.tick()

    def add_row(self,title,subtitle,key,data=None,pict=None,count=0, avatar=None):
        q=self.search.text().strip().lower()
        if q and q not in (title+' '+subtitle).lower():return
        row,rb=panel('Canvas',QHBoxLayout);rb.setContentsMargins(10,7,8,7);rb.setSpacing(11)
        if pict:
            glyph=button('',lambda:self.choose(key,data),'Avatar',pict);glyph.setFixedSize(50,50);glyph.setIconSize(QSize(30,30))
        elif avatar:glyph=self.portrait(avatar,46)
        else:
            glyph=wrap('✦','PaneTitle');glyph.setFixedWidth(43);glyph.setAlignment(Qt.AlignmentFlag.AlignCenter)
        rb.addWidget(glyph)
        b=button('',lambda:self.choose(key,data),'Row');b.setFixedHeight(49)
        b.setAccessibleName(title)
        box=QVBoxLayout(b);box.setContentsMargins(5,3,5,3);box.setSpacing(1)
        a=wrap(title);a.setWordWrap(False);a.setFixedHeight(22)
        sub=wrap(subtitle,'Muted');sub.setWordWrap(False);sub.setFixedHeight(17)
        a.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents);sub.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        box.addWidget(a);box.addWidget(sub);rb.addWidget(b,1)
        if count:
            badge=wrap(str(min(count,99))+('+' if count>99 else ''),'Badge');badge.setFixedHeight(20);rb.addWidget(badge)
        it=QListWidgetItem();it.setData(Qt.ItemDataRole.UserRole,(key,data));it.setSizeHint(QSize(180,67));self.list.addItem(it);self.list.setItemWidget(it,row)

    def refresh_rows(self,*_):
        self.list.clear()
        if self.tab=='discover':
            for i,(title,sub,pict) in enumerate(TOOLS):self.add_row(title,sub,'tool',i,pict,count=self.badges.get('moments',0) if not i else 0)
        elif self.tab=='gear':
            self.add_row('通用','外观、账号与版本信息','settings',pict='gear')
        else:
            if not self.owner:self.add_row('登录潼Chat','登录后使用聊天和通讯录','login',pict='people')
            if self.tab=='people':
                if self.owner:self.add_row('新关注','看看谁关注了你','followers',pict='people',count=self.badges.get('follow',0))
            self.add_row('网站客服','AI 会话','ai','support',pict='chat')
            self.add_row('Bowen 分身','AI 会话','ai','avatar',pict='chat')
            for row in (self.threads if self.tab=='chat' else self.friends):
                self.add_row(name(row),'@'+row['username'],'thread' if self.tab=='chat' else 'profile',row['id'] if self.tab=='chat' else row['username'],count=row.get('unread',0),avatar=row)

    def activate(self,it):
        key,data=it.data(Qt.ItemDataRole.UserRole);self.choose(key,data)

    def choose(self,key,data):
        actions={'tool':lambda:self.open_tool(data),'settings':self.settings_page,'thread':lambda:self.open_thread(data),'profile':lambda:self.open_profile(data),
        'followers':self.followers,'ai':lambda:self.open_ai(data),'login':self.sign_in_dialog}
        actions[key]()

    def close_pane(self):
        self.view_epoch+=1;self.audio.close();self.active=None;self.chat_busy=False
        while self.right_stack.count():
            w=self.right_stack.takeAt(0).widget()
            if w:w.deleteLater()

    def page(self,title,active=None):
        self.close_pane();self.active=active
        h,hl=panel('PageHeader',QHBoxLayout);hl.setContentsMargins(19,9,13,9)
        label=wrap(title,'PaneTitle');hl.addWidget(label,1);hl.addWidget(button('×',self.close_pane,'ChromeButton'));self.right_stack.addWidget(h)
        body,layout=panel('Canvas');layout.setContentsMargins(19,14,19,14);self.right_stack.addWidget(body,1)
        return hl,label,layout

    def find_person(self):
        if not self.owner:self.sign_in_dialog(self.find_person);return
        h=input_text(self,'查找账号','请输入对方账号 ID').lstrip('@').lower()
        if handle(h):self.open_profile(h)
        elif h:self.status.setText('请输入正确的账号 ID。')

    def open_thread(self,tid):
        hl,self.thread_label,l=self.page('聊天',('thread',tid));self.thread_meta=None;self.last_render=None;self.messages=[];self.cards=[];self.before_more=False
        self.peer=button('✦',lambda:self.open_profile(self.thread_meta['username']) if self.thread_meta else None,'Avatar');self.peer.setFixedSize(38,38);hl.insertWidget(0,self.peer)
        self.flag=wrap('','Muted');hl.insertWidget(2,self.flag)
        self.options=button('⋯',self.chat_options);hl.insertWidget(3,self.options)
        self.older=button('加载更早消息',lambda:self.load_chat(True));self.older.hide();l.addWidget(self.older)
        self.scroll=QScrollArea();self.scroll.setWidgetResizable(True);self.timeline,self.lines=panel('Canvas');self.scroll.setWidget(self.timeline);l.addWidget(self.scroll,1)
        self.hint=wrap('','Muted');l.addWidget(self.hint)
        row=QHBoxLayout();self.mic=button('',self.voice,'Action','mic');self.mic.setAccessibleName('语音输入');self.mic.setFixedSize(46,44);row.addWidget(self.mic)
        self.editor=Composer();self.editor.setPlaceholderText('输入消息…');self.editor.setFixedHeight(44);self.editor.setVerticalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff);self.editor.send.connect(self.send_text);row.addWidget(self.editor,1)
        self.plus=button('＋',self.chat_plus);self.plus.setFixedSize(44,44);row.addWidget(self.plus)
        self.send=button('',self.send_text,'Primary','send');self.send.setAccessibleName('发送');self.send.setFixedSize(47,44);row.addWidget(self.send);l.addLayout(row)
        for b in [self.editor,self.mic,self.plus,self.send]:b.setEnabled(False)
        try:
            raw=self.private_get('thread:'+tid)
            if raw:
                d=json.loads(raw);self.thread_meta=d['thread'];self.messages=d['messages'];self.cards=d['cards']
                self.thread_label.setText(name(self.thread_meta));self.flag.setText('本机记录');self.render_chat()
        except (ValueError,KeyError,TypeError):pass
        self.load_chat()

    def load_chat(self,older=False):
        if self.chat_busy or not self.active or self.active[0]!='thread':return
        tid=self.active[1];self.chat_busy=True
        if older and not self.messages:self.chat_busy=False;return
        cursor=self.messages[-1] if older else None
        def work():
            q={'thread':tid}
            if cursor:q.update(before=cursor['created_at'],prior=cursor['id'])
            x=self.api.call(DM,q)
            try:y=self.api.rpc('credit_transfer_cards',thread=tid).get('items',[])
            except ServiceError:y=None
            return x,y
        def done(result,error):
            self.chat_busy=False
            if error:self.notice(None,error);return
            d,c=result;t=d['thread'];self.thread_meta=t;self.thread_label.setText(name(t))
            self.flag.setText('在线' if t.get('online') else '可以聊天' if t.get('can_send') else '聊天请求')
            self.peer.setText(name(t)[:1]);self.avatar(t['username'],lambda pix:self.face(self.peer,pix,38))
            for b in [self.editor,self.mic,self.plus,self.send]:b.setEnabled(bool(t.get('can_send')))
            incoming=d['messages'];lookup={m['id']:m for m in self.messages}
            lookup.update({m['id']:m for m in incoming});self.messages=sorted(lookup.values(),key=lambda m:(m['created_at'],m['id']),reverse=True)
            if older or len(self.messages)<=30:self.older.setVisible(d.get('has_more',False))
            if c is not None:self.cards=c
            self.private_put('thread:'+tid,json.dumps({'thread':t,'messages':self.messages[:3000],'cards':self.cards},ensure_ascii=False).encode())
            self.render_chat(not older)
            if self.isActiveWindow() and incoming and t.get('unread'):
                self.job(lambda:self.api.call(DM,body={'action':'read','id':tid,'message':incoming[0]['id']}),lambda *_:None,'view')
        self.job(work,done,'view')

    def render_chat(self,follow=True):
        data=self.messages+[dict(c, transfer=True) for c in self.cards]
        identity=repr(data)
        if self.last_render==identity:return
        old=self.scroll.verticalScrollBar();tail=(old.maximum()-old.value()<75 or self.last_render is None)
        self.last_render=identity
        while self.lines.count():
            w=self.lines.takeAt(0).widget()
            if w:w.deleteLater()
        self.lines.addStretch()
        for m in sorted(data,key=lambda x:(x.get('created_at',''),x.get('id',''))):
            outgoing=m.get('mine') or m.get('direction') in ('outgoing','out','sent')
            row,r=panel('Canvas',QHBoxLayout);r.setContentsMargins(1,3,1,3);r.setSpacing(8)
            card,c=panel('Coin' if m.get('transfer') else 'BubbleOut' if outgoing else 'BubbleIn')
            card.setMaximumWidth(505);c.setContentsMargins(12,8,12,8);c.setSpacing(4)
            if m.get('transfer'):
                c.addWidget(wrap('✦  潼币转账'))
                amount=m.get('amount_cents',0);c.addWidget(wrap(f'{Decimal(str(amount))/100:.2f} 潼币','PaneTitle'))
                c.addWidget(wrap('已转出' if outgoing else '已收到','Muted'))
            elif m.get('body')=='[照片]' and self.active[0]=='thread':
                image=button('查看照片',lambda mid=m['id']:self.receive_photo(mid,True));c.addWidget(image);self.load_photo_thumb(m['id'],image)
            else:c.addWidget(wrap(m.get('body','')))
            c.addWidget(wrap(stamp(m.get('created_at')),'Muted'))
            if outgoing:r.addStretch()
            if not outgoing and self.thread_meta:r.addWidget(self.portrait(self.thread_meta,33),0,Qt.AlignmentFlag.AlignTop)
            r.addWidget(card)
            if outgoing and self.owner:r.addWidget(self.portrait(self.owner,33),0,Qt.AlignmentFlag.AlignTop)
            if not outgoing:r.addStretch()
            self.lines.addWidget(row)
        if follow and tail:QTimer.singleShot(30,lambda s=old:self.scroll_bottom(s))

    def scroll_bottom(self,s):
        try:s.setValue(s.maximum())
        except RuntimeError:pass

    def chat_options(self):
        t=self.thread_meta
        if not t:return
        menu=QMenu(self)
        actions=[('取消屏蔽','unblock')] if t.get('blocked_by_me') else [('屏蔽','block')]
        if t.get('status')=='pending' and t.get('direction')=='incoming':actions=[('同意聊天','accept'),('拒绝聊天','decline')]+actions
        for title,kind in actions:
            menu.addAction(title,lambda _checked=False,k=kind:self.job(lambda:self.api.call(DM,body={'action':k,'id':t['id']}),lambda d,e:self.notice(d,e,lambda _:self.load_chat()),'view'))
        menu.exec(self.options.mapToGlobal(self.options.rect().bottomLeft()))

    def chat_plus(self):
        m=QMenu(self);m.addAction('相册 · 发送照片',self.send_photo);m.addAction('转潼币',self.transfer)
        m.exec(self.plus.mapToGlobal(self.plus.rect().topLeft()))

    def send_text(self):
        if not self.active or not self.send.isEnabled():return
        text=self.editor.toPlainText().strip()
        if not text:return
        if len(text)>1000:self.hint.setText('最多发送 1000 字。');return
        if self.active[0]=='ai':self.send_ai(text);return
        tid=self.active[1];key=(tid,text)
        ident=self.sent_pending.setdefault(key,uid())
        self.send.setEnabled(False)
        def done(data,error):
            self.send.setEnabled(bool(self.thread_meta and self.thread_meta['can_send']))
            if error:self.hint.setText(str(error));return
            self.sent_pending.pop(key,None)
            if self.editor.toPlainText().strip()==text:self.editor.clear()
            self.hint.clear();self.load_chat();self.tick()
        self.job(lambda:self.api.call(DM,body={'action':'send','id':tid,'message':ident,'body':text}),done,'view')

    def voice(self):
        if self.audio.opened:self.stop_voice();return
        try:self.audio.start()
        except OSError:self.hint.setText('无法开启麦克风。请检查 Windows 麦克风设置。');return
        self.hint.setText('录音中，再点一次停止。录音将发给百度转写，不会自动发送。')
        v=self.view_epoch;QTimer.singleShot(18000,lambda:self.stop_voice() if self.view_epoch==v and self.audio.opened else None)

    def stop_voice(self):
        if not self.audio.opened:return
        try:data=self.audio.stop()
        except OSError:self.hint.setText('录音失败。');return
        if len(data)<3200:self.hint.setText('录音太短。');return
        self.hint.setText('正在转写…')
        def done(d,e):
            self.hint.setText(str(e) if e else '')
            if not e and d.get('text'):self.editor.insertPlainText(d['text']);self.editor.setFocus()
        self.job(lambda:self.api.call('/api/deepseek-avatar-voice',body=data),done,'view')

    def send_photo(self):
        if not self.active or self.active[0]!='thread':return
        f,_=QFileDialog.getOpenFileName(self,'选择照片','','照片 (*.png *.jpg *.jpeg *.webp)')
        if not f:return
        try:data=jpg(f)
        except (ValueError,OSError) as e:self.hint.setText(str(e));return
        if not preview(self,data,'确认发送照片（服务器最多保存 24 小时）'):return
        tid=self.active[1];k=(tid,'photo:'+__import__('hashlib').sha256(data).hexdigest())
        mid=self.sent_pending.setdefault(k,uid());self.plus.setEnabled(False)
        def done(d,e):
            self.plus.setEnabled(True);self.hint.setText(str(e) if e else '')
            if not e:self.sent_pending.pop(k,None);self.photos[(tid,mid)]=data;self.private_put('photo:'+tid+':'+mid,data);self.load_chat()
        self.job(lambda:self.api.photo('send',thread=tid,attachment=mid,data=fmt64(data)),done,'view')

    def load_photo_thumb(self,mid,b):
        def draw(raw):
            pix=QPixmap()
            if raw and pix.loadFromData(raw):
                pix=pix.scaled(210,158,Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
                try:b.setIcon(QIcon(pix));b.setIconSize(pix.size());b.setText('')
                except RuntimeError:pass
        self.receive_photo(mid,False,draw)

    def receive_photo(self,mid,opened,cb=None):
        tid=self.active[1];key=(tid,mid)
        def use(raw):
            if opened:
                if raw:preview(self,raw)
                else:self.hint.setText('照片已过期，或不支持此旧版照片。')
            if cb:cb(raw)
        if key in self.photos:use(self.photos[key]);return
        cached=self.private_get('photo:'+tid+':'+mid)
        if cached:self.photos[key]=cached;use(cached);return
        if key in self.photo_pending:return
        self.photo_pending.add(key)
        def done(d,e):
            self.photo_pending.discard(key)
            result=None if e else un64(d['data'])
            if not e or e.status==404:self.photos[key]=result
            if result:self.private_put('photo:'+tid+':'+mid,result)
            if e and opened:self.hint.setText(str(e))
            else:use(result)
        self.job(lambda:self.api.photo('get',thread=tid,attachment=mid),done)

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
            self.hint.setText('转账完成' if d.get('status')=='sent' else d.get('error','转账未完成。'));self.load_chat()
        self.job(work,done,'view')

    def my_page(self):
        if not self.owner:self.sign_in_dialog(self.my_page);return
        self.open_profile(self.owner['username'])

    def open_profile(self,h):
        if not handle(h):return
        if not self.owner:self.sign_in_dialog(lambda:self.open_profile(h));return
        _,_,l=self.page('个人主页',('profile',h))
        l.addWidget(wrap('正在读取主页…','Muted'))
        def work():
            n=self.api.call(SOCIAL,{'network':1,'user':h});s=self.api.call(SOCIAL,{'user':h})
            try:posts=self.api.call('/api/friend-media',{'mode':'person','user':h,'limit':1}).get('items',[])
            except ServiceError:posts=[]
            return n,s,posts
        def done(d,e):
            if e:self.notice(d,e);return
            first=l.takeAt(0).widget();first.deleteLater();n,s,posts=d
            bio,b=panel('Card',QHBoxLayout);b.setSpacing(14);b.addWidget(self.portrait(n,62,False))
            names=QVBoxLayout();names.addWidget(wrap(name(n),'Title'));names.addWidget(wrap('@'+h,'Muted'));b.addLayout(names,1)
            if n.get('self'):
                b.addWidget(button('钱包',self.wallet));b.addWidget(button('修改信息',self.edit_profile,'Primary'))
            else:
                b.addWidget(button('已关注' if n.get('following') else '回关' if n.get('follows_you') else '关注',lambda:self.follow(h,not n.get('following'))))
                b.addWidget(button('发消息',lambda:self.open_dm_from_profile(h,n),'Primary'))
            l.addWidget(bio)
            stat,x=panel('Card',QHBoxLayout)
            for title,count in [('关注',n.get('following_count',0)),('粉丝',n.get('follower_count',0)),('动态',s.get('posts',0)),('获赞',s.get('likes',0))]:
                cell,c=panel();c.addWidget(wrap(str(count),'PaneTitle'));c.addWidget(wrap(title,'Muted'));x.addWidget(cell,1)
            l.addWidget(stat)
            if not n.get('self'):
                l.addWidget(button('取消主页点赞' if s.get('liked') else '给主页点赞',lambda:self.job(lambda:self.api.call(SOCIAL,body={'user':h,'like':not s.get('liked')}),lambda d,e:self.notice(d,e,lambda _:self.open_profile(h)),'view')))
            if posts or n.get('self'):
                label='我的朋友圈' if n.get('self') else 'TA 的朋友圈'
                l.addWidget(button(label+'    ›',lambda:self.moments(person=h)))
                if posts:l.addWidget(wrap(posts[0]['body']+'  ·  '+stamp(posts[0]['created_at']),'Muted'))
            l.addStretch()
        self.job(work,done,'view')

    def edit_profile(self):
        d=QDialog(self);d.setWindowTitle('修改信息');l=QVBoxLayout(d)
        nickname=QLineEdit(name(self.owner));nickname.setMaxLength(40);l.addWidget(wrap('昵称'));l.addWidget(nickname);status=wrap('','Muted');l.addWidget(status)
        def saved(_,e):
            if e:status.setText(str(e));return
            d.accept();self.connect_session();self.my_page()
        def new_picture():
            f,_=QFileDialog.getOpenFileName(d,'选择头像','','照片 (*.jpg *.jpeg *.png *.webp)')
            if not f:return
            try:raw=jpg(f,True)
            except (ValueError,OSError) as e:status.setText(str(e));return
            if preview(d,raw,'确认更换头像'):
                def done(x,e):
                    if not e:self.avatar_cache.pop(self.owner['username'],None)
                    saved(x,e)
                self.job(lambda:self.api.call('/api/user-avatar',body={'image':base64.b64encode(raw).decode()}),done)
        l.addWidget(button('选择头像',new_picture))
        l.addWidget(button('保存昵称',lambda:self.job(lambda:self.api.rpc('nickname_save',nickname=nickname.text().strip()),saved) if nickname.text().strip() else None,'Primary'))
        d.exec()

    def wallet(self):
        _,_,l=self.page('钱包',('wallet',None))
        w=wrap('正在读取余额…','Title');l.addWidget(w)
        l.addWidget(wrap('潼币仅在站内使用。转账请从好友聊天的「＋」进入。','Muted'));l.addStretch()
        def done(d,e):
            w.setText(str(e) if e else f"{Decimal(d.get('balance_cents',0))/100:.2f} 潼币")
        self.job(self.api.account,done,'view')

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

    def followers(self):
        if not self.owner:self.sign_in_dialog(self.followers);return
        _,_,l=self.page('新关注我的',('followers',None));l.addWidget(wrap('正在读取新关注…','Muted'))
        def done(d,e):
            if e:self.notice(d,e);return
            l.takeAt(0).widget().deleteLater()
            unread=[]
            if not d['items']:l.addWidget(wrap('暂无新关注。','Muted'))
            for n in d['items']:
                row,r=panel('Card',QHBoxLayout);r.addWidget(self.portrait(n));r.addWidget(button(name(n),lambda h=n['username']:self.open_profile(h),'Row'),1)
                r.addWidget(wrap(stamp(n.get('followed_at')),'Muted'))
                if not n.get('following'):r.addWidget(button('回关',lambda h=n['username']:self.follow(h,True,self.followers),'Primary'))
                if n.get('unread') and n.get('event_id'):unread.append(n['event_id'])
                l.addWidget(row)
            l.addStretch()
            if unread:self.ack('followers',unread)
        self.job(lambda:self.api.call(SOCIAL,{'network':1,'view':'followers'}),done,'view')

    def ack(self,view,ids):
        self.job(lambda:self.api.call(SOCIAL,{'network':1},{'action':'ack','view':view,'ids':ids}),lambda *_:self.tick(),'view')

    def settings_page(self):
        _,_,l=self.page('设置',('settings',None))
        l.addWidget(wrap('外观','PaneTitle'))
        c=QComboBox();c.addItems(['跟随系统','浅色','深色']);modes=['system','light','dark']
        c.setCurrentIndex(modes.index(self.settings.value('theme','system')) if self.settings.value('theme','system') in modes else 0)
        def change(i):
            self.settings.setValue('theme',modes[i]);self.apply_theme()
        c.currentIndexChanged.connect(change);l.addWidget(c)
        l.addWidget(wrap('新消息提醒（程序运行期间）','PaneTitle'))
        for key,label in [('dm','聊天消息'),('follow','新关注'),('moments','朋友圈互动')]:
            check=QCheckBox(label);check.setChecked(self.settings.value('notice/'+key,True,type=bool))
            check.toggled.connect(lambda on,k=key:self.settings.setValue('notice/'+k,on));l.addWidget(check)
        l.addWidget(wrap('版本 0.2.0 · 全原生预览','Muted'))
        l.addWidget(button('投诉与反馈',self.feedback))
        if self.owner:
            l.addWidget(button('退出登录',self.logout))
        else:l.addWidget(button('登录',self.sign_in_dialog))
        l.addStretch()

    def logout(self):
        if QMessageBox.question(self,'退出登录','确定退出当前账号？')!=QMessageBox.StandardButton.Yes:return
        self.reset();self.job(self.api.logout,lambda *_:self.settings_page(),'global')

    def feedback(self):
        if not self.owner:self.sign_in_dialog(self.feedback);return
        _,_,l=self.page('投诉与反馈',('feedback',None))
        category=QComboBox();category.addItems(['bug','suggestion','complaint','other']);l.addWidget(category)
        title=QLineEdit();title.setPlaceholderText('标题');body=QTextEdit();body.setPlaceholderText('请描述问题，不要填写密码或验证码。')
        l.addWidget(title);l.addWidget(body,1);status=wrap('','Muted');l.addWidget(status)
        def send():
            t,b=title.text().strip(),body.toPlainText().strip()
            if not t or not b:return
            def done(d,e):
                status.setText(str(e) if e else '反馈已提交。')
                if not e:title.clear();body.clear()
            self.job(lambda:self.api.rpc('feedback_create',category=category.currentText(),subject=t,body=b),done,'view')
        l.addWidget(button('提交',send,'Primary'))

    def moments(self,person=None,post=None):
        title=('朋友圈回复' if post else '个人朋友圈' if person else '朋友圈')
        _,_,l=self.page(title,('moments',person));rows=[];more=False
        tools=QHBoxLayout()
        if post:
            tools.addWidget(button('返回朋友圈',lambda:self.moments(person)))
        tools.addWidget(button('刷新',lambda:load(False)))
        if self.owner and not person and not post:tools.addWidget(button('互动消息',self.moment_notices))
        if self.owner and not person:tools.addWidget(button('发表回复' if post else '发表动态',lambda:self.compose_moment(post,lambda:load(False)),'Primary'))
        tools.addStretch();l.addLayout(tools)
        scroll=QScrollArea();scroll.setWidgetResizable(True);view,v=panel('Canvas');scroll.setWidget(view);l.addWidget(scroll,1);hint=wrap('','Muted');l.addWidget(hint)
        previous=False
        def load(append):
            nonlocal previous
            if previous:return
            previous=True
            cursor=rows[-1] if append and rows else None
            q={'parent':post} if post else {'mode':'person','user':person,'limit':12} if person else {}
            if cursor:q.update(before=cursor['created_at'],prior=cursor['id'])
            def done(d,e):
                nonlocal previous,more
                previous=False
                if e:hint.setText(str(e));return
                if not append:rows.clear()
                known={r['id'] for r in rows};rows.extend(r for r in d['items'] if r['id'] not in known);more=d.get('has_more',False);render()
            self.job(lambda:self.api.call('/api/friend-media' if person and not post else MOMENTS,q),done,'view')
        def render():
            while v.count():
                w=v.takeAt(0).widget()
                if w:w.deleteLater()
            if not rows:v.addWidget(wrap('暂无动态。' if not post else '还没有回复。','Muted'))
            for r in rows:
                card,cl=panel('Card');head=QHBoxLayout();head.addWidget(self.portrait(r,36));head.addWidget(button(name(r),lambda h=r['username']:self.open_profile(h),'Row'));head.addWidget(wrap(stamp(r['created_at']),'Muted'));head.addStretch();cl.addLayout(head)
                cl.addWidget(wrap(r['body']))
                for photo in r.get('photos',[]):
                    g=button('查看照片',lambda photo_id=photo['id']:self.job(lambda:self.api.call('/api/friend-media',{'photo':photo_id},raw=True),lambda d,e:self.notice(d,e,lambda raw:preview(self,raw)),'view'))
                    cl.addWidget(g)
                    def thumb(raw,e,widget=g):
                        if e:return
                        pix=QPixmap()
                        if pix.loadFromData(raw):
                            pix=pix.scaled(360,180,Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
                            try:widget.setIcon(QIcon(pix));widget.setIconSize(pix.size());widget.setText('')
                            except RuntimeError:pass
                    self.job(lambda p=photo['id']:self.api.call('/api/friend-media',{'photo':p,'thumb':1},raw=True),thumb,'view')
                controls=QHBoxLayout()
                def liked(r=r):
                    if not self.owner:self.sign_in_dialog();return
                    def done(d,e):
                        if e:hint.setText(str(e));return
                        r.update(d);render()
                    self.job(lambda:self.api.call(MOMENTS,body={'action':'like','id':r['id'],'on':not r.get('liked')}),done,'view')
                controls.addWidget(button(('♥ ' if r.get('liked') else '♡ ')+str(r.get('likes',0)),liked))
                controls.addWidget(button('回复 '+str(r.get('replies',0)),lambda id=r['id']:self.moments(person,post=id)))
                controls.addStretch();cl.addLayout(controls);v.addWidget(card)
            if more:v.addWidget(button('加载更多',lambda:load(True)))
            v.addStretch()
        load(False)

    def compose_moment(self,post,refresh):
        d=QDialog(self);d.setWindowTitle('发表回复' if post else '发表动态');d.setMinimumWidth(450)
        l=QVBoxLayout(d);t=QTextEdit();l.addWidget(t);pic=[]
        if not post:
            def choose():
                files,_=QFileDialog.getOpenFileNames(d,'选择照片','','照片 (*.jpg *.jpeg *.png *.webp)')
                try:pic[:]=[jpg(f) for f in files[:2]];sel.setText(f'已选择 {len(pic)} 张照片')
                except (ValueError,OSError) as e:hint.setText(str(e))
            sel=button('选择照片（最多两张）',choose);l.addWidget(sel)
        hint=wrap('','Muted');l.addWidget(hint)
        def submit():
            msg=t.toPlainText().strip()
            if not 1<=len(msg)<=1000:hint.setText('请填写 1–1000 字。');return
            p={'action':'post','id':uid(),'body':msg}
            if pic:p['photos']=[base64.b64encode(x).decode() for x in pic]
            else:p['parent']=post
            publish.setEnabled(False)
            def done(data,e):
                if e:hint.setText(str(e));publish.setEnabled(True);return
                d.accept();refresh()
                if data.get('status')=='pending':self.status.setText('照片已提交审核。')
            self.job(lambda:self.api.call('/api/friend-media' if pic else MOMENTS,body=p),done,'view')
        publish=button('发表',submit,'Primary');l.addWidget(publish);d.exec()

    def moment_notices(self):
        _,_,l=self.page('互动消息',('notices',None));l.addWidget(button('返回朋友圈',self.moments))
        def done(d,e):
            if e:self.notice(d,e);return
            ids=[]
            for r in d['items']:
                desc='赞了你的动态' if r['type']=='moment_like' else '提到了你'
                l.addWidget(button(name(r)+' '+desc,lambda p=r.get('root_id') or r.get('post_id'):self.moments(post=p)))
                if r.get('unread'):ids.append(r['id'])
            if not d['items']:l.addWidget(wrap('暂无互动消息。','Muted'))
            l.addStretch()
            if ids:self.ack('moment_notices',ids)
        self.job(lambda:self.api.call(SOCIAL,{'network':1,'view':'moment_notices'}),done,'view')

    def open_ai(self,peer):
        self.page('网站客服' if peer=='support' else 'Bowen 分身',('ai',peer))
        l=self.right_stack.itemAt(1).widget().layout()
        self.thread_meta=None;self.last_render=None;self.messages=[];self.cards=[]
        self.scroll=QScrollArea();self.scroll.setWidgetResizable(True);self.timeline,self.lines=panel('Canvas');self.scroll.setWidget(self.timeline);l.addWidget(self.scroll,1)
        self.hint=wrap('AI · 回答仅供参考','Muted');l.addWidget(self.hint)
        row=QHBoxLayout();self.mic=button('',self.voice,pict='mic');self.mic.setAccessibleName('语音输入');row.addWidget(self.mic)
        self.editor=Composer();self.editor.setPlaceholderText('输入消息…');self.editor.setFixedHeight(46);self.editor.send.connect(self.send_text);row.addWidget(self.editor,1)
        self.send=button('',self.send_text,'Primary','send');self.send.setAccessibleName('发送');row.addWidget(self.send);l.addLayout(row)
        self.render_chat()
        if self.owner:
            self.send.setEnabled(False)
            def done(d,e):
                self.send.setEnabled(True)
                if not e:self.messages=d['messages'];self.render_chat()
            self.job(lambda:self.api.call(DM,{'ai_sessions':1,'peer':'help' if peer=='support' else 'avatar'}),done,'view')

    def send_ai(self,question):
        peer=self.active[1];signed=bool(self.owner);self.send.setEnabled(False)
        history=[{'role':'user' if x['mine'] else 'assistant','content':x['body']} for x in sorted(self.messages,key=lambda x:x['created_at'])[-6:]]
        def row(msg,mine):
            return {'id':uid(),'body':msg,'mine':mine,'created_at':datetime.now().astimezone().isoformat(timespec='milliseconds')}
        q=row(question,True)
        def work():
            if peer=='support':
                answer=self.api.call('/api/site-help',body={'question':question,'history':history,'page':'潼Chat Windows'}).get('answer')
            else:
                response=self.api.call('/api/deepseek-avatar',body={'messages':history+[{'role':'user','content':question}]})
                answer=response.get('reply') or response.get('answer') or response.get('text')
                if not answer and response.get('choices'):answer=response['choices'][0]['message']['content']
            if not answer:raise ServiceError('AI 暂时没有回复。')
            reply=row(answer,False);ok=True
            if signed:
                try:
                    for msg in (q,reply):self.api.call(DM,{'ai_sessions':1},{'peer':'help' if peer=='support' else 'avatar',**{k:msg[k] for k in ('id','body','mine')}})
                except ServiceError:ok=False
            return reply,ok
        def done(d,e):
            self.send.setEnabled(True)
            if e:self.hint.setText(str(e));return
            reply,ok=d;self.editor.clear();self.messages.extend([q,reply]);self.render_chat()
            self.hint.setText('AI · 回答仅供参考' if ok else 'AI 历史暂未同步。')
        self.job(work,done,'view')

    def open_tool(self,num):
        if num==0:self.moments();return
        _,_,layout=self.page(TOOLS[num][0],('tool',num))
        from tools_ui import install
        install(self,num,layout)

    def closeEvent(self,event):
        self.audio.close()
        super().closeEvent(event)

def run():
    app=QApplication(sys.argv);app.setApplicationName('潼Chat')
    win=App();app.styleHints().colorSchemeChanged.connect(lambda *_:win.apply_theme());win.show()
    sys.exit(app.exec())

if __name__=='__main__':run()
