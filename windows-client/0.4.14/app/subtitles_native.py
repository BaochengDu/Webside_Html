"""Native subtitle editor; no browser, no media upload until confirmed."""
from __future__ import annotations

import math
import os
import re
import shutil
import subprocess
import tempfile
import time
import wave
from decimal import Decimal, ROUND_CEILING, ROUND_DOWN
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QUrl, Qt, QTimer
from PySide6.QtGui import QPainter, QPainterPath, QPen, QFont, QColor, QImage
from PySide6.QtWidgets import (
    QFileDialog, QWidget, QHBoxLayout, QVBoxLayout, QLabel, QSlider, QComboBox,
    QSpinBox, QCheckBox, QHeaderView, QTableWidget, QTableWidgetItem, QMessageBox, QScrollArea,
)
from native_ui import button, wrap, uid, panel
from discover_chrome import card, empty_preview, workspace
from service import ServiceError
from dialog_chrome import MessageBox as QMessageBox

RATE = 16000
MAX_DURATION = 3600
LANGUAGES = {'英语':'en','日语':'ja','韩语':'ko','西班牙语':'es','法语':'fr'}
PRECISE = {'billing':'precise','price':'site_fixed_v1'}
BAIDU = '/api/subtitle-baidu'
DEEPSEEK = '/api/subtitle-translate'
WALLET = '/api/cloud-session'

def locate_ffmpeg():
    root = Path(__file__).resolve().parent
    for folder in (root / 'bin', root.parent / 'bin'):
        for name in ('ffmpeg.exe', 'ffmpeg'):
            if (p := folder / name).is_file():
                return str(p)
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except (ImportError, OSError, RuntimeError):
        return shutil.which('ffmpeg')

def ffmpeg(args, timeout=90, cwd=None, check=True):
    binary = locate_ffmpeg()
    if not binary:
        raise ServiceError('当前安装包没有媒体解码组件，暂时只能使用 16 kHz 单声道 PCM WAV。')
    try:
        result = subprocess.run([binary,'-hide_banner','-nostdin',*map(str,args)],
                                stdin=subprocess.DEVNULL, capture_output=True,
                                cwd=cwd, timeout=timeout,
                                creationflags=0x08000000 if os.name=='nt' else 0, check=False)
    except (OSError, subprocess.TimeoutExpired):
        raise ServiceError('媒体处理未完成，请检查文件，或换一个较短的 MP4 / WAV 试试。') from None
    if check and result.returncode:
        raise ServiceError('媒体处理失败，请检查文件是否有音轨或是否支持该格式。')
    return result

def media_pcm(path, max_seconds=MAX_DURATION):
    """Decode an existing file to bounded mono 16-bit little endian 16 kHz PCM."""
    path = Path(path).resolve()
    if not path.is_file() or not 0 < max_seconds <= MAX_DURATION:
        raise ServiceError('请选择有效媒体文件。')
    try:
        with wave.open(str(path),'rb') as stream:
            if (stream.getnchannels(),stream.getsampwidth(),stream.getframerate()) == (1,2,RATE):
                if stream.getnframes() > max_seconds*RATE:
                    raise ServiceError(f'音频超过 {max_seconds//60} 分钟上限。')
                if data := stream.readframes(stream.getnframes()):
                    return data
    except (OSError, EOFError, wave.Error):
        pass
    data = ffmpeg(['-v','error','-protocol_whitelist','file,crypto','-i',path,
                   '-vn','-sn','-dn','-map','0:a:0','-ac','1','-ar',RATE,
                   '-t',str(max_seconds+1),'-f','s16le','pipe:1'], timeout=180).stdout
    if len(data) > max_seconds*RATE*2:
        raise ServiceError(f'音频超过 {max_seconds//60} 分钟上限。')
    if not data or len(data)%2:
        raise ServiceError('没有读到有效音频。')
    return data

def pcm_parts(pcm, seconds=85):
    """Split PCM at the quietest available point near each segment boundary."""
    if not 1<=seconds<=95 or not pcm or len(pcm)%2:
        raise ValueError('Invalid segment limit or PCM')
    from array import array
    import sys
    step = int(seconds*RATE)*2
    out = []
    pos = 0
    while len(pcm)-pos > step:
        end = pos+step
        width = RATE//20*2
        offsets = range(end-min(2*RATE*2,step//2),end-width+1,width)
        def energy(start):
            samples = array('h'); samples.frombytes(pcm[start:start+width])
            if sys.byteorder!='little': samples.byteswap()
            return sum(map(abs,samples))
        cut = min(offsets,key=energy) if offsets else end
        if not cut > pos:
            cut = end
        out.append(pcm[pos:cut]); pos=cut
    out.append(pcm[pos:])
    return out

def probe(path):
    try:
        with wave.open(path,'rb') as w:
            return w.getnframes()/w.getframerate(), False
    except (wave.Error, OSError, EOFError):
        pass
    data = ffmpeg(['-protocol_whitelist','file,crypto','-i',Path(path).resolve()],
                  timeout=20,check=False).stderr.decode('utf-8','replace')
    match = re.search(r'Duration:\s*(\d+):(\d+):(\d+\.\d+)',data)
    if not match:
        raise ServiceError('无法读取文件时长，请选择常见的 MP4 或音频文件。')
    h,m,s=map(float,match.groups())
    return h*3600+m*60+s, bool(re.search(r'Stream #.*Video:',data))

def frame_at(path, at):
    data = ffmpeg(['-v','error','-protocol_whitelist','file,crypto','-ss',f'{at:.3f}',
                   '-i',Path(path).resolve(),'-an','-sn','-frames:v','1',
                   '-vf','scale=960:540:force_original_aspect_ratio=decrease',
                   '-c:v','mjpeg','-f','image2pipe','pipe:1'],timeout=30).stdout
    return QImage.fromData(data)

def clock_string(sec, ass=False):
    unit=100 if ass else 1000
    t=max(0,round(float(sec)*unit)); ms=t%unit;t//=unit
    h,t=divmod(t,3600);m,s=divmod(t,60)
    return f'{h}:{m:02}:{s:02}.{ms:02}' if ass else f'{h:02}:{m:02}:{s:02},{ms:03}'

def read_clock(value):
    value = value.strip()
    match=re.fullmatch(r'(\d{1,2}):(\d\d):(\d\d)[.,](\d{1,3})',value)
    if match:
        h,m,s,z=match.groups()
        value=float(h)*3600+float(m)*60+float(s)+float('0.'+z)
    else:
        value=float(value)
    if not math.isfinite(value) or not 0<=value<=MAX_DURATION:
        raise ValueError('Bad timecode')
    return value

def parse_srt(raw):
    out=[]
    for block in re.split(r'\n[ \t]*\n', raw.replace('\r\n','\n').replace('\r','\n').lstrip('\ufeff').strip()):
        lines=block.splitlines()
        if lines and lines[0].strip().isdigit():
            lines=lines[1:]
        if len(lines)<2 or '-->' not in lines[0]:
            continue
        x,y=(t.strip().split()[0] for t in lines[0].split('-->',1) if t.strip()) if all(t.strip() for t in lines[0].split('-->',1)) else ('','')
        try: a,b=read_clock(x),read_clock(y)
        except ValueError: continue
        if b>a and (body:='\n'.join(lines[1:]).strip()):
            out.append((a,b,body,''))
    return sorted(out)[:12000]

def clean_cues(rows):
    return sorted((a,b,c.strip(),d.strip()) for a,b,c,d in rows
                  if 0<=a<b<=MAX_DURATION and c.strip())

def make_srt(rows,bilingual):
    lines=[]
    for i,(a,b,c,d) in enumerate(clean_cues(rows),1):
        text=c+(f'\n{d}' if bilingual and d else '')
        lines.append(f'{i}\n{clock_string(a)} --> {clock_string(b)}\n{text}')
    return '\n\n'.join(lines)+'\n'

def make_ass(rows,bilingual,style,size,position):
    highlight = '&H0000DFFF' if style==2 else '&H00FFFFFF'
    decoration = '3' if style==1 else '1'
    margin=round(position*7.2)
    font=round(size*7.2)
    lines=[
      '[Script Info]','ScriptType: v4.00+','PlayResX: 1280','PlayResY: 720','ScaledBorderAndShadow: yes',
      '[V4+ Styles]',
      'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding',
      f'Style: Default,Microsoft YaHei,{font},{highlight},&H00FFFFFF,&H66000000,&H66000000,-1,0,0,0,100,100,0,0,{decoration},2,0,2,48,48,{margin},1',
      '[Events]','Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text']
    esc=lambda x: x.replace('\\','＼').replace('{','｛').replace('}','｝').replace('\n',r'\N')
    for a,b,c,d in clean_cues(rows):
        text=esc(c)+(r'\N'+esc(d) if bilingual and d else '')
        lines.append(f'Dialogue: 0,{clock_string(a,True)},{clock_string(b,True)},Default,,0,0,0,,{text}')
    return '\n'.join(lines)+'\n'

def burn_video(path,out,ass):
    with tempfile.TemporaryDirectory(prefix='tongchat-sub-') as folder:
        (Path(folder)/'style.ass').write_text(ass,encoding='utf-8-sig')
        with tempfile.NamedTemporaryFile(prefix='.tongchat-export-',suffix='.mp4',dir=Path(out).resolve().parent,delete=False) as temp:
            tempfile_out=Path(temp.name)
        try:
            ffmpeg(['-v','error','-y','-protocol_whitelist','file,crypto','-i',Path(path).resolve(),
                    '-map','0:v:0','-map','0:a:0?','-vf','ass=style.ass',
                    '-c:v','libx264','-crf','21','-preset','fast','-c:a','aac',
                    '-movflags','+faststart',tempfile_out],timeout=7200,cwd=folder)
            tempfile_out.replace(Path(out).resolve())
        finally:
            tempfile_out.unlink(missing_ok=True)

def format_coin(value, units, ceiling=False):
    amount=Decimal(str(value))/Decimal(str(units))
    amount=amount.quantize(Decimal('.0001'),rounding=ROUND_CEILING if ceiling else ROUND_DOWN)
    return format(amount,'.4f').rstrip('0').rstrip('.') or '0'

class CloudPlan:
    def __init__(self,api,path,parts):
        self.api,self.path=api,path
        self.parts=[dict(meta=m,body=b,headers={'X-Bowen-Request':uid()}) for m,b in parts]
        self.done=[]
        self.balance=None
        self.units=None
        self.max=0
        self.charged=0

    def quotes(self):
        for p in self.parts:
            result=self.api.call(self.path,{**PRECISE,'op':'quote'},p['meta'],extra_headers=p['headers'])
            units=int(result['units_per_coin'])
            if units<=0 or self.units and units!=self.units:
                raise ServiceError('报价单位有变动，请重新报价。')
            self.units=units
            p['headers']['X-Bowen-Quote']=result['quote_token']
            p['expires']=self.expiry(result)
            p['quote_cost']=int(result['max_quanta'])
            p['rate_version']=result.get('rate_version')
            self.max+=p['quote_cost']
        return format_coin(self.max,self.units,ceiling=True)

    @staticmethod
    def expiry(result):
        try:return datetime.fromisoformat(result['expires_at'].replace('Z','+00:00')).timestamp()
        except (KeyError,ValueError,AttributeError,OverflowError):return None

    def check_fresh(self,p):
        # Long videos may outlast a quote. Refresh only never-submitted
        # portions, and only when the confirmed amount and pricing basis match.
        if not p.get('attempted') and p['expires'] and p['expires']<=time.time()+12:
            request={'X-Bowen-Request':p['headers']['X-Bowen-Request']}
            q=self.api.call(self.path,{**PRECISE,'op':'quote'},p['meta'],extra_headers=request)
            if int(q['units_per_coin'])!=self.units or int(q['max_quanta'])!=p['quote_cost'] or q.get('rate_version')!=p['rate_version']:
                raise ServiceError('未提交的部分报价已变动，请重新报价后确认。',412)
            p['headers']['X-Bowen-Quote']=q['quote_token'];p['expires']=self.expiry(q)

    def run(self, allowed=lambda:True):
        for p in self.parts[len(self.done):]:
            if not allowed():raise ServiceError('账户已切换，未提交新音频或字幕。',401)
            self.check_fresh(p)
            p['attempted']=True
            # Follow precisely the metadata-only quote signed by the server.
            # An ambiguous failure leaves the request ID/quote intact for replay.
            result=self.api.call(self.path,{**PRECISE,'op':'run'},p['body'],extra_headers=p['headers'],timeout=90)
            if int(result['units_per_coin'])!=self.units:
                raise ServiceError('服务器返回的额度单位异常，请查看钱包。',503)
            key='translations' if self.path==DEEPSEEK else 'cues'
            values=result.get(key)
            if not isinstance(values,list) or (self.path==DEEPSEEK and (len(values)!=len(p['body']['texts']) or not all(isinstance(x,str) for x in values))):
                raise ServiceError('服务器返回结果有缺失，请按原任务重试。',503)
            charge=int(result['charge_quanta'])
            self.charged+=charge;self.balance=result.get('balance_quanta')
            self.done.append(result)
        return self.done

def translation_parts(rows, target):
    batch=[]; sizes=[]; indexes=[]; out=[]
    def flush():
        out.append(({'counts':[list(sizes)],'target':target},{'texts':list(batch),'target':target}))
        batch.clear(); sizes.clear()
    for idx,(_,_,text,_) in enumerate(rows):
        if not (t:=text.strip()):continue
        count=len(t.encode('utf-16-le'))//2
        if count>600:
            raise ServiceError('有一条字幕超过 600 字，请先拆成较短的字幕。')
        if batch and (len(batch)==25 or sum(sizes)+count>4000):flush()
        batch.append(t);sizes.append(count);indexes.append(idx)
    if batch:flush()
    if not out:raise ServiceError('请先生成、导入或填写中文字幕。')
    return out,indexes

class SubtitleScreen(QWidget):
    def __init__(self):
        super().__init__()
        self.setMinimumHeight(240)
        self.picture=QImage()
        self.text=''
        self.style=0
        self.size=4
        self.bottom=17

    def paintEvent(self,event):
        from PySide6.QtCore import QRectF
        p=QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        if self.picture.isNull() and not self.text:
            empty_preview(p,self,'视频预览','导入视频后可拖动时间轴检查字幕','play',media=True)
            return
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(QColor('#191322'))
        p.drawRoundedRect(QRectF(self.rect()),12,12)
        view=self.rect().adjusted(5,5,-5,-5)
        if not self.picture.isNull():
            from PySide6.QtCore import QSize
            fit=self.picture.size().scaled(view.size(),Qt.AspectRatioMode.KeepAspectRatio)
            x=(self.width()-fit.width())/2;y=(self.height()-fit.height())/2
            view=QRectF(x,y,fit.width(),fit.height())
            p.drawImage(view,self.picture)
        else:
            p.setPen(QColor('#eee7f8'));p.drawText(view,Qt.AlignmentFlag.AlignCenter,'▶  视频预览')
        if self.text:
            font=QFont('Microsoft YaHei');font.setPixelSize(max(12,round(view.height()*self.size/100)));font.setBold(True)
            p.setFont(font);lines=self.text.splitlines()[:10]
            metrics=p.fontMetrics();line_height=metrics.height()
            baseline=view.bottom()-view.height()*self.bottom/100-(len(lines)-1)*line_height
            for line in lines:
                if metrics.horizontalAdvance(line)>view.width()-20:
                    line=metrics.elidedText(line,Qt.TextElideMode.ElideRight,int(view.width()-20))
                width=metrics.horizontalAdvance(line);x=view.center().x()-width/2
                if self.style==1:
                    p.fillRect(QRectF(x-5,baseline-metrics.ascent(),width+10,line_height),QColor(0,0,0,165))
                ink=QPainterPath();ink.addText(x,baseline,font,line)
                p.strokePath(ink,QPen(QColor('#1a1128'),2.6))
                p.fillPath(ink,QColor('#ffdf55' if self.style==2 else '#fff'))
                baseline+=line_height
        p.end()

def subtitle_ui(app,layout):
    widget=SubtitleStudio(app)
    layout.addWidget(widget,1)
    widget.refresh_info()
    return widget

class SubtitleStudio(QWidget):
    def __init__(self,app):
        super().__init__(app)
        self.app=app
        self.path='';self.duration=0;self.video=False;self.plan=None;self.busy=False
        self.generation=0;self.player=None;self.sink=None
        self.session=getattr(app,'session',None)
        self.account_key=(app.owner.get('username') if isinstance(app.owner,dict) else str(app.owner),self.session)
        current=getattr(app,'_native_subtitle_request',None)
        self.previous=current if current and current['account_key']==self.account_key else None
        outer=QVBoxLayout(self);outer.setContentsMargins(0,0,0,0)
        root=workspace(outer)
        coin,wallet=panel('Coin')
        self.wallet=wrap('★ 使用潼币支付 · 登录后查看余额','PaneTitle');wallet.addWidget(self.wallet)
        root.addWidget(coin)
        ingest=card(root,'选择视频和识别方式','生成中文字幕、精校时间轴和双语字幕。普通话识别最长 60 分钟。','01  /  识别')
        source=QHBoxLayout();ingest.addLayout(source)
        self.choose=button('选择视频或音频',self.pick);source.addWidget(self.choose)
        self.file=wrap('还没有选视频','Muted');source.addWidget(self.file,1)
        methods=QHBoxLayout();ingest.addLayout(methods)
        self.mode=QComboBox();self.mode.addItems(['本机识别 · 免费','云端识别 · 潼币']);methods.addWidget(self.mode)
        self.recognize=button('生成中文字幕',self.recognize_now,'Primary');methods.addWidget(self.recognize)
        self.retry=button('重试原任务',self.run_plan);self.retry.hide()
        retryrow=QHBoxLayout();ingest.addLayout(retryrow);retryrow.addWidget(self.retry);retryrow.addStretch()
        methods.addStretch()
        self.status=wrap('本机识别不上网。云端识别只发音频，翻译只发字幕；两项都是先报价、确认后才使用。','Muted')
        ingest.addWidget(self.status)
        review=card(root,'预览与字幕样式','选择要检查的时间点，支持在字幕表中双击跳转。','02  /  预览')
        self.screen=SubtitleScreen();review.addWidget(self.screen)
        playrow=QHBoxLayout();review.addLayout(playrow)
        self.play=button('▶ 播放',self.toggle_play);self.play.setEnabled(False);playrow.addWidget(self.play)
        self.position=QSlider(Qt.Orientation.Horizontal)
        self.position.setRange(0,0);self.position.valueChanged.connect(self.preview)
        self.position.sliderReleased.connect(self.seek_media)
        self.position.actionTriggered.connect(lambda _:QTimer.singleShot(0,self.keyboard_seek))
        playrow.addWidget(self.position,1)
        self.pos_text=QLabel('00:00:00');playrow.addWidget(self.pos_text)
        controls=QHBoxLayout();review.addLayout(controls)
        self.sty=QComboBox();self.sty.addItems(['白字黑边','半透明黑底','黄字强调']);controls.addWidget(self.sty)
        self.bilingual=QCheckBox('显示双语');controls.addWidget(self.bilingual);controls.addStretch()
        sizing=QHBoxLayout();review.addLayout(sizing)
        sizing.addWidget(QLabel('字号'));self.size=QSpinBox();self.size.setRange(2,7);self.size.setValue(4);sizing.addWidget(self.size)
        sizing.addWidget(QLabel('底部留白'));self.margin=QSpinBox();self.margin.setRange(9,30);self.margin.setValue(17);sizing.addWidget(self.margin);sizing.addStretch()
        for signal in (self.sty.currentIndexChanged,self.size.valueChanged,self.margin.valueChanged,self.bilingual.toggled):
            signal.connect(self.update_overlay)
        finish=card(root,'检查、翻译与导出','可直接修改表中的中文或译文，再导出字幕文件或视频。','03  /  编辑')
        edits=QHBoxLayout();finish.addLayout(edits)
        self.import_zh=button('导入中文 SRT',lambda:self.import_srt(False));edits.addWidget(self.import_zh)
        self.import_en=button('导入译文 SRT',lambda:self.import_srt(True));edits.addWidget(self.import_en)
        edits.addStretch()
        row_ops=QHBoxLayout();finish.addLayout(row_ops)
        self.add=button('＋ 加一条',self.add_row);row_ops.addWidget(self.add)
        self.delete=button('删除选中行',self.remove_selected);row_ops.addWidget(self.delete);row_ops.addStretch()
        translation=QHBoxLayout();finish.addLayout(translation)
        self.lang=QComboBox();self.lang.addItems(LANGUAGES);translation.addWidget(QLabel('译文语言'));translation.addWidget(self.lang)
        self.lang.setAccessibleName('译文语言')
        self.translate=button('双语翻译 · 潼币',self.translate_now,'Primary')
        self.translate.setToolTip('由 DeepSeek 翻译，先报价再确认')
        translation.addWidget(self.translate)
        translation.addStretch()
        self.table=QTableWidget(0,4);self.table.setMinimumHeight(220);self.table.setAlternatingRowColors(True);self.table.setShowGrid(False)
        self.table.setHorizontalHeaderLabels(['开始时间','结束时间','中文字幕','译文'])
        header=self.table.horizontalHeader()
        for i in range(4):header.setSectionResizeMode(i,QHeaderView.ResizeMode.ResizeToContents if i<2 else QHeaderView.ResizeMode.Stretch)
        self.table.cellDoubleClicked.connect(self.jump_to_row)
        self.table.cellChanged.connect(self.update_overlay)
        finish.addWidget(self.table)
        save=QHBoxLayout();finish.addLayout(save)
        save.addWidget(button('SRT 字幕',lambda:self.export('srt')))
        save.addWidget(button('ASS 字幕',lambda:self.export('ass')))
        self.video_out=button('导出字幕视频',lambda:self.export('mp4'),'Primary');save.addWidget(self.video_out)
        root.addStretch()
        self.scrub=QTimer(self);self.scrub.setSingleShot(True);self.scrub.setInterval(180);self.scrub.timeout.connect(self.load_frame)
        self.try_player()
        self.lock_controls(False)
        self.watch=QTimer(self);self.watch.setInterval(200);self.watch.timeout.connect(self.synchronize)
        if self.previous:
            d=self.previous;self.plan=d['plan'];self.base_rows=d['base'];self.indexes=d['indexes']
            self.path,self.duration,self.video=d['media']
            if self.path:self.set_media(self.path,self.duration,self.video)
            if self.plan.path==DEEPSEEK:self.set_rows(self.base_rows)
            self.synchronize()

    def try_player(self):
        try:
            from PySide6.QtMultimedia import QMediaPlayer, QAudioOutput, QVideoSink
            self.player=QMediaPlayer(self)
            self.audio=QAudioOutput(self)
            self.sink=QVideoSink(self)
            self.player.setAudioOutput(self.audio);self.player.setVideoSink(self.sink)
            self.player.positionChanged.connect(self.player_pos)
            self.player.playbackStateChanged.connect(lambda _:self.play.setText('暂停' if self.player.isPlaying() else '▶ 播放'))
            self.player.errorOccurred.connect(self.player_failed)
            self.sink.videoFrameChanged.connect(self.player_frame)
        except (ImportError, OSError, RuntimeError):
            self.player=None

    def player_failed(self,*_):
        self.play.setEnabled(False)
        if self.video: self.scrub.start()

    def player_pos(self,ms):
        if not self.position.isSliderDown():
            self.position.setValue(ms)

    def player_frame(self,frame):
        picture=frame.toImage()
        if not picture.isNull():
            self.screen.picture=picture
            self.screen.update()

    def toggle_play(self):
        if self.player:
            if self.player.isPlaying(): self.player.pause()
            else:self.player.play()

    def keyboard_seek(self):
        if not self.position.isSliderDown():self.seek_media()

    def seek_media(self):
        if self.player and self.path and self.play.isEnabled():
            self.player.setPosition(self.position.value())
        elif self.video:
            self.scrub.start()

    def preview(self,ms):
        self.pos_text.setText(clock_string(ms/1000).split(',')[0])
        self.update_overlay()
        if self.video and (not self.player or not self.play.isEnabled()):
            self.scrub.start()

    def load_frame(self):
        gen=self.generation;path=self.path;ms=self.position.value()
        if not path or not self.video:return
        def done(picture,err):
            if self.generation!=gen or self.position.value()!=ms or err:return
            if not picture.isNull():
                self.screen.picture=picture;self.screen.update()
        self.app.job(lambda:frame_at(path,min(ms/1000,max(0,self.duration-.1))),done,'view')

    def refresh_info(self):
        if not self.app.owner:
            self.wallet.setText('★ 使用潼币支付 · 登录后显示余额')
            return
        def got(data,err):
            if err:return
            if isinstance(data,dict):
                wallet=data.get('wallet') or data.get('credits') or data
                q=wallet.get('balance_quanta')
                amount=wallet.get('coin_balance')
                if q is not None:
                    amount=format_coin(q,wallet.get('units_per_coin') or '36000000000000')
                if amount is None and wallet.get('balance_cents') is not None:
                    amount=format_coin(wallet['balance_cents'],100)
                if amount is not None:self.set_wallet(amount)
        self.app.job(self.app.api.account,got,'view')

    def set_wallet(self,amount):
        self.wallet.setText(f'★ 使用潼币支付  ·  剩余 {amount} 潼币')

    def pick(self):
        chosen,_=QFileDialog.getOpenFileName(self,'选择视频或音频','','媒体 (*.mp4 *.m4v *.mov *.webm *.mkv *.avi *.wav *.mp3 *.m4a *.aac *.flac *.ogg);;所有文件 (*)')
        if not chosen:return
        self.generation+=1
        if self.player:self.player.stop()
        self.screen.picture=QImage();self.screen.update()
        self.path='';self.duration=0;self.video=False;self.play.setEnabled(False);self.position.setRange(0,0)
        self.lock_controls(True);self.status.setText('正在读取时长和音轨…')
        def done(info,err):
            if err:self.lock_controls(False);self.status.setText(str(err));return
            duration,video=info
            if not 0<duration<=MAX_DURATION:
                self.lock_controls(False);self.status.setText('文件时长无效或超过 60 分钟。');return
            self.set_media(chosen,duration,video)
            self.lock_controls(False)
            self.status.setText('已选择媒体。请选择本机或云端识别。')
        self.app.job(lambda:probe(chosen),done,'view')

    def set_media(self,path,duration,video):
        self.path=path;self.duration=duration;self.video=video
        self.file.setText(f'{Path(path).name}  ·  '+clock_string(duration).split(',')[0])
        self.position.setRange(0,round(duration*1000));self.position.setValue(0)
        if self.player:
            self.play.setEnabled(True)
            self.player.setSource(QUrl.fromLocalFile(path))
        if self.video:self.load_frame()
        self.video_out.setEnabled(not self.busy and self.video)

    def rows(self):
        result=[]
        for r in range(self.table.rowCount()):
            get=lambda c:self.table.item(r,c).text() if self.table.item(r,c) else ''
            try: a,b=read_clock(get(0)),read_clock(get(1))
            except ValueError: a=b=-1
            result.append((a,b,get(2),get(3)))
        return result

    def set_rows(self,rows):
        self.table.blockSignals(True)
        self.table.setRowCount(len(rows))
        for r,(a,b,c,d) in enumerate(rows):
            for i,t in enumerate((clock_string(a) if a>=0 else '',clock_string(b) if b>=0 else '',c,d)):
                self.table.setItem(r,i,QTableWidgetItem(t))
        self.table.blockSignals(False)
        self.update_overlay()

    def update_overlay(self,*_):
        at=self.position.value()/1000
        self.screen.text=''
        # During playback, use the already built ordered cue snapshot.
        sender=self.sender()
        if sender is not self.position or not hasattr(self,'preview_rows'):
            self.preview_rows=clean_cues(self.rows())
        for a,b,c,d in self.preview_rows:
            if a>at:break
            if at<b:
                self.screen.text=c+('\n'+d if self.bilingual.isChecked() and d else '')
                break
        self.screen.style=self.sty.currentIndex();self.screen.size=self.size.value();self.screen.bottom=self.margin.value()
        self.screen.update()

    def jump_to_row(self,r,c):
        if c>1:return
        try:a=read_clock(self.table.item(r,0).text())
        except (AttributeError,ValueError):return
        self.position.setValue(round(a*1000));self.seek_media()

    def add_row(self):
        a=min(self.position.value()/1000,MAX_DURATION-2)
        self.set_rows(self.rows()+[(a,a+2,'','')])
        self.table.setCurrentCell(self.table.rowCount()-1,2)
        self.table.editItem(self.table.currentItem())

    def remove_selected(self):
        for r in sorted({i.row() for i in self.table.selectedIndexes()},reverse=True):
            self.table.removeRow(r)
        self.update_overlay()

    def import_srt(self,translated):
        f,_=QFileDialog.getOpenFileName(self,'导入字幕','','SRT (*.srt)')
        if not f:return
        try:
            if Path(f).stat().st_size>12*1024*1024:raise ValueError()
            rows=parse_srt(Path(f).read_text(encoding='utf-8-sig'))
        except (OSError,ValueError):
            self.status.setText('请使用不超过 12 MB 的 UTF-8 SRT。');return
        if not rows:
            self.status.setText('没有识别到可导入的字幕。');return
        if translated:
            zh=self.rows()
            if not zh:
                self.status.setText('请先导入或生成中文字幕。');return
            by_time={(round(a,3),round(b,3)):text for a,b,text,_ in rows}
            if not any((round(a,3),round(b,3)) in by_time for a,b,_,_ in zh):
                self.status.setText('译文与中文字幕没有匹配的时间轴。');return
            rows=[(a,b,c,by_time.get((round(a,3),round(b,3)),d)) for a,b,c,d in zh]
        self.set_rows(rows)
        if translated:self.bilingual.setChecked(True)
        self.status.setText(f'已载入 {len(rows)} 条字幕。')

    def render_result(self,results):
        if self.plan.path==DEEPSEEK:
            base=list(self.base_rows)
            trans=[t for d in results for t in d['translations']]
            for idx,t in zip(self.indexes,trans):
                a,b,c,_=base[idx];base[idx]=(a,b,c,t)
            self.set_rows(base)
            self.bilingual.setChecked(True)
        else:
            offset=0; rows=[]
            for i,d in enumerate(results):
                for cue in d['cues']:
                    start=float(cue['start'])+offset;end=float(cue['end'])+offset
                    if start<end and cue['text']:
                        rows.append((start,end,str(cue['text']),''))
                offset+=len(self.plan.parts[i]['body'])/(RATE*2)
            self.set_rows(rows)

    def lock_controls(self,on):
        self.busy=on
        for w in (self.choose,self.recognize,self.translate,self.import_zh,self.import_en,self.add,self.delete,self.table,self.lang,self.mode,self.retry):
            w.setEnabled(not on)
        if not on:self.recognize.setEnabled(bool(self.path))
        self.video_out.setEnabled(not on and self.video)

    def recognize_now(self):
        if self.busy or not self.path:return
        cloud=self.mode.currentIndex()==1
        if self.plan:
            self.status.setText('之前的云端任务尚未确认，请先重试原任务。');return
        if cloud and not self.app.owner:
            self.app.sign_in_dialog();return
        path=self.path
        self.lock_controls(True);self.status.setText('正在本机提取音频…')
        def prep():
            pcm=media_pcm(path)
            segments=pcm_parts(pcm)
            if cloud:return [({'counts':[len(p)]},p) for p in segments]
            try:from voice_local import recognize_pcm
            except ImportError:raise ServiceError('此安装包未包含本机识别模型。') from None
            result=[]; offset=0
            for segment in segments:
                try: _,cues=recognize_pcm(segment)
                except Exception as e:raise ServiceError(str(e)[:220] or '本机语音识别失败。') from None
                for c in cues:
                    result.append((c['start']+offset,c['end']+offset,c['text'],''))
                offset+=len(segment)/(RATE*2)
            return result
        def done(result,err):
            if err:self.lock_controls(False);self.status.setText(str(err));return
            if cloud:self.start_quote(CloudPlan(self.app.api,BAIDU,result),'仅发送提取的普通话音频，不上传视频画面。')
            else:
                self.lock_controls(False);self.set_rows(result)
                self.status.setText(f'本机识别完成，共 {len(result)} 条字幕，没有扣除潼币。' if result else '没有识别到普通话，没有扣除潼币。')
        self.app.job(prep,done,'view')

    def translate_now(self):
        if self.busy:return
        if self.plan:
            self.status.setText('之前的云端任务尚未确认，请先重试原任务。');return
        if not self.app.owner:
            self.app.sign_in_dialog();return
        rows=self.rows()
        try: parts,indexes=translation_parts(rows,LANGUAGES[self.lang.currentText()])
        except ServiceError as e:self.status.setText(str(e));return
        self.base_rows,self.indexes=rows,indexes
        self.start_quote(CloudPlan(self.app.api,DEEPSEEK,parts),'仅发送字幕文字，不发送视频、录音或时间轴。')

    def start_quote(self,plan,disclosure):
        self.lock_controls(True);self.status.setText('正在请求报价，尚未上传音频或字幕…')
        def got(total,err):
            if err:self.lock_controls(False);self.status.setText(str(err));return
            detail=f'本次最多扣除 {total} 潼币。\n{disclosure}'
            if QMessageBox.question(self,'确认使用潼币',detail)!=QMessageBox.StandardButton.Yes:
                self.lock_controls(False);self.status.setText('已取消，没有上传内容或扣币。');return
            self.plan=plan
            self.run_plan()
        self.app.job(plan.quotes,got,'view')

    def run_plan(self):
        if not self.plan:return
        d=getattr(self.app,'_native_subtitle_request',None)
        if not d or d['plan'] is not self.plan:
            d={'plan':self.plan,'account_key':self.account_key,
               'base':getattr(self,'base_rows',[]),'indexes':getattr(self,'indexes',[]),
               'media':(self.path,self.duration,self.video),'running':False,'error':None}
            self.app._native_subtitle_request=d
        if d['running']:return
        d['running']=True;d['error']=None
        self.lock_controls(True);self.retry.hide();self.status.setText('正在等待云端结果…')
        self.watch.start()
        # Bind jobs to the session, not the page. Changing pages does not lose
        # the request ID, even if a network timeout left settlement uncertain.
        app=self.app;epoch=self.session
        def work():
            try:d['plan'].run(lambda:getattr(app,'session',None)==epoch)
            except ServiceError as e:d['error']=e
            except Exception:d['error']=ServiceError('暂时无法确认费用结果。',503)
            finally:d['running']=False
        def callback(_data,err):
            if err:d['error']=err;d['running']=False
        app.job(work,callback,'session')
        self.synchronize()

    def synchronize(self):
        plan=self.plan
        d=getattr(self.app,'_native_subtitle_request',None)
        if not plan or not d or d['plan'] is not plan or d['account_key']!=self.account_key:
            self.watch.stop();return
        if d['running']:
            self.lock_controls(True);self.status.setText('正在等待原云端任务结果…')
            if not self.watch.isActive():self.watch.start()
            return
        self.watch.stop()
        self.lock_controls(False)
        if plan.done:self.render_result(plan.done)
        if plan.balance is not None:
            self.set_wallet(format_coin(plan.balance,plan.units))
        charged=format_coin(plan.charged,plan.units)
        err=d['error']
        self.retry.hide()
        if err:
            msg=str(err)
            ambiguous=getattr(err,'status',0) in (0,409,503) and not ('报价已失效' in msg or '已关闭' in msg)
            if ambiguous:self.retry.show()
            else:
                self.plan=None
                self.app._native_subtitle_request=None
            suffix=f'已完成 {len(plan.done)}/{len(plan.parts)} 段，已确认扣除 {charged} 潼币。'
            self.status.setText(msg+' '+suffix+(' 请点「重试原任务」，不会新建扣费请求。' if ambiguous else ''))
        else:
            self.plan=None
            self.app._native_subtitle_request=None
            self.status.setText(f'已完成。本次扣除 {charged} 潼币。' if plan.balance is None
                                else f'已完成。本次扣除 {charged} 潼币，剩余 {format_coin(plan.balance,plan.units)} 潼币。')

    def export(self,kind):
        valid=clean_cues(self.rows())
        if not valid:self.status.setText('请先生成或导入有效字幕。');return
        if kind=='mp4' and not self.video:return
        default=Path(self.path).stem if self.path else '字幕'
        dest,_=QFileDialog.getSaveFileName(self,'导出',default+'.'+kind,kind.upper()+f' (*.{kind})')
        if not dest:return
        if self.path and Path(dest).resolve()==Path(self.path).resolve():
            self.status.setText('请选择与原始文件不同的导出路径。');return
        ass=make_ass(valid,self.bilingual.isChecked(),self.sty.currentIndex(),self.size.value(),self.margin.value())
        if kind in ('srt','ass'):
            try:Path(dest).write_text(make_srt(valid,self.bilingual.isChecked()) if kind=='srt' else ass,encoding='utf-8-sig')
            except OSError:self.status.setText('无法写入字幕文件。');return
            self.status.setText('已导出字幕。');return
        path=self.path
        self.lock_controls(True);self.status.setText('正在本机生成带字幕的视频，原视频不会修改。')
        def done(_,err):
            self.lock_controls(False);self.status.setText(str(err) if err else '已导出带字幕视频。')
        self.app.job(lambda:burn_video(path,dest,ass),done,'view')
