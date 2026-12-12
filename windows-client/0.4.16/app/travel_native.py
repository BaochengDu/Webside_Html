"""Native Windows itinerary preview, embedded in Discover."""
from datetime import date, timedelta
import sqlite3
from PySide6.QtCore import QDate,QTime,QUrl
from PySide6.QtGui import QDesktopServices,QIntValidator,QPainter,QPainterPath,QColor,QPen,QIcon
from native_ui import *
from trip_store import IDENTITIES, Store, map_url, TripError

class Travel(QWidget):
    def __init__(self, path, parent=None, app=None):
        super().__init__(parent)
        self.app=app
        self.store=Store(path) if app is None else None
        self.who=next(iter(IDENTITIES)) if app is None else app.owner.get('username')
        self.ident=None;self.day=None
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
        self.ident=ident;self.day=None;self.draw()

    def home(self):
        self.ident=self.day=None;self.draw()

    def draw(self):
        canvas,body=panel('Canvas');body.setContentsMargins(1,1,8,10);body.setSpacing(10)
        self.scroll.setWidget(canvas)
        if self.ident:
            try:trip=self.store.get(self.who,self.ident)
            except (ValueError,sqlite3.Error) as e:
                self.ident=self.day=None;self.mid=wrap(str(e),'Muted');body.addWidget(self.mid);self.draw_home(body)
            else:self.draw_trip(body,trip)
        else:self.draw_home(body)
        body.addStretch()

    def draw_home(self,body):
        row=QHBoxLayout()
        row.addWidget(wrap('我的旅行','DiscoverTitle'),1)
        if self.app is None:row.addWidget(button('演示聊天',self.chat,'DiscoverOpen'))
        row.addWidget(button('输入邀请码',self.join))
        row.addWidget(button('＋ 新建行程',self.create,'Primary'))
        body.addLayout(row)
        if self.app is None:
            body.addWidget(wrap('切换上方演示身份，体验分享、加入和协作。这里不会向真实好友发送任何内容。','Muted'))
        try:trips=self.store.list(self.who)
        except (ValueError,sqlite3.Error) as e:
            body.addWidget(wrap(str(e),'Muted'));body.addWidget(button('重试',self.draw));return
        for trip in trips:
            line=self.card(body)
            line.addWidget(wrap(trip['title'],'ToolTitle'))
            row=QHBoxLayout();row.addWidget(wrap(self.range(trip)+'  ·  '+self.role_text(trip['role']),'Muted'),1)
            row.addWidget(button('查看行程  ›',lambda ident=trip['id']:self.open(ident),'DiscoverOpen'));line.addLayout(row)
        if not trips:
            line=self.card(body)
            line.addWidget(wrap('还没有行程','ToolTitle'))
            line.addWidget(wrap('为周末出发做个计划，或输入好友分享的演示邀请码。','Muted'))
            if self.app is None and self.who=='bowen_demo':line.addWidget(button('载入深圳示例',self.example),0,Qt.AlignmentFlag.AlignLeft)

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
        if trip['role']=='owner':line.addWidget(button('分享',lambda:self.share_real(trip) if self.app is not None else self.share()))
        if trip['role']!='viewer':line.addWidget(button('＋ 添加安排',lambda:self.edit(trip),'Primary'))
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
        for e in items:
            block=self.card(body);row=QHBoxLayout();row.setSpacing(12)
            t=wrap(e['at'],'ToolEyebrow');t.setFixedWidth(55);row.addWidget(t,0,Qt.AlignmentFlag.AlignTop)
            details=QVBoxLayout();details.addWidget(wrap(e['place'],'ToolTitle'))
            if e['note']:details.addWidget(wrap(e['note'],'Muted'))
            try:url,provider=map_url(e['map'])
            except TripError:url,provider='',''
            if url:
                b=button('   打开'+provider+'   ↗',lambda u=url:self.map(u),'DiscoverOpen')
                b.setIcon(self.pin());b.setIconSize(QSize(19,19));b.setMinimumHeight(42)
                b.setAccessibleName(e['place']+' · 打开'+provider);details.addWidget(b)
            row.addLayout(details,1)
            if trip['role']!='viewer':
                actions=QVBoxLayout()
                actions.addWidget(button('编辑',lambda current=e:self.edit(trip,current)))
                actions.addWidget(button('删除',lambda current=e:self.remove(current)));actions.addStretch()
                row.addLayout(actions)
            block.addLayout(row)

    def select_day(self,value):
        self.day=value;self.draw()

    @staticmethod
    def pin():
        pix=QPixmap(24,24);pix.fill(Qt.GlobalColor.transparent)
        p=QPainter(pix);p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor('#7852c6'))
        shape=QPainterPath();shape.moveTo(12,22);shape.cubicTo(9,17,4,13,4,9);shape.cubicTo(4,-1,20,-1,20,9);shape.cubicTo(20,13,15,17,12,22)
        p.drawPath(shape)
        p.setBrush(QColor('#f5efff'));p.drawEllipse(9,6,6,6);p.end()
        return QIcon(pix)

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

    def fields(self,title,fields,submit,do):
        d,rows=self.form(title)
        for name,widget in fields:
            label=wrap(name,'ToolEyebrow');label.setBuddy(widget)
            rows.addWidget(label);rows.addWidget(widget);widget.setAccessibleName(name)
        error=wrap('','Muted');rows.addWidget(error)
        controls=QHBoxLayout();controls.addStretch()
        controls.addWidget(button('取消',d.reject))
        def save():
            try:do()
            except (ValueError,sqlite3.Error) as e:error.setText(str(e))
            else:d.accept()
        controls.addWidget(button(submit,save,'Primary'));rows.addLayout(controls)
        return d.exec()==QDialog.DialogCode.Accepted

    @staticmethod
    def day_widget(value,minimum=None,maximum=None):
        w=QDateEdit(QDate.fromString(value,'yyyy-MM-dd'));w.setDisplayFormat('yyyy-MM-dd');w.setCalendarPopup(True)
        if minimum:w.setMinimumDate(QDate.fromString(minimum,'yyyy-MM-dd'))
        if maximum:w.setMaximumDate(QDate.fromString(maximum,'yyyy-MM-dd'))
        return w

    def create(self):
        title=QLineEdit();title.setMaxLength(60);title.setPlaceholderText('例如：深圳周末两日游')
        today=date.today().isoformat();start=self.day_widget(today);end=self.day_widget(today)
        start.dateChanged.connect(lambda dt:end.setMinimumDate(dt))
        end.setMinimumDate(start.date())
        out=[]
        if self.fields('新建旅行行程',[('行程名称',title),('开始日期',start),('结束日期',end)],'创建行程',
                       lambda:out.append(self.store.create(self.who,title.text(),start.date().toString('yyyy-MM-dd'),end.date().toString('yyyy-MM-dd')))):
            self.open(out[0])

    def edit(self,trip,record=None):
        r=record or {}; day=self.day_widget(r.get('day',self.day or trip['start']),trip['start'],trip['end'])
        at=QTimeEdit(QTime.fromString(r.get('at','09:30'),'HH:mm'));at.setDisplayFormat('HH:mm')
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
        d,rows=self.form('分享行程')
        rows.addWidget(wrap('可以把行程卡片发到聊天，或让好友输入 6 位邀请码。好友加入后默认只能查看。','Muted'))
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
        role=QComboBox();role.addItem('仅我可编辑','viewer');role.addItem('允许所选好友编辑','editor')
        role.setAccessibleName('好友的编辑权限')
        result=QLineEdit();result.setReadOnly(True);result.setAccessibleName('邀请码');result.hide()
        def run(fn,success):
            try:value=fn()
            except (ValueError,sqlite3.Error) as error:msg.setText(str(error));return None
            msg.setText(success);return value
        def send():
            user=friend.currentData()
            run(lambda:(self.store.share(self.who,self.ident,user),True)[1],'行程卡片已发送。')
            try:trip['members']=self.store.get(self.who,self.ident)['members']
            except ValueError:pass
            refresh()
        def generate():
            code=run(lambda:self.store.code(self.who,self.ident),'邀请码 24 小时有效；重新生成会使旧邀请码失效。')
            if code:result.setText(code);result.show();copy.show()
        def change():
            user=friend.currentData();new=role.currentData()
            if run(lambda:(self.store.role(self.who,self.ident,user,new),True)[1],'编辑权限已保存。'):
                trip['members'][user]=new
            refresh()
        bar=QHBoxLayout();rows.addLayout(bar)
        send_button=button('发送到聊天',send,'Primary');bar.addWidget(send_button)
        bar.addWidget(button('生成邀请码',generate,'DiscoverOpen'))
        line=QHBoxLayout();rows.addLayout(line);line.addWidget(result,1)
        copy=button('复制邀请码',lambda:QApplication.clipboard().setText(result.text()));copy.hide();line.addWidget(copy)
        rows.addWidget(wrap('编辑权限','ToolTitle'));rows.addWidget(role)
        apply=button('保存权限',change);rows.addWidget(apply)
        rows.addWidget(msg)
        def refresh():
            user=friend.currentData()
            send_button.setEnabled(user in available)
            before=trip['members'].get(user)
            role.setEnabled(before is not None);apply.setEnabled(before is not None)
            role.setCurrentIndex(1 if before=='editor' else 0)
        friend.currentIndexChanged.connect(refresh);refresh()
        rows.addWidget(button('完成',d.accept));d.exec()

    def example(self):
        a=date.today()+timedelta(days=(5-date.today().weekday())%7 or 7)
        ident=self.store.create(self.who,'深圳周末两日游',a.isoformat(),(a+timedelta(days=1)).isoformat())
        self.store.save(self.who,ident,a.isoformat(),'09:30','深圳湾公园','https://uri.amap.com/search?keyword=%E6%B7%B1%E5%9C%B3%E6%B9%BE%E5%85%AC%E5%9B%AD&city=shenzhen','从海风运动公园入口集合')
        self.store.save(self.who,ident,a.isoformat(),'12:00','午餐','','到附近再选餐厅')
        self.open(ident)
