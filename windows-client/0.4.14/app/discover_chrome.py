"""Shared native layout and lightweight preview chrome for Discover tools."""
from PySide6.QtCore import QRectF, Qt
from PySide6.QtGui import QColor, QPainterPath, QPen
from PySide6.QtWidgets import QFrame, QGridLayout, QScrollArea, QVBoxLayout, QWidget

from native_ui import wrap


def workspace(layout):
    scroll = QScrollArea()
    scroll.setWidgetResizable(True)
    scroll.setFrameShape(QFrame.Shape.NoFrame)
    scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAsNeeded)
    body = QWidget()
    body.setObjectName('Canvas')
    scroll.setWidget(body)
    layout.addWidget(scroll, 1)
    column = QVBoxLayout(body)
    column.setContentsMargins(0, 0, 8, 8)
    column.setSpacing(12)
    return column


def card(parent, title='', detail='', step=''):
    frame = QFrame()
    frame.setObjectName('ToolCard')
    layout = QVBoxLayout(frame)
    layout.setContentsMargins(14, 12, 14, 14)
    layout.setSpacing(9)
    if step:
        layout.addWidget(wrap(step, 'ToolEyebrow'))
    if title:
        layout.addWidget(wrap(title, 'ToolTitle'))
    if detail:
        layout.addWidget(wrap(detail, 'Muted'))
    parent.addWidget(frame)
    return layout


class Columns(QWidget):
    """Use two cards side by side only when the workspace has room."""
    def __init__(self):
        super().__init__()
        self.grid = QGridLayout(self)
        self.grid.setContentsMargins(0, 0, 0, 0)
        self.grid.setHorizontalSpacing(12)
        self.grid.setVerticalSpacing(12)
        self.left, self.right = QWidget(), QWidget()
        self.layouts = (QVBoxLayout(self.left), QVBoxLayout(self.right))
        for col in self.layouts:
            col.setContentsMargins(0,0,0,0)
            col.setSpacing(0)
        self.wide = None
        self.arrange(False)

    def arrange(self, wide):
        if wide == self.wide:
            return
        self.wide = wide
        self.grid.removeWidget(self.left);self.grid.removeWidget(self.right)
        self.grid.addWidget(self.left,0,0,Qt.AlignmentFlag.AlignTop)
        self.grid.addWidget(self.right,0 if wide else 1,1 if wide else 0,Qt.AlignmentFlag.AlignTop)
        self.grid.setColumnStretch(0,5 if wide else 1)
        self.grid.setColumnStretch(1,4 if wide else 0)

    def resizeEvent(self,event):
        self.arrange(event.size().width() >= 720)
        super().resizeEvent(event)


def columns(layout):
    widget=Columns()
    layout.addWidget(widget)
    return widget.layouts


def is_dark(widget):
    dark = widget.window().property('tongDark')
    return bool(dark) if dark is not None else widget.palette().window().color().lightness() < 128

def empty_preview(p, widget, title, detail, kind='image', media=False):
    """Shared clean empty preview. It can be used before a widget resolves a palette."""
    dark = is_dark(widget)
    if media:
        surface, border, chip, accent, title_ink, desc = ('#241c34', '#534368', '#3b2f53', '#d6bfff', '#f5ebff', '#c6b6d9')
    elif dark:
        surface, border, chip, accent, title_ink, desc = ('#292137', '#57466d', '#3d3056', '#dac8fc', '#efe4fd', '#c3b4d6')
    else:
        surface, border, chip, accent, title_ink, desc = ('#f8f4fe', '#dacdec', '#ede2fb', '#6845a3', '#2a203b', '#6c5f80')
    area = QRectF(widget.rect()).adjusted(1, 1, -1, -1)
    p.setPen(QPen(QColor(border), 1, Qt.PenStyle.DashLine))
    p.setBrush(QColor(surface))
    p.drawRoundedRect(area, 12, 12)
    center = area.center()
    x, y = center.x(), center.y()-24
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(QColor(chip))
    p.drawRoundedRect(QRectF(x-20,y-27,40,40), 12, 12)
    p.setBrush(Qt.BrushStyle.NoBrush)
    p.setPen(QPen(QColor(accent), 1.8, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
    if kind == 'play':
        path = QPainterPath()
        path.moveTo(x-4,y-15);path.lineTo(x+8,y-7);path.lineTo(x-4,y+1);path.closeSubpath()
        p.drawPath(path)
    elif kind == 'document':
        p.drawRoundedRect(QRectF(x-7,y-17,14,20),2,2)
        for xx,yy in [(-3,-12),(-3,-7),(-3,-2)]:
            p.drawLine(QRectF(x+xx,y+yy,6,0).topLeft(), QRectF(x+xx,y+yy,6,0).topRight())
    else:
        p.drawRoundedRect(QRectF(x-10,y-15,20,16),3,3)
        p.drawEllipse(QRectF(x+2,y-12,3,3))
        path = QPainterPath();path.moveTo(x-9,y-1);path.lineTo(x-3,y-8);path.lineTo(x+1,y-4)
        path.lineTo(x+5,y-7);path.lineTo(x+9,y-2);p.drawPath(path)
    text_space = area.adjusted(9,0,-9,0)
    font = widget.font();font.setBold(True);p.setFont(font);p.setPen(QColor(title_ink))
    p.drawText(QRectF(text_space.x(),y+21,text_space.width(),23),Qt.AlignmentFlag.AlignCenter,
               p.fontMetrics().elidedText(title,Qt.TextElideMode.ElideRight,int(text_space.width())))
    font.setBold(False);p.setFont(font);p.setPen(QColor(desc))
    p.drawText(QRectF(text_space.x(),y+45,text_space.width(),20),Qt.AlignmentFlag.AlignCenter,
               p.fontMetrics().elidedText(detail,Qt.TextElideMode.ElideRight,int(text_space.width())))
