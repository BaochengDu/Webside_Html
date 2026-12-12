import base64, ctypes, io, os, re, tempfile, uuid, wave
from datetime import datetime
from pathlib import Path
from PySide6.QtCore import QObject, QRunnable, QThreadPool, Signal, Slot, QSize, QTimer, Qt, QByteArray, QBuffer, QIODevice
from PySide6.QtGui import QPixmap, QIcon, QImageReader, QImage, QColor, QPainter, QPainterPath
from PySide6.QtWidgets import *
from dialog_chrome import Dialog as QDialog, InputDialog as QInputDialog, MessageBox as QMessageBox
from assets import icon
from service import ServiceError

def uid(): return str(uuid.uuid4())
def handle(x): return bool(re.fullmatch(r'[a-z0-9_]{3,32}',x or ''))
def name(x): return str(x.get('nickname') or x.get('username') or '')
def wrap(text, obj=''):
    w=QLabel(str(text));w.setTextFormat(Qt.TextFormat.PlainText);w.setWordWrap(True)
    if obj:w.setObjectName(obj)
    return w

def stamp(s):
    try:return datetime.fromisoformat(s.replace('Z','+00:00')).astimezone().strftime('%m/%d %H:%M')
    except (AttributeError, ValueError):return ''

def fmt64(d): return base64.urlsafe_b64encode(d).decode().rstrip('=')
def un64(d): return base64.urlsafe_b64decode(d+'='*(-len(d)%4))

class Results(QObject):
    done=Signal(object,object)

class Job(QRunnable):
    def __init__(self, fn, cb):
        super().__init__();self.fn=fn;self.signals=Results();self.signals.done.connect(cb)
    @Slot()
    def run(self):
        try:self.signals.done.emit(self.fn(),None)
        except ServiceError as e:self.signals.done.emit(None,e)
        except Exception:self.signals.done.emit(None,ServiceError('操作失败，请稍后再试。'))

def panel(name='', direction=QVBoxLayout):
    w=QWidget();w.setObjectName(name);layout=direction(w);return w,layout

def button(text,callback,kind='', pict=None):
    b=QPushButton(text);b.setCursor(Qt.CursorShape.PointingHandCursor);b.clicked.connect(lambda _checked=False:callback())
    if kind:b.setObjectName(kind)
    if pict:b.setIcon(icon(pict));b.setIconSize(QSize(28,28))
    return b

def cropped(raw,n=44):
    original=QPixmap()
    if not original.loadFromData(raw):return QIcon()
    square=original.scaled(n*2,n*2,Qt.AspectRatioMode.KeepAspectRatioByExpanding,Qt.TransformationMode.SmoothTransformation)
    target=QPixmap(n*2,n*2);target.fill(Qt.GlobalColor.transparent)
    p=QPainter(target);p.setRenderHint(QPainter.RenderHint.Antialiasing)
    path=QPainterPath();path.addRoundedRect(0,0,n*2,n*2,18,18);p.setClipPath(path)
    p.drawPixmap((n*2-square.width())//2,(n*2-square.height())//2,square);p.end()
    target.setDevicePixelRatio(2);return QIcon(target)

def input_text(parent,title,label,initial=''):
    value,ok=QInputDialog.getText(parent,title,label,text=initial)
    return value.strip() if ok else ''

def jpg(path,square=False):
    if Path(path).stat().st_size > 15*1024*1024:raise ValueError('请选择 15 MB 内的照片。')
    reader=QImageReader(path);reader.setAutoTransform(True)
    size=reader.size()
    if not size.isValid() or size.width()*size.height()>45_000_000:raise ValueError('无法读取照片或尺寸过大。')
    im=reader.read()
    if im.isNull():raise ValueError('无法打开照片。')
    return jpeg_image(im,square)

def jpeg_image(im,square=False):
    if im.isNull():raise ValueError('无法打开图片。')
    im=im.convertToFormat(QImage.Format.Format_RGB888)
    if square:
        side=min(im.width(),im.height());im=im.copy((im.width()-side)//2,(im.height()-side)//2,side,side)
    for side,q in ([(512,83),(384,76)] if square else [(1600,83),(1280,74),(960,65),(720,60)]):
        pic=im.scaled(side,side,Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
        buf=QBuffer();buf.open(QIODevice.OpenModeFlag.WriteOnly);pic.save(buf,'JPEG',q)
        raw=bytes(buf.data())
        if 64 < len(raw) <= (200000 if square else 1048576):return raw
    raise ValueError('照片太大。')

def preview(parent, raw, action=None):
    original=QPixmap()
    if not original.loadFromData(raw):return False
    d=QDialog(parent);d.setWindowTitle(action or '照片');d.resize(720,585)
    vl=QVBoxLayout(d);scroll=QScrollArea();scroll.setWidgetResizable(False);scroll.setAlignment(Qt.AlignmentFlag.AlignCenter)
    label=QLabel();scroll.setWidget(label);vl.addWidget(scroll,1)
    def zoom(big):
        pix=original if big else original.scaled(660,460,Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
        label.setPixmap(pix);label.resize(pix.size())
    zoom(False)
    row=QHBoxLayout();vl.addLayout(row);b=button('原图',lambda:selftoggle(), 'Action');row.addWidget(b)
    def selftoggle():
        big=b.text()=='原图';zoom(big);b.setText('缩小' if big else '原图')
    row.addStretch();row.addWidget(button('取消' if action else '关闭',d.reject))
    if action:row.addWidget(button('确定',d.accept,'Primary'))
    return d.exec()==QDialog.DialogCode.Accepted

class Audio:
    def __init__(self):
        self.opened=False
    def cmd(self,text):
        result=ctypes.WinDLL('winmm').mciSendStringW(text,None,0,None)
        if result:raise OSError('录音设备不可用')
    def start(self):
        if os.name!='nt':raise OSError('需要 Windows 麦克风')
        self.cmd('open new type waveaudio alias tongchat_microphone')
        self.opened=True
        try:
            self.cmd('set tongchat_microphone time format milliseconds')
            self.cmd('set tongchat_microphone channels 1 bitspersample 16 samplespersec 16000 bytespersec 32000 alignment 2')
            self.cmd('record tongchat_microphone')
        except OSError:self.close();raise
    def close(self):
        if self.opened:
            self.opened=False
            try:self.cmd('close tongchat_microphone')
            except OSError:pass
    def stop(self):
        try:
            with tempfile.TemporaryDirectory() as d:
                path=Path(d)/'voice.wav'
                self.cmd('stop tongchat_microphone');self.cmd(f'save tongchat_microphone "{path}"')
                with wave.open(io.BytesIO(path.read_bytes())) as w:
                    if (w.getnchannels(),w.getsampwidth(),w.getframerate())!=(1,2,16000):raise OSError('不支持当前录音格式')
                    return w.readframes(480000)
        finally:self.close()

class Drag(QWidget):
    def __init__(self,window):
        super().__init__(); self.window=window;self.setFixedHeight(34);self.setObjectName('Chrome')
    def mousePressEvent(self,e):
        if e.button()==Qt.MouseButton.LeftButton and self.window.windowHandle():
            self.window.windowHandle().startSystemMove()
    def mouseDoubleClickEvent(self,e):
        if e.button()==Qt.MouseButton.LeftButton:self.window.maximize()

class Composer(QTextEdit):
    send=Signal()
    def keyPressEvent(self,e):
        if e.key() in (Qt.Key.Key_Return, Qt.Key.Key_Enter) and e.modifiers()==Qt.KeyboardModifier.NoModifier:
            self.send.emit(); return
        super().keyPressEvent(e)
