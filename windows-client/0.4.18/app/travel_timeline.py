"""Native Qt travel timeline: adjacent segments form one continuous rail."""
from PySide6.QtCore import QPointF, QSize, Qt
from PySide6.QtGui import QColor, QPainter, QPainterPath, QPen, QPixmap
from PySide6.QtWidgets import QApplication, QHBoxLayout, QLabel, QMenu, QPushButton, QSizePolicy, QVBoxLayout, QWidget
from native_ui import wrap
from trip_store import TripError, map_url


def _colors(owner):
    dark = owner.window().property('tongDark')
    if dark is None:
        dark = QApplication.styleHints().colorScheme() == Qt.ColorScheme.Dark
    return (('#eadeff', '#c9a9fb', '#665381', '#201b2b', '#322746', '#40305d', '#785e9f') if dark
            else ('#38214f', '#7952b8', '#daccf0', '#fcfafe', '#f8f1fd', '#efe3fb', '#cfb4ef'))


class _Rail(QWidget):
    def __init__(self, owner, heading, first, last):
        super().__init__()
        self.owner, self.heading, self.first, self.last = owner, heading, first, last
        self.setObjectName('TravelTimelineRail')
        self.setFixedWidth(18)
        self.setSizePolicy(QSizePolicy.Policy.Fixed, QSizePolicy.Policy.Expanding)

    def paintEvent(self, event):
        _, dot, line, fill, *_ = _colors(self.owner)
        mid = QPointF(self.width() / 2, 10 + self.heading.fontMetrics().height() / 2)
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setPen(QPen(QColor(line), 2))
        if not self.first:
            p.drawLine(QPointF(mid.x(), 0), mid)
        p.drawLine(mid, QPointF(mid.x(), self.height() - (3 if self.last else 0)))
        p.setPen(QPen(QColor(dot), 2))
        p.setBrush(QColor(fill))
        p.drawEllipse(mid, 5, 5)
        p.end()


def _pin(color):
    pixmap = QPixmap(40, 40)
    pixmap.setDevicePixelRatio(2)
    pixmap.fill(Qt.GlobalColor.transparent)
    p = QPainter(pixmap)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.scale(20 / 24, 20 / 24)
    p.setPen(QPen(QColor(color), 1.9, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
    path = QPainterPath(QPointF(12, 22))
    path.cubicTo(9, 18, 4.5, 13, 4.5, 9.3)
    path.cubicTo(4.5, -.3, 19.5, -.3, 19.5, 9.3)
    path.cubicTo(19.5, 13, 15, 18, 12, 22)
    p.drawPath(path)
    p.drawEllipse(QPointF(12, 9.4), 2.6, 2.6)
    p.end()
    return pixmap


def _map_card(owner, place, provider, url):
    _, dot, _, _, background, hover, border = _colors(owner)
    card = QPushButton()
    card.setCursor(Qt.CursorShape.PointingHandCursor)
    card.setObjectName('TravelMapCard')
    card.setAccessibleName(place + ' · 打开' + provider)
    card.setStyleSheet(f"""
        QPushButton#TravelMapCard {{background:{background};border:1px solid {border};border-radius:10px;padding:0;}}
        QPushButton#TravelMapCard:hover, QPushButton#TravelMapCard:focus {{background:{hover};border-color:{dot};}}
        QPushButton#TravelMapCard:pressed {{border-width:2px;}}
    """)
    card.setMinimumHeight(49)
    card.setMaximumWidth(450)
    line = QHBoxLayout(card)
    line.setContentsMargins(8, 5, 11, 5)
    pin = QLabel()
    pin.setFixedSize(QSize(32, 32))
    pin.setAlignment(Qt.AlignmentFlag.AlignCenter)
    pin.setPixmap(_pin(dot))
    pin.setStyleSheet(f'background:{hover};border-radius:7px;')
    label = wrap('打开' + provider)
    label.setStyleSheet(f'color:{dot};font-weight:700;')
    arrow = QLabel('↗')
    arrow.setStyleSheet(f'color:{dot};font-size:16px;font-weight:700;')
    for w in (pin, label, arrow):
        w.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
    line.addWidget(pin)
    line.addWidget(label, 1)
    line.addWidget(arrow)
    card.clicked.connect(lambda: owner.map(url))
    return card


def add_timeline(owner, body, trip, events, *, can_edit=None):
    timeline = QWidget()
    timeline.setObjectName('TravelTimeline')
    list_layout = QVBoxLayout(timeline)
    list_layout.setContentsMargins(4, 0, 4, 0)
    list_layout.setSpacing(0)
    title_color, *_ = _colors(owner)
    editable = trip['role'] != 'viewer' if can_edit is None else can_edit
    for index, event in enumerate(events):
        row = QWidget()
        row.setObjectName('TravelTimelineRow')
        layout = QHBoxLayout(row)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(10)

        left = QVBoxLayout()
        left.setContentsMargins(0, 10, 0, 0)
        at = wrap(event['at'])
        at.setWordWrap(False)
        at.setStyleSheet(f'color:{title_color};font-size:16px;font-weight:700;')
        at.setAlignment(Qt.AlignmentFlag.AlignVCenter | Qt.AlignmentFlag.AlignRight)
        at.setMinimumWidth(max(54, at.fontMetrics().horizontalAdvance('00:00') + 6))
        at.setMinimumHeight(22)
        left.addWidget(at)
        left.addStretch()
        layout.addLayout(left)

        title = wrap(event['place'], 'ToolTitle')
        title.setMinimumWidth(0)
        title.setSizePolicy(QSizePolicy.Policy.Ignored, QSizePolicy.Policy.Minimum)
        title.setStyleSheet(f'color:{title_color};font-size:19px;font-weight:720;')
        layout.addWidget(_Rail(owner, title, index == 0, index == len(events) - 1))

        right = QVBoxLayout()
        right.setContentsMargins(0, 10, 0, 17)
        right.setSpacing(5)
        heading = QHBoxLayout()
        heading.setSpacing(4)
        heading.addWidget(title, 1, Qt.AlignmentFlag.AlignTop)
        if editable:
            more = QPushButton('⋯')
            more.setObjectName('ChromeButton')
            more.setFixedSize(30, 24)
            more.setAccessibleName(event['place'] + ' · 安排操作')
            more.setCursor(Qt.CursorShape.PointingHandCursor)
            menu = QMenu(more)
            menu.addAction('编辑安排', lambda e=event: owner.edit(trip, e))
            menu.addAction('删除安排', lambda e=event: owner.remove(e))
            more.clicked.connect(lambda _checked=False, b=more, m=menu: m.popup(b.mapToGlobal(b.rect().bottomLeft())))
            heading.addWidget(more, 0, Qt.AlignmentFlag.AlignTop)
        right.addLayout(heading)
        if event['note']:
            right.addWidget(wrap(event['note'], 'Muted'))
        try:
            url, provider = map_url(event['map'])
        except TripError:
            url = ''
        if url:
            right.addSpacing(2)
            right.addWidget(_map_card(owner, event['place'], provider, url))
        layout.addLayout(right, 1)
        list_layout.addWidget(row)
    body.addWidget(timeline)
