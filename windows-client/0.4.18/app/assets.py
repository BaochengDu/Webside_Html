import re
from PySide6.QtCore import Qt, QPointF, QRectF
from PySide6.QtGui import QColor, QIcon, QPainter, QPainterPath, QPen, QPixmap

# Original vector pictograms drawn by Qt. No embedded browser or HTML rendering.
DRAW = {
'eye_open':'M2 12 C8 4 16 4 22 12 C16 20 8 20 2 12 Z M12 9 C16 9 16 15 12 15 C8 15 8 9 12 9 Z',
'eye_closed':'M3 10 C8 16 16 16 21 10 M6 14 L4 17 M12 15 V19 M18 14 L20 17',

'chat': 'M5 5 H19 L22 8 V15 L19 18 H11 L5 22 V18 L2 15 V8 Z M7 10 H17 M7 14 H14',
'people':'M12 9 C12 12 7 12 7 9 C7 6 12 6 12 9 Z M3 20 V17 C3 13 16 13 16 17 V20 Z M16 8 H22 M16 12 H22 M19 16 H22',
'discover':'M22 12 C22 18 18 22 12 22 C6 22 2 18 2 12 C2 6 6 2 12 2 C18 2 22 6 22 12 Z M16 8 L14 14 L8 16 L10 10 Z',
'gear':'M10 2 H14 L15 5 L18 6 L21 5 L23 9 L21 12 L21 14 L23 16 L20 20 L17 19 L15 20 L14 23 H10 L9 20 L6 19 L3 20 L1 16 L3 14 V11 L1 9 L3 5 L6 6 L9 5 Z M16 12 C16 18 8 18 8 12 C8 6 16 6 16 12 Z',
'info':'M22 12 C22 17.5 17.5 22 12 22 C6.5 22 2 17.5 2 12 C2 6.5 6.5 2 12 2 C17.5 2 22 6.5 22 12 Z M12 7 H12.1 M12 11 V17',
'flower':'M12 8 C5 4 11 -1 14 3 L14 8 C22 3 24 11 17 12 C23 17 17 22 13 17 C10 24 3 21 7 14 C0 14 0 6 7 8 L9 10 M16 12 C16 17 8 17 8 12 C8 7 16 7 16 12 Z',
'image':'M2 4 H22 V20 H2 Z M3 17 L9 11 L13 16 L16 13 L21 18 M18 8 H18.1',
'pdf':'M5 2 H14 L20 8 V22 H5 Z M14 2 V8 H20 M8 12 H17 M8 16 H16',
'scan':'M2 8 V2 H8 M16 2 H22 V8 M22 16 V22 H16 M8 22 H2 V16 M6 7 H18 V17 H6 Z M8 12 H16',
'caption':'M2 5 H22 V17 H12 L7 21 V17 H2 Z M6 10 H10 M13 10 H18 M6 13 H18',
'game':'M7 7 H17 C21 7 23 14 22 17 C21 21 17 16 16 16 H8 C6 16 4 21 2 17 C1 14 3 7 7 7 Z M7 10 V15 M4.5 12.5 H9.5 M15 11 H15.1 M18 14 H18.1',
'mic':'M12 2 C8 2 8 5 8 7 V11 C8 16 16 16 16 11 V7 C16 4 16 2 12 2 Z M5 10 V12 C5 21 19 21 19 12 V10 M12 19 V23 M8 23 H16',
'transfer':'M3 8 H21 M16 3 L21 8 L16 13 M21 16 H3 M8 11 L3 16 L8 21',
'send':'M2 10 L22 2 L14 22 L10 14 Z M10 14 L22 2',
'travel_share':'M9 11 L16 7 M9 13 L16 17 M9 12 C9 16 3 16 3 12 C3 8 9 8 9 12 Z M21 6 C21 10 15 10 15 6 C15 2 21 2 21 6 Z M21 18 C21 22 15 22 15 18 C15 14 21 14 21 18 Z',
'invite_code':'M3 3 H10 V10 H3 Z M14 3 H21 V10 H14 Z M3 14 H10 V21 H3 Z M15 14 H21 V21 H15 Z',
'web_link':'M9 16 L7 18 C4 21 1 16 4 13 L8 9 C10 7 13 7 15 9 M15 8 L17 6 C20 3 23 8 20 11 L16 15 C14 17 11 17 9 15 M8 16 L16 8',

}
def icon(name, size=28, color='#6244a7'):
    art=QPixmap(size*2,size*2); art.fill(Qt.GlobalColor.transparent)
    p=QPainter(art); p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.scale(size*2/26,size*2/26); p.translate(1,1)
    pen=QPen(QColor(color),1.7,Qt.PenStyle.SolidLine,Qt.PenCapStyle.RoundCap,Qt.PenJoinStyle.RoundJoin)
    p.setPen(pen); path=QPainterPath()
    words=iter(re.findall(r"[MLCHVZ]|-?[0-9]+(?:\.[0-9]+)?",DRAW[name]))
    for c in words:
        def take(): return float(next(words))
        if c=='M': path.moveTo(take(),take())
        elif c=='L': path.lineTo(take(),take())
        elif c=='C': path.cubicTo(*[take() for _ in range(6)])
        elif c=='H': path.lineTo(take(),path.currentPosition().y())
        elif c=='V': path.lineTo(path.currentPosition().x(),take())
        elif c=='Z': path.closeSubpath()
    p.drawPath(path);p.end();art.setDevicePixelRatio(2);return QIcon(art)


def brand_icon():
    from PySide6.QtCore import QPointF
    pmap=QPixmap(128,128);pmap.fill(Qt.GlobalColor.transparent)
    painter=QPainter(pmap);painter.setRenderHint(QPainter.RenderHint.Antialiasing);painter.setPen(Qt.PenStyle.NoPen)
    painter.setBrush(QColor('#ffe58c'));painter.drawRoundedRect(QRectF(6,6,116,116),27,27)
    shape=QPainterPath(QPointF(64,22));shape.cubicTo(70,49,78,57,106,64);shape.cubicTo(78,70,70,78,64,106);shape.cubicTo(57,78,50,70,22,64);shape.cubicTo(50,57,57,50,64,22)
    painter.setBrush(QColor('#342450'));painter.drawPath(shape);painter.end();return QIcon(pmap)
