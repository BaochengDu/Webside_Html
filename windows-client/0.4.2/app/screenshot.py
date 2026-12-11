"""Explicit, local-only region capture. The selection is never sent automatically."""
from PySide6.QtCore import QPoint, QRect, Qt, QTimer
from PySide6.QtGui import QColor, QCursor, QPainter, QPen
from PySide6.QtWidgets import QApplication, QWidget

class Region(QWidget):
    def __init__(self, screen, pixmap, finish):
        super().__init__(None,Qt.WindowType.Tool|Qt.WindowType.FramelessWindowHint|Qt.WindowType.WindowStaysOnTopHint)
        self.pixmap=pixmap;self.finish=finish;self.a=self.b=None;self.complete=False
        self.setGeometry(screen.geometry());self.setCursor(Qt.CursorShape.CrossCursor)
        self.setFocusPolicy(Qt.FocusPolicy.StrongFocus)

    def rect_selection(self):
        return QRect(self.a,self.b).normalized().intersected(self.rect()) if self.a is not None and self.b is not None else QRect()

    def paintEvent(self,event):
        p=QPainter(self);p.drawPixmap(self.rect(),self.pixmap);p.fillRect(self.rect(),QColor(20,15,35,143))
        rect=self.rect_selection()
        if rect.isValid():
            dpr=self.pixmap.devicePixelRatio()
            src=QRect(round(rect.x()*dpr),round(rect.y()*dpr),round(rect.width()*dpr),round(rect.height()*dpr))
            p.drawPixmap(rect,self.pixmap,src)
            p.setPen(QPen(QColor('#ffd971'),2));p.drawRect(rect)
        p.setPen(QColor('white'));p.drawText(18,26,'拖动选择截图区域 · Esc 取消')
        p.end()

    def mousePressEvent(self,e):
        if e.button()==Qt.MouseButton.LeftButton:self.a=e.position().toPoint();self.b=self.a;self.update()
        elif e.button()==Qt.MouseButton.RightButton:self.close()

    def mouseMoveEvent(self,e):
        if self.a is not None:self.b=e.position().toPoint();self.update()

    def mouseReleaseEvent(self,e):
        if e.button()!=Qt.MouseButton.LeftButton or self.a is None:return
        self.b=e.position().toPoint();rect=self.rect_selection()
        if rect.width()<8 or rect.height()<8:self.a=self.b=None;self.update();return
        f=self.pixmap.devicePixelRatio()
        raw=self.pixmap.copy(QRect(round(rect.x()*f),round(rect.y()*f),round(rect.width()*f),round(rect.height()*f))).toImage()
        self.complete=True;self.close();self.finish(raw)

    def keyPressEvent(self,e):
        if e.key()==Qt.Key.Key_Escape:self.close()
        else:super().keyPressEvent(e)

    def closeEvent(self,e):
        if not self.complete:self.complete=True;self.finish(None)
        super().closeEvent(e)

def capture_region(app, callback):
    if getattr(app,'region_overlay',None):return
    screen=QApplication.screenAt(QCursor.pos()) or app.screen()
    if screen is None:callback(None);return
    app.region_overlay=True;app.hide()
    def finish(image):
        if image is not None and not image.isNull():
            QApplication.clipboard().setImage(image)
        app.region_overlay=None;app.show();app.activateWindow();QTimer.singleShot(0,lambda:callback(image))
    def grab():
        pic=screen.grabWindow(0)
        if pic.isNull():finish(None);return
        overlay=Region(screen,pic,finish);app.region_overlay=overlay
        overlay.show();overlay.raise_();overlay.activateWindow();overlay.setFocus()
    QTimer.singleShot(210,grab)
