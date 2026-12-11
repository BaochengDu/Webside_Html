"""Native Bowen AI voice bubbles. Audio stays in memory and is account-scoped."""
import base64
import re
from dataclasses import dataclass

from PySide6.QtCore import QBuffer, QByteArray, QIODevice, Qt, QUrl
from PySide6.QtMultimedia import QAudioOutput, QMediaPlayer
from PySide6.QtWidgets import QHBoxLayout

from native_ui import button, panel, wrap


PATH = '/api/avatar-voice'
KINDS = ('egg', 'requested')
MAX_AUDIO = 2_000_000
_END = re.compile(r'(?<=[。！？!?])(?=[^。！？!?」』”’）)])|(?<=\.)\s+|\n+')
_WANTS = re.compile(r'(?:想听|要听|试试|听听|能听|可以听)[^。！？\n]{0,12}(?:声音|语音|说话|念)|(?:发|回|用|来|讲|说|录)[^。！？\n]{0,10}(?:条|段|个|用)?语音|语音(?:回|答|回复|来一条)|念给我听')
_NEGATIVE = re.compile(r'(?:不要|别|不用|不想|不必)\s*(?:再\s*)?(?:发|回|用|来|听|录|说)?[^。！？\n]{0,7}(?:语音|声音)')


def chunks(text):
    parts = [p.strip() for p in _END.split(text.strip()) if p.strip()]
    if len(parts) > 3:
        parts = parts[:2] + [' '.join(parts[2:])]
    return parts


def wants_voice(text):
    return bool(_WANTS.search(text) and not _NEGATIVE.search(text))


def trigger(text, count):
    return 'requested' if wants_voice(text) else 'egg' if count > 0 and count % 30 == 0 else None


def metadata(row):
    value = row.get('voice')
    if not isinstance(value,dict):
        return None
    k,p,d,t=(value.get(field) for field in ('kind','pick','duration_ms','transcript'))
    if k not in KINDS or type(p) is not int or not 0 <= p < 2**31:
        return None
    if type(d) is not int or not 0 < d <= 60_000 or not isinstance(t,str) or not 0 < len(t.strip()) <= 400:
        return None
    return {'kind':k,'pick':p,'duration_ms':d,'transcript':t.strip()}


@dataclass(frozen=True)
class Clip:
    meta: dict
    audio: bytes


def fetch(api,kind,pick):
    response=api.avatar_voice(kind,pick)
    if not isinstance(response,dict) or response.get('mime')!='audio/mpeg':
        raise ValueError('无可用语音')
    meta=metadata({'voice':{**response,'kind':kind,'pick':pick}})
    encoded=response.get('audio_b64')
    if not meta or not isinstance(encoded,str) or not 0 < len(encoded) <= 4 * ((MAX_AUDIO + 2)//3):
        raise ValueError('语音数据无效')
    raw=base64.b64decode(encoded,validate=True)
    if not 0 < len(raw)<=MAX_AUDIO or not (raw.startswith(b'ID3') or len(raw)>=2 and raw[0]==255 and raw[1]&224==224):
        raise ValueError('语音数据损坏')
    return Clip(meta,raw)


class Playback:
    def __init__(self,app):
        self.app=app
        self.player=None
        self.buffer=None
        self.clip_id=None
        self.current=None
        self.pending=None
        self.cache={}
        self.bytes_cached=0

    def remember(self,ident,clip):
        if ident in self.cache:
            self.bytes_cached-=len(self.cache.pop(ident).audio)
        self.cache[ident]=clip
        self.bytes_cached+=len(clip.audio)
        while self.bytes_cached>8_000_000 or len(self.cache)>14:
            self.bytes_cached-=len(self.cache.pop(next(iter(self.cache))).audio)

    def close(self,logout=False):
        self.pending=None
        self.stop()
        if logout:
            self.cache.clear()
            self.bytes_cached=0

    def stop(self):
        player,device,control=self.player,self.buffer,self.current
        self.player=self.buffer=self.current=self.clip_id=None
        if player:
            player.stop()
            player.setSource(QUrl())
            player.deleteLater()
        if device:device.deleteLater()
        if control:
            try:control.setText(control.property('rest_text'))
            except RuntimeError:pass

    def toggle(self,ident,meta,control):
        if self.clip_id==ident:
            self.stop()
            return
        self.stop()
        if ident in self.cache:
            self.pending=None
            self.play(ident,self.cache[ident],control)
            return
        self.pending=token=object()
        control.setText('加载中…')
        def ready(clip,error):
            if self.pending is not token:
                try:control.setText(control.property('rest_text'))
                except RuntimeError:pass
                return
            self.pending=None
            if error:
                control.setText(control.property('rest_text'))
                self.app.hint.setText('语音暂不可用，稍后可重试。')
                return
            self.remember(ident,clip)
            self.play(ident,clip,control)
        self.app.job(lambda:fetch(self.app.api,meta['kind'],meta['pick']),ready,'view')

    def play(self,ident,clip,control):
        p=QMediaPlayer(self.app);a=QAudioOutput(p);p.setAudioOutput(a)
        b=QBuffer(self.app);b.setData(QByteArray(clip.audio));b.open(QIODevice.OpenModeFlag.ReadOnly)
        self.player,self.buffer,self.clip_id,self.current=p,b,ident,control
        def status(value):
            if self.player is p and value in (QMediaPlayer.MediaStatus.EndOfMedia,QMediaPlayer.MediaStatus.InvalidMedia):
                self.stop()
        def failure(*_):
            if self.player is p:
                self.stop()
                self.app.hint.setText('语音播放失败，可再点一次重试。')
        p.mediaStatusChanged.connect(status)
        p.errorOccurred.connect(failure)
        control.setText('■  停止')
        p.setSourceDevice(b,QUrl('voice.mp3'))
        if self.player is p:p.play()

    def bubble(self,layout,record):
        meta=metadata(record)
        if meta is None:return
        line=QHBoxLayout();line.setSpacing(5)
        resting=f'◖))  {max(1,(meta["duration_ms"]+999)//1000)}″'
        play=button(resting,lambda:None,'AvatarVoicePlay')
        play.setProperty('rest_text',resting)
        play.setAccessibleName('播放 AI 合成语音')
        play.setFixedHeight(31);play.setMinimumWidth(72)
        play.clicked.connect(lambda _=False:self.toggle(record['id'],meta,play))
        line.addWidget(play)
        toggle=button('转',lambda:None,'AvatarVoiceToggle')
        toggle.setAccessibleName('转文字')
        toggle.setCheckable(True)
        toggle.setFixedSize(24,24)
        line.addWidget(toggle)
        line.addStretch()
        layout.addLayout(line)
        layout.addWidget(wrap('AI 合成','Muted'))
        transcript,body=panel('AvatarVoiceTranscript')
        transcript.setAttribute(Qt.WidgetAttribute.WA_StyledBackground,True)
        transcript.setMaximumWidth(340)
        body.setContentsMargins(10,8,10,8)
        label=wrap(meta['transcript'])
        label.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        body.addWidget(label)
        transcript.setVisible(False)
        def show_transcript(opened):
            if opened:
                label.ensurePolished()
                width=min(320,max(34,label.fontMetrics().horizontalAdvance(label.text())+2))
                label.setFixedWidth(width)
                label.setFixedHeight(max(label.fontMetrics().height(),label.heightForWidth(width)))
            transcript.setVisible(opened)
        toggle.toggled.connect(show_transcript)
        layout.addWidget(transcript,0,Qt.AlignmentFlag.AlignLeft)
