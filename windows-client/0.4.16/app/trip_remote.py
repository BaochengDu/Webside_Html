"""Production travel API client. The server decides membership and edit access."""
import re
from PySide6.QtCore import QEventLoop, QTimer, Qt
from native_ui import QDialog, QVBoxLayout, wrap, uid
from trip_store import TripError,map_url

CARD = re.compile(r'\[\[trip:([a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12})\]\]')

def card_id(body):
    match=CARD.fullmatch(body) if isinstance(body,str) else None
    return match.group(1) if match else None

class RemoteStore:
    def __init__(self,app,parent):
        self.app=app
        self.parent=parent
        self.active=False
    def request(self,op,**p):
        if self.active:
            raise TripError('正在处理上一项行程操作。')
        self.active=True
        prior=self.app.session
        loop=QEventLoop()
        dialog=QDialog(self.parent);dialog.setWindowTitle('旅行行程');dialog.set_caption_close(False)
        dialog.setWindowModality(Qt.WindowModality.ApplicationModal)
        dialog.reject=lambda:None
        box=QVBoxLayout(dialog);box.addWidget(wrap('正在同步行程…','Muted'))
        dialog.setMinimumWidth(260)
        data=[]
        def done(r,e):
            data.extend((r,e));loop.quit()
        timer=QTimer(dialog);timer.setSingleShot(True);timer.timeout.connect(loop.quit);timer.start(30000)
        waiting=QTimer(dialog);waiting.setSingleShot(True);waiting.timeout.connect(dialog.show);waiting.start(240)
        try:
            # Using the global dispatcher scope avoids losing the completion signal
            # if the window closes. Never return a result to a different session.
            self.app.job(lambda:self.app.api.rpc('travel',op=op,p=p),done,'global',priority=1)
            loop.exec()
        finally:
            waiting.stop();timer.stop();dialog.hide();dialog.deleteLater();self.active=False
        if prior!=self.app.session:raise TripError('登录状态已改变，请重新打开行程。')
        if not data:raise TripError('同步等待超时。请刷新行程确认操作结果。')
        d,e=data
        if e:raise TripError(str(e))
        status=d.get('status') if isinstance(d,dict) else None
        if status!='ok':
            raise TripError({'missing':'行程或邀请码不存在，或你没有访问权限。',
                'denied':'没有权限，或对方当前不能接收私信。',
                'conflict':'这条安排已被修改或删除；请刷新后重试。',
                'limited':'操作次数或行程数量达到上限，请稍后再试。',
                'invalid':'行程资料不正确，请检查日期与地图链接。',
                'login':'请先登录潼Chat。'}.get(status,'行程服务暂不可用。'))
        return d
    def list(self,who):return self.request('list')['items']
    def get(self,who,ident):return self.request('get',id=ident)
    def create(self,who,title,start,end):
        return self.request('create',title=title,start=start,end=end)['id']
    def save(self,who,ident,day,at,place,link,note,event=None,rev=None):
        return self.request('save',id=ident,day=day,at=at,place=place,map=map_url(link)[0],note=note,event=event,rev=rev)['id']
    def delete(self,who,ident,event,rev):self.request('delete',id=ident,event=event,rev=rev)
    def role(self,who,ident,recipient,role):self.request('role',id=ident,recipient=recipient,role=role)
    def code(self,who,ident):return self.request('code',id=ident)['code']
    def join(self,who,code):return self.request('join',code=code)['id']
    def share(self,who,ident,recipient):
        row=next((x for x in self.app.threads if x.get('username')==recipient and x.get('status')=='accepted' and x.get('can_send')),None)
        if not row:raise TripError('先与这位好友建立可以发消息的会话。')
        self.request('share',id=ident,recipient=recipient,thread=row['id'],message=uid())
        self.app.tick()
