"""Native Windows itinerary preview, embedded in Discover."""
from datetime import date, timedelta
from time import time
import sqlite3
from PySide6.QtCore import QUrl
from PySide6.QtGui import QDesktopServices,QIntValidator
from native_ui import *
from trip_store import IDENTITIES, Store, map_url, TripError
from travel_date_picker import date_field, time_field
from assets import brand_icon
from travel_trip_menu import install_trip_context, show_trip_context

class Travel(QWidget):
    def __init__(self, path, parent=None, app=None):
        super().__init__(parent)
        self.app=app
        self.store=Store(path) if app is None else None
        self.who=next(iter(IDENTITIES)) if app is None else app.owner.get('username')
        self.ident=None;self.day=None
        self.cache=getattr(app,'travel_cache',None)
        self.preview=None;self.preview_expires=0;self.verified=False
        self.preview_error=None;self.fetching=False;self.serial=0;self.list_share=None
        self.expiry=QTimer(self);self.expiry.setSingleShot(True)
        self.expiry.timeout.connect(self.expire_preview)
        self.box=QVBoxLayout(self);self.box.setContentsMargins(0,0,0,0);self.box.setSpacing(10)
        self.banner,self.bannerrow=panel('DiscoverHero',QHBoxLayout)
        self.banner.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        self.bannerrow.setContentsMargins(12,8,12,8)
        badge=wrap('旅行行程 · 本机预览' if app is None else '与你的好友一起出发','ToolEyebrow');self.bannerrow.addWidget(badge,1)
        self.identity=QComboBox()
        for key,person in IDENTITIES.items():self.identity.addItem(person,key)
        self.identity.setAccessibleName('切换演示身份');self.identity.currentIndexChanged.connect(self.switch_identity);self.bannerrow.addWidget(self.identity)
        if app is not None:self.identity.hide()
        self.box.addWidget(self.banner)
        self.scroll=QScrollArea();self.scroll.setWidgetResizable(True)
        self.scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.box.addWidget(self.scroll,1)
        if self.store is not None:self.draw()

    def switch_identity(self):
        self.who=self.identity.currentData();self.ident=self.day=None
        self.draw()

    def open(self,ident):
        self.go(ident)

    def home(self):
        self.go(None)

    def go(self,ident):
        self.ident=ident;self.day=None;self.list_share=None
        self.preview=None;self.preview_expires=0;self.preview_error=None;self.verified=False
        self.expiry.stop()
        self.scroll.verticalScrollBar().setValue(0)
        self.draw()

    def expire_preview(self):
        if self.verified or self.preview is None:return
        if self.preview_expires>time():
            self.expiry.start(max(1,int((self.preview_expires-time())*1000)))
            return
        if self.cache:self.cache.purge()
        self.preview=None;self.preview_expires=0
        self.render_preview()

    def draw(self):
        if self.app is not None:
            self.refresh_preview()
            return
        canvas,body=self.clear_body()
        if self.ident:
            try:trip=self.store.get(self.who,self.ident)
            except (ValueError,sqlite3.Error) as e:
                self.ident=self.day=None;body.addWidget(wrap(str(e),'Muted'));self.draw_home(body)
            else:self.draw_trip(body,trip)
        else:self.draw_home(body)
        body.addStretch()

    def clear_body(self):
        canvas,body=panel('Canvas');body.setContentsMargins(1,1,8,10);body.setSpacing(10)
        self.scroll.setWidget(canvas)
        return canvas,body

    def refresh_preview(self):
        if not self.store:return
        self.serial+=1
        ident, ticket = self.ident,self.serial
        if self.preview is None and self.cache:
            saved=self.cache.get(self.who,ident)
            if saved is not None:
                self.preview,self.preview_expires=saved
                self.expiry.start(max(1,int((self.preview_expires-time())*1000)))
        self.fetching=True;self.preview_error=None
        self.render_preview()
        def received(payload,error):
            if ticket!=self.serial:return
            self.fetching=False
            if error:
                code=getattr(error,'code','unavailable')
                self.verified=False
                self.preview_error=str(error)
                if code in ('missing','denied','login'):
                    if self.cache:self.cache.forget(self.who,None if code=='login' else ident)
                    self.preview=None;self.preview_expires=0;self.expiry.stop()
                elif self.preview is not None:
                    if self.preview_expires>time():
                        self.expiry.start(max(1,int((self.preview_expires-time())*1000)))
                    else:self.preview=None
            else:
                self.verified=True
                self.preview=payload;self.expiry.stop()
                from travel_cache import TTL
                self.preview_expires=time()+TTL
                if self.cache:self.cache.put(self.who,ident,payload)
            self.render_preview()
        self.store.preview(ident,received)

    def render_preview(self):
        bar=self.scroll.verticalScrollBar();position=bar.value();ticket=self.serial
        _,body=self.clear_body()
        if not self.verified:
            if self.preview is not None:
                message='正在刷新 · 当前显示本机缓存' if self.fetching else '暂未同步 · 当前显示本机缓存，仅供查看'
            else:
                message='正在同步行程…' if self.fetching else self.preview_error
            if message:body.addWidget(wrap(message,'Muted'))
        if self.ident:
            if self.preview is not None:self.draw_trip(body,self.preview)
            else:
                row=QHBoxLayout();row.addWidget(button('‹  全部行程',self.home,'DiscoverOpen'))
                if not self.fetching:row.addWidget(button('重新加载',self.draw))
                row.addStretch();body.addLayout(row)
        else:
            self.draw_home(body, self.preview)
            if self.preview_error:body.addWidget(button('重新加载',self.draw),0,Qt.AlignmentFlag.AlignLeft)
        body.addStretch()
        def restore():
            if self.serial==ticket:self.scroll.verticalScrollBar().setValue(position)
        QTimer.singleShot(0,self,restore)

    def can_edit_rows(self,trip):
        return trip['role']!='viewer' and (self.app is None or self.verified)

    def draw_home(self,body,trips=None):
        row=QHBoxLayout()
        row.addWidget(wrap('我的旅行','DiscoverTitle'),1)
        if self.app is None:row.addWidget(button('演示聊天',self.chat,'DiscoverOpen'))
        row.addWidget(button('输入邀请码',self.join))
        row.addWidget(button('＋ 新建行程',self.create,'Primary'))
        body.addLayout(row)
        if self.app is None:
            body.addWidget(wrap('切换上方演示身份，体验分享、加入和协作。这里不会向真实好友发送任何内容。','Muted'))
        if self.app is None:
            try:trips=self.store.list(self.who)
            except (ValueError,sqlite3.Error) as e:
                body.addWidget(wrap(str(e),'Muted'));body.addWidget(button('重试',self.draw));return
        elif trips is None:return
        if self.app is not None and any(t['role']=='owner' for t in trips):
            body.addWidget(wrap('右键自己创建的行程，可管理或删除。','Muted'))
        for trip in trips:
            ident=trip['id']
            line=self.card(body)
            title=wrap(trip['title'],'ToolTitle');line.addWidget(title)
            row=QHBoxLayout()
            metadata=wrap(self.range(trip)+'  ·  '+self.role_text(trip['role']),'Muted')
            row.addWidget(metadata,1)
            targets=[title,metadata]
            if self.app is not None and trip['role']=='owner':
                share=button('分享',lambda i=ident:self.share_from_list(i),pict='travel_share')
                share.setIconSize(QSize(19,19));share.setEnabled(self.verified and self.list_share is None)
                row.addWidget(share);targets.append(share)
            view=button('查看行程  ›',lambda i=ident:self.open(i),'DiscoverOpen')
            row.addWidget(view);targets.append(view);line.addLayout(row)
            if self.app is not None and trip['role']=='owner':
                install_trip_context(line.parentWidget(),targets,
                                     lambda point,i=ident:self.open_trip_context(i,point),
                                     trip['title'])
        if not trips:
            line=self.card(body)
            line.addWidget(wrap('还没有行程','ToolTitle'))
            line.addWidget(wrap('为周末出发做个计划，或输入好友分享的邀请码。','Muted'))
            if self.app is None and self.who=='bowen_demo':line.addWidget(button('载入深圳示例',self.example),0,Qt.AlignmentFlag.AlignLeft)

    def share_from_list(self,ident):
        if self.ident or not self.verified or self.list_share:return
        self.list_share=object();ticket=self.list_share
        self.render_preview()
        def received(trip,error):
            if ticket is not self.list_share:return
            self.list_share=None
            self.render_preview()
            if error:
                if getattr(error,'code',None) in ('missing','login','denied'):
                    if self.cache:self.cache.forget(self.who,ident)
                    self.draw()
                self.alert('无法分享行程',str(error))
            elif trip.get('role')=='owner':
                if self.cache:self.cache.put(self.who,ident,trip)
                self.share_real(trip)
            else:self.alert('无法分享行程','只有创建者可以分享。')
        self.store.preview(ident,received)

    @staticmethod
    def range(trip):
        return trip['start'].replace('-','.')+'  至  '+trip['end'].replace('-','.')

    @staticmethod
    def role_text(role):
        return {'owner':'创建者','editor':'可协作编辑','viewer':'仅查看'}[role]

    @staticmethod
    def card(body,name='DiscoverCard'):
        card,rows=panel(name);card.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        rows.setContentsMargins(14,12,14,12);rows.setSpacing(7);body.addWidget(card)
        return rows

    def draw_trip(self,body,trip):
        top=QHBoxLayout();top.addWidget(button('‹  全部行程',self.home,'DiscoverOpen'));top.addStretch()
        top.addWidget(wrap(self.role_text(trip['role']),'Muted'));body.addLayout(top)
        head=self.card(body,'DiscoverHero')
        head.addWidget(wrap(trip['title'],'DiscoverTitle'))
        line=QHBoxLayout();line.addWidget(wrap(self.range(trip),'Muted'),1)
        if self.app is not None:line.addWidget(button('刷新',self.draw))
        if trip['role']=='owner' and self.can_edit_rows(trip):
            share=button('分享',lambda:self.share_real(trip) if self.app is not None else self.share(),pict='travel_share')
            share.setIconSize(QSize(19,19));line.addWidget(share)
        if self.can_edit_rows(trip):line.addWidget(button('＋ 添加安排',lambda:self.edit(trip),'Primary'))
        head.addLayout(line)
        first,last=date.fromisoformat(trip['start']),date.fromisoformat(trip['end'])
        ndays=(last-first).days+1
        selected=self.day or trip['start']
        dates=QComboBox();dates.setAccessibleName('选择行程日期')
        for i in range(ndays):
            dt=first+timedelta(days=i)
            dates.addItem(f'第{i+1}天  ·  {dt.month}月{dt.day}日',dt.isoformat())
        dates.setCurrentIndex(max(0,dates.findData(selected)))
        dates.currentIndexChanged.connect(lambda _:self.select_day(dates.currentData()))
        line=QHBoxLayout()
        if ndays<=4:
            for i in range(ndays):
                key=dates.itemData(i);tab=button(dates.itemText(i),lambda d=key:self.select_day(d),'DiscoverOpen' if selected==key else '')
                tab.setProperty('selected',selected==key)
                if selected==key:tab.setAccessibleDescription('当前选中的日期')
                line.addWidget(tab)
            dates.deleteLater()
        else:line.addWidget(dates)
        line.addStretch(1);body.addLayout(line)
        items=[e for e in trip['events'] if e['day']==selected]
        if not items: self.card(body).addWidget(wrap('这一天还没有安排。','Muted'))
        else:
            from travel_timeline import add_timeline
            add_timeline(self, body, trip, items, can_edit=self.can_edit_rows(trip))

    def select_day(self,value):
        self.day=value
        if self.app is None:self.draw()
        else:self.render_preview()

    def owned_list_trip(self,ident):
        if self.app is None or self.ident is not None or not isinstance(self.preview,list):
            return None
        return next((t for t in self.preview if t.get('id')==ident and t.get('role')=='owner'),None)

    def open_trip_context(self,ident,point):
        if self.owned_list_trip(ident) is None:return
        show_trip_context(self,point,
                          on_view=lambda:self.open(ident) if self.owned_list_trip(ident) else None,
                          on_share=lambda:self.share_from_list(ident),
                          on_remove=lambda:self.remove_trip(ident),
                          verified=self.verified, can_share=self.list_share is None)

    def remove_trip(self,ident):
        trip=self.owned_list_trip(ident)
        if not self.verified or trip is None:return
        d,rows=self.form('删除整个行程')
        rows.addWidget(wrap('删除「'+trip['title']+'」？','ToolTitle'))
        rows.addWidget(wrap('所有安排会被删除，好友将无法再打开行程，包括聊天里已经发出的行程卡片。此操作无法撤销。','Muted'))
        bar=QHBoxLayout();bar.addStretch()
        cancel=button('取消',d.reject);cancel.setAutoDefault(True);cancel.setDefault(True)
        erase=button('删除行程',d.accept);erase.setAutoDefault(False)
        erase.setStyleSheet('QPushButton{color:#a91e3f;}')
        bar.addWidget(cancel);bar.addWidget(erase);rows.addLayout(bar)
        cancel.setFocus()
        if d.exec()!=QDialog.DialogCode.Accepted:return
        if not self.verified or self.owned_list_trip(ident) is None:return
        try:self.store.remove_trip(ident)
        except (ValueError,sqlite3.Error) as e:
            self.alert('删除未完成',str(e));self.draw();return
        if self.cache:self.cache.forget(self.who,ident,global_remove=True)
        # Remove the deleted row immediately without dropping unrelated rows.
        self.preview=[entry for entry in self.preview if entry.get('id')!=ident]
        self.draw()

    def map(self,url):
        try:uri, _=map_url(url)
        except TripError as error:self.alert('地图链接',str(error));return
        if not QDesktopServices.openUrl(QUrl(uri)):
            self.alert('地图链接','无法打开默认浏览器，请检查系统设置。')

    def alert(self,title,content):
        QMessageBox.information(self,title,content)

    def form(self,title):
        d=QDialog(self);d.setWindowTitle(title);d.setMinimumWidth(430)
        layout=QVBoxLayout(d);layout.setSpacing(10);layout.setContentsMargins(14,12,14,12)
        return d,layout

    def fields(self,title,fields,submit,do,*,detail='',paired=False):
        d,rows=self.form(title)
        if detail:
            rows.addWidget(wrap(detail,'Muted'))
            rows.addSpacing(2)
        def field_column(target, name, widget):
            label=wrap(name,'ToolEyebrow');label.setBuddy(widget)
            target.addWidget(label);target.addWidget(widget);widget.setAccessibleName(name)
        if paired:
            for name,widget in fields[:-2]:
                field_column(rows,name,widget)
            pair=QHBoxLayout();pair.setSpacing(12)
            for name,widget in fields[-2:]:
                column=QVBoxLayout();column.setSpacing(6)
                field_column(column,name,widget);pair.addLayout(column,1)
            rows.addLayout(pair)
        else:
            for name,widget in fields:
                field_column(rows,name,widget)
        error=wrap('','Muted');error.hide();rows.addWidget(error)
        controls=QHBoxLayout();controls.addStretch()
        controls.addWidget(button('取消',d.reject))
        def save():
            try:do()
            except (ValueError,sqlite3.Error) as e:error.setText(str(e));error.show()
            else:d.accept()
        controls.addWidget(button(submit,save,'Primary'));rows.addLayout(controls)
        return d.exec()==QDialog.DialogCode.Accepted

    def day_widget(self,value,minimum=None,maximum=None):
        return date_field(self,value,minimum,maximum)

    def create(self):
        title=QLineEdit();title.setMaxLength(60);title.setPlaceholderText('例如：深圳周末两日游')
        today=date.today().isoformat();start=self.day_widget(today);end=self.day_widget(today)
        start.dateChanged.connect(lambda dt:end.setMinimumDate(dt))
        end.setMinimumDate(start.date())
        out=[]
        if self.fields('新建旅行行程',[('行程名称',title),('开始日期',start),('结束日期',end)],'创建行程',
                       lambda:out.append(self.store.create(self.who,title.text(),start.date().toString('yyyy-MM-dd'),end.date().toString('yyyy-MM-dd'))),
                       detail='先给旅行起个名字，选好日期后就能安排行程。',paired=True):
            self.open(out[0])

    def edit(self,trip,record=None):
        r=record or {}; day=self.day_widget(r.get('day',self.day or trip['start']),trip['start'],trip['end'])
        at=time_field(self,r.get('at','09:30'))
        place=QLineEdit(r.get('place',''));place.setMaxLength(100)
        url=QLineEdit(r.get('map',''));url.setMaxLength(2048);url.setPlaceholderText('从高德、百度、腾讯等地图复制分享链接')
        note=QPlainTextEdit(r.get('note',''));note.setPlaceholderText('例如：从哪个入口集合');note.setFixedHeight(82)
        def save():
            self.store.save(self.who,trip['id'],day.date().toString('yyyy-MM-dd'),at.time().toString('HH:mm'),place.text(),url.text(),note.toPlainText(),r.get('id'),r.get('rev'))
        if self.fields('编辑安排' if record else '添加安排',[('日期',day),('时间',at),('目的地名称',place),('地图分享链接（选填）',url),('备注（选填）',note)],'保存安排',save):
            self.day=day.date().toString('yyyy-MM-dd');self.draw()

    def remove(self,event):
        if QMessageBox.question(self,'删除安排','删除「'+event['place']+'」？')==QMessageBox.StandardButton.Yes:
            try:self.store.delete(self.who,self.ident,event['id'],event['rev'])
            except (ValueError,sqlite3.Error) as e:self.alert('删除安排',str(e))
            self.draw()

    def join(self):
        code=QLineEdit();code.setMaxLength(6);code.setValidator(QIntValidator(0,999999,code));code.setPlaceholderText('6 位数字')
        out=[]
        if self.fields('通过邀请码加入',[('邀请码',code)],'查看行程',lambda:out.append(self.store.join(self.who,code.text()))):
            self.open(out[0])

    def chat(self):
        d,rows=self.form('演示聊天')
        rows.addWidget(wrap('只有本机演示身份可以看到这里的消息。','Muted'))
        sent=self.store.chats(self.who)
        if not sent: rows.addWidget(wrap('暂无行程卡片。','Muted'))
        def go(ident):
            d.accept();self.open(ident)
        for trip in sent:
            card=self.card(rows,'DiscoverHero')
            card.addWidget(wrap('来自 '+IDENTITIES[trip['sender']],'Muted'))
            card.addWidget(wrap(trip['title'],'ToolTitle'))
            card.addWidget(button('查看行程  ›',lambda i=trip['id']:go(i),'DiscoverOpen'))
        rows.addWidget(button('关闭',d.reject));d.exec()

    def share(self):
        d,rows=self.form('分享行程')
        rows.addWidget(wrap('这是本机演示，不会发送给真实好友。对方默认只读。','Muted'))
        recipient=next(x for x in IDENTITIES if x!=self.who)
        rows.addWidget(wrap('好友：'+IDENTITIES[recipient],'ToolTitle'))
        row=QHBoxLayout();rows.addLayout(row)
        msg=wrap('','Muted')
        share_code=QLineEdit();share_code.setReadOnly(True);share_code.setMaxLength(6);share_code.setAccessibleName('演示邀请码');share_code.hide()
        copy=button('复制邀请码',lambda:QApplication.clipboard().setText(share_code.text()));copy.hide()
        status=wrap('','Muted')
        controls=QHBoxLayout();controls.addWidget(share_code,1);controls.addWidget(copy);rows.addLayout(controls)
        def share_chat():
            try:self.store.share(self.who,self.ident,recipient)
            except (ValueError,sqlite3.Error) as e:msg.setText(str(e));return
            msg.setText('行程卡片已发到演示聊天。切换好友身份即可查看。');refresh()
        def code():
            try:value=self.store.code(self.who,self.ident)
            except (ValueError,sqlite3.Error) as e:msg.setText(str(e));return
            share_code.setText(value);share_code.show();copy.show()
            msg.setText('邀请码 24 小时有效；重新生成会使旧邀请码失效。')
        def role(new):
            try:self.store.role(self.who,self.ident,recipient,new)
            except (ValueError,sqlite3.Error) as e:msg.setText(str(e));return
            msg.setText('编辑权限已更新。');refresh()
        row.addWidget(button('发送到演示聊天',share_chat,'Primary'))
        row.addWidget(button('生成邀请码',code,'DiscoverOpen'))
        rows.addWidget(msg);rows.addSpacing(6);rows.addWidget(wrap('编辑权限','ToolTitle'))
        readonly=QRadioButton('仅我可编辑');editable=QRadioButton('允许此好友编辑')
        readonly.clicked.connect(lambda:role('viewer'));editable.clicked.connect(lambda:role('editor'))
        rows.addWidget(readonly);rows.addWidget(editable);rows.addWidget(status)
        def refresh():
            current=self.store.get(self.who,self.ident)['members'].get(recipient)
            readonly.setChecked(current!='editor');editable.setChecked(current=='editor')
            editable.setEnabled(current is not None);readonly.setEnabled(current is not None)
            status.setText('好友还没加入，先发卡片或让对方输入邀请码。' if current is None else '当前仅你可编辑。' if current=='viewer' else '当前好友可以新增、编辑和删除安排。')
        refresh();rows.addWidget(button('完成',d.accept));d.exec()


    def share_real(self,trip):
        ident=trip['id']
        d,rows=self.form('分享行程')
        rows.addWidget(wrap('可以发到聊天、生成邀请码，或复制只读链接。好友加入后默认只能查看。','Muted'))
        choices={}
        available=set()
        for r in self.app.threads:
            if r.get('status')=='accepted' and r.get('can_send') and r.get('username'):
                choices[r['username']]=r.get('nickname') or r['username']
                available.add(r['username'])
        for user in trip['members']:choices.setdefault(user,user)
        friend=QComboBox()
        for user,label in sorted(choices.items(),key=lambda kv:kv[1]):
            friend.addItem(f'{label}  (@{user})' if label!=user else '@'+user,user)
        if not choices:friend.addItem('没有可发送的聊天会话',None)
        friend.setAccessibleName('选择好友');rows.addWidget(friend)
        msg=wrap('','Muted')
        read_only=QRadioButton('仅我可编辑')
        edit_allowed=QRadioButton('允许所选好友编辑')
        result=QLineEdit();result.setReadOnly(True);result.setAccessibleName('邀请码');result.hide()
        link=QLineEdit();link.setReadOnly(True);link.setAccessibleName('站外只读链接');link.hide()
        def run(fn,success):
            try:value=fn()
            except (ValueError,sqlite3.Error) as error:msg.setText(str(error));return None
            msg.setText(success);return value
        def send():
            user=friend.currentData()
            if run(lambda:(self.store.share(self.who,ident,user),True)[1],'行程卡片已发送。'):
                try:trip['members']=self.store.get(self.who,ident)['members']
                except ValueError:pass
                refresh()
        def generate():
            code=run(lambda:self.store.code(self.who,ident),'邀请码 24 小时有效；重新生成会使旧邀请码失效。')
            if code:result.setText(code);result.show();copy.show()
        def generate_link():
            url=run(lambda:self.store.public_link(ident),'链接 7 天有效；再次生成会让旧链接失效。站外访客只能查看。')
            if url:link.setText(url);link.show();copy_link.show()
        def copy_text(field,success):
            if field.text():
                QApplication.clipboard().setText(field.text())
                msg.setText(success)
        def change():
            user=friend.currentData();new='editor' if edit_allowed.isChecked() else 'viewer'
            if run(lambda:(self.store.role(self.who,ident,user,new),True)[1],'编辑权限已保存。'):
                trip['members'][user]=new
            refresh()
        bar=QHBoxLayout();rows.addLayout(bar)
        send_button=button('发送到聊天',send,'Primary',pict='chat')
        send_button.setIcon(icon('chat',22,'#38214f'))
        invite_button=button('生成邀请码',generate,'DiscoverOpen',pict='invite_code')
        link_button=button('生成链接',generate_link,'DiscoverOpen',pict='web_link')
        for control in (send_button,invite_button,link_button):
            control.setIconSize(QSize(19,19));control.setMinimumHeight(42)
            control.setSizePolicy(QSizePolicy.Policy.Ignored,QSizePolicy.Policy.Fixed)
            bar.addWidget(control,1)
        line=QHBoxLayout();rows.addLayout(line);line.addWidget(result,1)
        copy=button('复制邀请码',lambda:copy_text(result,'已复制邀请码。'));copy.hide();copy.setMinimumWidth(94);line.addWidget(copy)
        line=QHBoxLayout();rows.addLayout(line);line.addWidget(link,1)
        copy_link=button('复制链接',lambda:copy_text(link,'已复制只读链接。'))
        copy_link.hide();copy_link.setMinimumWidth(94);line.addWidget(copy_link)
        rows.addWidget(wrap('编辑权限','ToolTitle'));rows.addWidget(read_only);rows.addWidget(edit_allowed)
        apply=button('保存权限',change);rows.addWidget(apply)
        rows.addWidget(msg)
        def refresh():
            user=friend.currentData()
            send_button.setEnabled(user in available)
            before=trip['members'].get(user)
            read_only.setEnabled(before is not None);edit_allowed.setEnabled(before is not None);apply.setEnabled(before is not None)
            (edit_allowed if before=='editor' else read_only).setChecked(True)
        friend.currentIndexChanged.connect(refresh);refresh()
        preview=self.card(rows,'DiscoverHero')
        preview.addWidget(wrap('聊天卡片预览','ToolEyebrow'))
        card_row=QHBoxLayout();card_row.setSpacing(9);preview.addLayout(card_row)
        brand=QLabel();brand.setObjectName('TravelShareBrand');brand.setPixmap(brand_icon().pixmap(38,38));card_row.addWidget(brand)
        copy_row=QVBoxLayout();copy_row.setSpacing(3);card_row.addLayout(copy_row,1)
        copy_row.addWidget(wrap(trip['title'],'ToolTitle'));copy_row.addWidget(wrap('查看行程  ›','ToolEyebrow'))
        rows.addWidget(button('完成',d.accept));d.exec()

    def example(self):
        a=date.today()+timedelta(days=(5-date.today().weekday())%7 or 7)
        ident=self.store.create(self.who,'深圳周末两日游',a.isoformat(),(a+timedelta(days=1)).isoformat())
        self.store.save(self.who,ident,a.isoformat(),'09:30','深圳湾公园','https://uri.amap.com/search?keyword=%E6%B7%B1%E5%9C%B3%E6%B9%BE%E5%85%AC%E5%9B%AD&city=shenzhen','从海风运动公园入口集合')
        self.store.save(self.who,ident,a.isoformat(),'12:00','午餐','','到附近再选餐厅')
        self.open(ident)
