"""Qt square avatar crop. Cropping stays in memory until user confirms."""
from native_ui import *
from PySide6.QtCore import QPointF, QRectF
from PySide6.QtGui import QCursor, QPen
from dialog_chrome import Dialog as QDialog

class CropView(QWidget):
    def __init__(self, im):
        super().__init__();self.original=im;self.setMinimumSize(360,360)
        self.zoom=1.0;self.offset=QPointF();self.last=None
        self.image=QPixmap.fromImage(im.scaled(1300,1300,Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation))
        self.setCursor(Qt.CursorShape.OpenHandCursor)

    def square(self):
        edge=min(self.width(),self.height())-42
        return QRectF((self.width()-edge)/2,(self.height()-edge)/2,edge,edge)

    def picture(self):
        sq=self.square();im=self.original
        scale=sq.width()/min(im.width(),im.height())*self.zoom
        w,h=im.width()*scale,im.height()*scale
        x=max(-(.5*(w-sq.width())),min(.5*(w-sq.width()),self.offset.x()))
        y=max(-(.5*(h-sq.height())),min(.5*(h-sq.height()),self.offset.y()))
        self.offset=QPointF(x,y)
        return QRectF(sq.center().x()-w/2+x,sq.center().y()-h/2+y,w,h),scale

    def set_zoom(self,value):
        before=self.zoom;self.zoom=value/100;self.offset*=self.zoom/before;self.update()

    def mousePressEvent(self,event):
        if event.button()==Qt.MouseButton.LeftButton:
            self.last=event.position();self.setCursor(Qt.CursorShape.ClosedHandCursor);event.accept()

    def mouseMoveEvent(self,event):
        if self.last is not None:
            current=event.position();self.offset+=current-self.last;self.last=current;self.update()

    def mouseReleaseEvent(self,event):
        self.last=None;self.setCursor(Qt.CursorShape.OpenHandCursor)

    def paintEvent(self,event):
        p=QPainter(self);p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform);p.fillRect(self.rect(),QColor('#221b33'))
        pic,_=self.picture();p.drawPixmap(pic,self.image,QRectF(self.image.rect()))
        sq=self.square()
        outside=QPainterPath();outside.addRect(QRectF(self.rect()));outside.addRect(sq)
        p.fillPath(outside,QColor(20,15,33,165));p.setPen(QPen(QColor('#ffe58c'),2));p.drawRoundedRect(sq,5,5)
        p.setPen(QPen(QColor(255,255,255,85),1))
        for i in (1,2):
            y=sq.top()+sq.height()*i/3;x=sq.left()+sq.width()*i/3
            p.drawLine(QPointF(sq.left(),y),QPointF(sq.right(),y));p.drawLine(QPointF(x,sq.top()),QPointF(x,sq.bottom()))

    def selected(self):
        sq=self.square();pic,sc=self.picture();edge=max(1,min(self.original.width(),self.original.height(),round(sq.width()/sc)))
        x=max(0,min(self.original.width()-edge,round((sq.x()-pic.x())/sc)))
        y=max(0,min(self.original.height()-edge,round((sq.y()-pic.y())/sc)))
        return self.original.copy(x,y,edge,edge)

def crop_avatar(owner,path):
    p=Path(path)
    if p.stat().st_size>15*1024*1024:raise ValueError('请选择 15 MB 内的照片。')
    rd=QImageReader(str(p));rd.setAutoTransform(True);size=rd.size()
    if not size.isValid() or size.width()*size.height()>45_000_000:raise ValueError('照片格式不支持或尺寸过大。')
    im=rd.read()
    if im.isNull():raise ValueError('无法打开照片。')
    dlg=QDialog(owner);dlg.setWindowTitle('裁剪头像');dlg.resize(510,550)
    l=QVBoxLayout(dlg);l.addWidget(wrap('拖动图片选择头像区域，滑动下方缩放。只有确认后才会上传。'))
    view=CropView(im);l.addWidget(view,1)
    row=QHBoxLayout();row.addWidget(wrap('缩放'))
    slider=QSlider(Qt.Orientation.Horizontal);slider.setRange(100,450);slider.setValue(100);slider.setAccessibleName('头像缩放');slider.valueChanged.connect(view.set_zoom);row.addWidget(slider,1)
    def reset():
        slider.setValue(100);view.offset=QPointF();view.update()
    row.addWidget(button('重置',reset));l.addLayout(row)
    footer=QHBoxLayout();footer.addStretch();footer.addWidget(button('取消',dlg.reject));footer.addWidget(button('确认上传',dlg.accept,'Primary'));l.addLayout(footer)
    return jpeg_image(view.selected(),True) if dlg.exec()==QDialog.DialogCode.Accepted else None
