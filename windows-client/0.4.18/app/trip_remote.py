"""Production travel API client. The server decides membership and edit access."""
import re
from PySide6.QtCore import QEventLoop, QTimer, Qt
from native_ui import QDialog, QVBoxLayout, wrap, uid
from trip_store import TripError,map_url

CARD = re.compile(r'\[\[trip:([a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12})\]\]')

def card_id(body):
    match=CARD.fullmatch(body) if isinstance(body,str) else None
    return match.group(1) if match else None

class TravelRemoteError(TripError):
    def __init__(self,message,code='unavailable'):
        super().__init__(message)
        self.code=code

def travel_result(data,error):
    if error:
        code={401:'login',403:'denied',404:'missing'}.get(getattr(error,'status',0),'unavailable')
        raise TravelRemoteError(str(error),code)
    status=data.get('status') if isinstance(data,dict) else None
    if status!='ok':
        raise TravelRemoteError({'missing':'行程或邀请码不存在，或你没有访问权限。',
            'denied':'没有权限，或对方当前不能接收私信。',
            'conflict':'这条安排已被修改或删除；请刷新后重试。',
            'limited':'操作次数或行程数量达到上限，请稍后再试。',
            'invalid':'行程资料不正确，请检查日期与地图链接。',
            'login':'请先登录潼Chat。'}.get(status,'行程服务暂不可用。'),status or 'unavailable')
    return data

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
        return travel_result(*data)
    def preview(self,ident,callback):
        def done(d,e):
            try:
                result=travel_result(d,e)
                payload=result if ident else result['items']
                if (ident and (result.get('id')!=ident or not isinstance(result.get('events'),list))
                    or not ident and not isinstance(payload,list)):
                    raise TravelRemoteError('行程数据暂不可用。')
            except (TripError,KeyError) as err:callback(None,err)
            else:callback(payload,None)
        self.app.job(lambda:self.app.api.rpc('travel',op='get' if ident else 'list',p={'id':ident} if ident else {}),
                     done,'view',priority=3)
    def remove_trip(self,ident):return self.request('remove_trip',id=ident)
    def list(self,who):return self.request('list')['items']
    def get(self,who,ident):return self.request('get',id=ident)
    def create(self,who,title,start,end):
        return self.request('create',title=title,start=start,end=end)['id']
    def save(self,who,ident,day,at,place,link,note,event=None,rev=None):
        return self.request('save',id=ident,day=day,at=at,place=place,map=map_url(link)[0],note=note,event=event,rev=rev)['id']
    def delete(self,who,ident,event,rev):self.request('delete',id=ident,event=event,rev=rev)
    def role(self,who,ident,recipient,role):self.request('role',id=ident,recipient=recipient,role=role)
    def code(self,who,ident):return self.request('code',id=ident)['code']
    def public_link(self,ident):
        value=self.request('link_create',id=ident)
        token=value.get('token')
        if not isinstance(token,str) or not re.fullmatch(r'[A-Za-z0-9_-]{32}',token):
            raise TravelRemoteError('返回的链接格式不正确。')
        # Keep the capability in the fragment, off request URLs/referrers.
        return 'https://duyuetong.com/travel.html#share='+token
    def join(self,who,code):return self.request('join',code=code)['id']
    def share(self,who,ident,recipient):
        row=next((x for x in self.app.threads if x.get('username')==recipient and x.get('status')=='accepted' and x.get('can_send')),None)
        if not row:raise TripError('先与这位好友建立可以发消息的会话。')
        self.request('share',id=ident,recipient=recipient,thread=row['id'],message=uid())
        self.app.tick()
