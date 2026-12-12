"""Native registration, with the same first-party image challenge as the website."""
from __future__ import annotations
import base64, json, re, time, urllib.error, urllib.parse, urllib.request
from native_ui import *
from service import FixedOrigin, ORIGIN, ServiceError, CLOUD
from dialog_chrome import Dialog as QDialog

CONFIG='/api/account-config'
EMAIL=r'[^\s@]+@[^\s@]+\.[^\s@]+'
HEX64=r'[a-f0-9]{64}'
SUPABASE=r'https://[a-z0-9]{20}\.supabase\.co'
SVG_PREFIX='data:image/svg+xml;base64,'
PROMO='注册并完成邮箱验证，即可参加官网同期注册活动。'

def decode_image(url):
    if not isinstance(url,str) or not url.startswith(SVG_PREFIX) or len(url)>160000:
        raise ServiceError('图形验证码暂时无法显示。')
    try:
        raw=base64.b64decode(url[len(SVG_PREFIX):],validate=True)
    except ValueError as e:raise ServiceError('图形验证码暂时无法显示。') from e
    if not re.match(rb'^\s*<svg\b',raw,re.I) or re.search(rb'<!|<\s*(?:script|image|foreignobject)|\b(?:href|on\w+)\s*=|url\s*\(',raw,re.I):
        raise ServiceError('图形验证码暂时无法显示。')
    return raw

class SignupFlow:
    def __init__(self,api):
        self.api=api;self.config=None
        self.opener=urllib.request.build_opener(FixedOrigin())
        self.email=None;self.tokens=None;self.requested=0

    def challenge(self):
        d=self.api.call(CONFIG,body={'action':'challenge'})
        if not re.fullmatch(r'[a-f0-9]{32}',str(d.get('id',''))) and not re.fullmatch(r'[a-f0-9-]{36}',str(d.get('id',''))):
            raise ServiceError('图形验证码暂时无法显示。')
        return d['id'],decode_image(d.get('image'))

    def provider(self,path,method,body=None,token=None,prefer=None):
        if not self.config:
            cfg=self.api.call(CONFIG)
            host,key=cfg.get('host',''),cfg.get('key','')
            if not re.fullmatch(SUPABASE,host) or not isinstance(key,str) or not 20<=len(key)<=4096:
                raise ServiceError('账号服务暂未开放。')
            self.config=(host,key)
        host,key=self.config
        headers={'apikey':key,'Accept':'application/json','Content-Type':'application/json','User-Agent':'TongChat-Windows/0.4.0'}
        if token:headers['Authorization']='Bearer '+token
        if prefer:headers['Prefer']=prefer
        req=urllib.request.Request(host+path,data=json.dumps(body).encode() if body is not None else None,headers=headers,method=method)
        try:
            with self.opener.open(req,timeout=15) as r:
                raw=r.read(1024*1024+1)
                if len(raw)>1024*1024:raise ServiceError('账号服务暂不可用。')
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            raise ServiceError('请求暂未完成，请检查填写的内容，或稍后重试。',e.code) from None
        except (OSError,ValueError):
            raise ServiceError('暂时无法连接账号服务。') from None

    def send_email(self,email,password,challenge,answer):
        verified=self.api.call(CONFIG,body={'action':'verify','id':challenge,'code':answer})
        ticket=verified.get('ticket','')
        if not re.fullmatch(HEX64,ticket):raise ServiceError('图形验证未完成，请换一张图重试。')
        self.provider('/auth/v1/signup','POST',{'email':email,'password':password,'data':{'bowen_signup_ticket':ticket}})
        self.email=email;self.requested=time.monotonic()

    def resend_email(self):
        if not self.email or time.monotonic()-self.requested<60:raise ServiceError('请等 60 秒再重发。')
        self.provider('/auth/v1/resend','POST',{'email':self.email,'type':'signup'})
        self.requested=time.monotonic()

    def verify_email(self,code):
        d=self.provider('/auth/v1/verify','POST',{'email':self.email,'token':code,'type':'email'})
        tokens=d.get('access_token'),d.get('refresh_token')
        if not all(isinstance(x,str) and 12<=len(x)<=4096 for x in tokens):raise ServiceError('邮箱验证未完成，请重试。')
        self.tokens=tokens

    def save(self,username,nickname):
        token,refresh=self.tokens or ('','')
        if not token:raise ServiceError('请先验证邮箱。')
        data=self.provider('/auth/v1/user','GET',token=token)
        ident=data.get('id','')
        if not re.fullmatch(r'[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}',ident,re.I):raise ServiceError('暂时无法验证账户身份。')
        q=urllib.parse.urlencode({'id':'eq.'+ident,'select':'username,nickname,role'})
        try:
            saved=self.provider('/rest/v1/profiles?'+q,'PATCH',{'username':username,'nickname':nickname},token,'return=representation')
        except ServiceError as e:
            # A lost response after saving must not cause a second profile mutation.
            if e.status==409:
                rows=self.provider('/rest/v1/profiles?'+q,'GET',token=token)
                if isinstance(rows,list) and len(rows)==1 and rows[0].get('username')==username:saved=rows
                else:raise ServiceError('这个账号 ID 已被使用，请换一个。',409) from None
            else:raise
        if not isinstance(saved,list) or len(saved)!=1:raise ServiceError('资料未能保存，请重试。')
        self.api.call(CLOUD,body={'refresh_token':refresh},extra_headers={'Authorization':'Bearer '+token})
        return self.api.account()

def register_dialog(app,parent,on_finish):
    flow=SignupFlow(app.api)
    d=QDialog(parent);d.setWindowTitle('注册潼Chat');d.setMinimumWidth(470)
    l=QVBoxLayout(d);l.addWidget(wrap('创建账号','Title'));l.addWidget(wrap(PROMO,'Muted'))
    form=QFormLayout();l.addLayout(form)
    def field(label,n):
        w=QLineEdit();w.setMaxLength(n);form.addRow(label,w);return w
    email=field('邮箱',254);user=field('账号 ID',32);nickname=field('昵称',40);password=field('新密码',64);password.setEchoMode(QLineEdit.EchoMode.Password)
    user.setPlaceholderText('3–32 位小写字母、数字或下划线');password.setPlaceholderText('至少 12 个字符')
    image=QLabel();image.setAccessibleName('六位数字图形验证码');image.setAlignment(Qt.AlignmentFlag.AlignCenter);l.addWidget(image)
    code=QLineEdit();code.setPlaceholderText('输入图片里的 6 位数字');code.setMaxLength(6);l.addWidget(code)
    otp=QLineEdit();otp.setPlaceholderText('输入邮件里的验证码（6–8 位数字）');otp.setMaxLength(8);l.addWidget(otp);otp.hide()
    status=wrap('','Muted');l.addWidget(status)
    row=QHBoxLayout();l.addLayout(row)
    mode='image';pending=False;challenge=None
    load=button('换一张',lambda:reload());row.addWidget(load)
    submit=button('验证图形并发邮件',lambda:act(),'Primary');row.addWidget(submit)
    cancel=button('取消',d.reject);row.addWidget(cancel)
    def update():
        submit.setEnabled(not pending and (mode!='image' or bool(challenge)))
        load.setEnabled(not pending);load.setVisible(mode!='profile')
        if mode=='image':
            load.setText('换一张');submit.setText('验证图形并发邮件')
        elif mode=='email':
            load.setText('重发邮件验证码');submit.setText('验证邮箱')
        else:submit.setText('保存资料并登录')
        for w in (email,password,image,code):form.setRowVisible(w,mode=='image') if w in (email,password) else w.setVisible(mode=='image')
        otp.setVisible(mode=='email')
        for w in (email,password,code,otp,user,nickname):w.setEnabled(not pending)
    def task(fn,cb):
        nonlocal pending
        if pending:return
        pending=True;update()
        def done(value,error):
            nonlocal pending
            if not d.isVisible():return
            pending=False;cb(value,error);update()
        app.job(fn,done,'global')
    def reload():
        nonlocal challenge
        if pending:return
        if mode=='email':
            task(flow.resend_email,lambda _,e:status.setText(str(e) if e else '已重发，请查收邮件。'));return
        if mode!='image':return
        challenge=None;image.clear();code.clear();status.setText('正在加载图形验证码…')
        def result(value,error):
            nonlocal challenge
            if error:status.setText(str(error));return
            ident,svg=value;pic=QPixmap()
            if not pic.loadFromData(svg,'SVG'):status.setText('图形验证码暂时无法显示，请再试。');return
            challenge=ident;image.setPixmap(pic);status.clear()
        task(flow.challenge,result)
    def act():
        nonlocal mode
        if pending:return
        u=user.text().strip();n=nickname.text().strip()
        if not handle(u) or not n:status.setText('请输入有效的账号 ID 和昵称。');return
        if mode=='image':
            em=email.text().strip().lower();pw=password.text();answer=code.text().strip()
            if not re.fullmatch(EMAIL,em) or not 12<=len(pw.encode('utf-8'))<=64:
                status.setText('请输入有效邮箱和 12–64 字节的密码。');return
            if not challenge or not re.fullmatch(r'[0-9]{6}',answer):
                status.setText('请输入图片里的 6 位数字。');return
            ident=challenge
            def done(_,err):
                nonlocal mode,challenge
                challenge=None
                if err:
                    status.setText(str(err)+'  请换一张图重试。');image.clear();code.clear()
                    return
                password.clear();mode='email';status.setText('图形验证通过，请查收邮箱验证码。');otp.setFocus()
            task(lambda:flow.send_email(em,pw,ident,answer),done)
        elif mode=='email':
            pin=otp.text().strip()
            if not re.fullmatch(r'[0-9]{6,8}',pin):status.setText('请输入邮件里的数字验证码。');return
            def done(_,err):
                nonlocal mode
                if err:status.setText('邮箱验证码不正确、已过期或无法验证。');return
                otp.clear();mode='profile';status.setText('邮箱验证成功，请保存账号资料。');user.setFocus()
            task(lambda:flow.verify_email(pin),done)
        else:
            def finish(data,err):
                if err:status.setText(str(err));return
                d.accept();on_finish(data)
            task(lambda:flow.save(u,n),finish)
    for w in (code,otp,password):w.returnPressed.connect(act)
    d.finished.connect(lambda *_:(password.clear(),setattr(flow,'tokens',None)))
    d.open();QTimer.singleShot(0,reload)
    return d
