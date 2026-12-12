"""Travel-only native date and time controls for the Windows client."""
from pathlib import Path

from PySide6.QtCore import QDate, QEvent, QLocale, QPoint, QRectF, QSize, Qt, QTime, Signal
from PySide6.QtGui import QColor, QIcon, QPainter, QPalette, QPen, QPixmap, QTextCharFormat
from PySide6.QtWidgets import (
    QAbstractItemView, QApplication, QCalendarWidget, QDateEdit, QHBoxLayout, QLabel, QListWidget,
    QListWidgetItem, QPushButton, QTableView, QToolButton, QVBoxLayout,
)

from dialog_chrome import Dialog


def travel_colors(owner):
    value = owner.window().property('tongDark')
    dark = bool(value) if value is not None else QApplication.styleHints().colorScheme() == Qt.ColorScheme.Dark
    return {
        'variant': 'dark' if dark else 'light',
        'pane': '#332748' if dark else '#ffffff',
        'side': '#282134' if dark else '#f6f1fe',
        'ink': '#eae0ff' if dark else '#251d37',
        'quiet': '#a999c6' if dark else '#746687',
        'faded': '#89799f' if dark else '#82758e',
        'disabled': '#776788' if dark else '#9e91ab',
        'line': '#4e3b65' if dark else '#e8dcef',
        'accent': '#d1bbff' if dark else '#6543a2',
        'edge': '#ad8ce4' if dark else '#916cc2',
        'hover': '#49355f' if dark else '#eee4ff',
        'pressed': '#5a4177' if dark else '#e3d4f6',
        'picked': '#ffe58c',
        'picked_ink': '#332540',
    }


def _chevron(forward, color):
    # Use a 2x pixmap for crisp arrows on high-DPI Windows displays.
    image = QPixmap(28, 28)
    image.setDevicePixelRatio(2)
    image.fill(Qt.GlobalColor.transparent)
    painter = QPainter(image)
    painter.setRenderHint(QPainter.RenderHint.Antialiasing)
    pen = QPen(QColor(color), 1.65)
    pen.setCapStyle(Qt.PenCapStyle.RoundCap)
    painter.setPen(pen)
    near, far = (5, 9) if forward else (9, 5)
    painter.drawLine(near, 3, far, 7)
    painter.drawLine(far, 7, near, 11)
    painter.end()
    return QIcon(image)


class _TravelCalendar(QCalendarWidget):
    """Keep Qt's date model, navigation, focus, keyboard and popup behavior."""
    def __init__(self, colors):
        super().__init__()
        self.colors = colors
        self.hover = QPoint(-1, -1)
        self.view = None
        self._hover_viewport = None
        self.setObjectName('TravelCalendar')
        self.setLocale(QLocale(QLocale.Language.Chinese, QLocale.Country.China))
        self.setFirstDayOfWeek(Qt.DayOfWeek.Monday)
        self.setVerticalHeaderFormat(QCalendarWidget.VerticalHeaderFormat.NoVerticalHeader)
        self.setHorizontalHeaderFormat(QCalendarWidget.HorizontalHeaderFormat.ShortDayNames)
        self.setGridVisible(False)
        self.setDateEditEnabled(True)
        self.setAttribute(Qt.WidgetAttribute.WA_StyledBackground)
        self.setMinimumWidth(268)
        self.setStyleSheet("""
#TravelCalendar {{background:{pane};color:{ink};border:1px solid {line};border-radius:12px;}}
#TravelCalendar QWidget#qt_calendar_navigationbar {{
    background:{side};border:0;border-top-left-radius:11px;border-top-right-radius:11px;
}}
#TravelCalendar QToolButton {{
    color:{accent};background:transparent;border:1px solid transparent;border-radius:7px;
    min-width:24px;min-height:26px;padding:0px 4px;font-weight:650;
}}
#TravelCalendar QToolButton:hover {{background:{hover};}}
#TravelCalendar QToolButton:pressed {{background:{pressed};}}
#TravelCalendar QToolButton:focus {{border-color:{edge};}}
#TravelCalendar QToolButton::menu-indicator {{image:none;width:0px;}}
#TravelCalendar QMenu {{
    color:{ink};background:{pane};border:1px solid {line};border-radius:8px;padding:4px;
}}
#TravelCalendar QMenu::item {{padding:4px 15px;}}
#TravelCalendar QMenu::item:selected {{color:{accent};background:{hover};}}
#TravelCalendar QSpinBox {{
    background:{pane};color:{ink};selection-background-color:{hover};selection-color:{ink};
    border:1px solid {edge};border-radius:6px;padding:1px 2px;min-width:44px;
}}
#TravelCalendar QTableView {{
    color:{quiet};alternate-background-color:{side};background:{pane};border:0;outline:0;
    selection-background-color:transparent;selection-color:{ink};gridline-color:transparent;
}}
""".format(**colors))
        # The native weekday label and accessibility model use palette entries and
        # header formats, not paintCell, so set both rather than inheriting Windows red.
        header = QTextCharFormat()
        header.setForeground(QColor(colors['quiet']))
        header.setBackground(QColor(colors['side']))
        self.setHeaderTextFormat(header)
        for weekday in (Qt.DayOfWeek.Saturday, Qt.DayOfWeek.Sunday):
            regular = QTextCharFormat()
            regular.setForeground(QColor(colors['quiet']))
            self.setWeekdayTextFormat(weekday, regular)
        self.view = self.findChild(QTableView, 'qt_calendar_calendarview') or self.findChild(QTableView)
        if self.view is not None:
            p = self.view.palette()
            for role, name in ((QPalette.ColorRole.Base, 'pane'), (QPalette.ColorRole.AlternateBase, 'side'),
                               (QPalette.ColorRole.Text, 'quiet'), (QPalette.ColorRole.WindowText, 'quiet'),
                               (QPalette.ColorRole.Highlight, 'picked'), (QPalette.ColorRole.HighlightedText, 'picked_ink')):
                p.setColor(role, QColor(colors[name]))
            self.view.setPalette(p)
            self._hover_viewport = self.view.viewport()
            self._hover_viewport.setMouseTracking(True)
            self._hover_viewport.installEventFilter(self)
        for name, forward, label in (('qt_calendar_prevmonth', False, '上个月'), ('qt_calendar_nextmonth', True, '下个月')):
            b = self.findChild(QToolButton, name)
            if b is not None:
                b.setIcon(_chevron(forward, colors['accent']))
                b.setAccessibleName(label)
                b.setToolTip(label)
        self.currentPageChanged.connect(lambda *_: self._set_hover(QPoint(-1, -1)))

    def _set_hover(self, p):
        if p != self.hover:
            self.hover = p
            self.updateCells()

    def eventFilter(self, obj, event):
        if obj is getattr(self, "_hover_viewport", None):
            if event.type() == QEvent.Type.MouseMove:
                self._set_hover(event.position().toPoint())
            elif event.type() in (QEvent.Type.Leave, QEvent.Type.Hide):
                self._set_hover(QPoint(-1, -1))
        return super().eventFilter(obj, event)

    def paintCell(self, painter, rect, current):
        c = self.colors
        selected = current == self.selectedDate()
        allowed = self.minimumDate() <= current <= self.maximumDate()
        today = current == QDate.currentDate()
        adjacent = current.month() != self.monthShown()
        hovered = allowed and rect.contains(self.hover)
        # Qt owns hit-testing; the visual chip has air around it and stays a full
        # cell target (including the padding) for mouse and keyboard selection.
        chip = QRectF(rect).adjusted(3, 2, -3, -2)
        painter.save()
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        painter.fillRect(rect, QColor(c['pane']))
        if selected or today or hovered:
            painter.setBrush(QColor(c['picked'] if selected else c['hover'] if hovered else c['pane']))
            painter.setPen(QPen(QColor(c['edge']), 1) if today and not selected else Qt.PenStyle.NoPen)
            painter.drawRoundedRect(chip, 7, 7)
        ink = ('picked_ink' if selected else 'disabled' if not allowed else 'faded' if adjacent
               else 'accent' if today else 'ink')
        painter.setPen(QColor(c[ink]))
        font = painter.font()
        font.setBold(selected or today)
        painter.setFont(font)
        painter.drawText(rect, Qt.AlignmentFlag.AlignCenter, str(current.day()))
        painter.restore()


def _field_style(colors):
    paths = (Path(__file__).resolve().parent / 'chrome_assets').as_posix()
    return """
QAbstractSpinBox#TravelDateField {{
    background:{pane};color:{ink};border:1px solid {line};border-radius:10px;
    padding:6px 31px 6px 10px;min-height:22px;
    selection-background-color:{hover};selection-color:{ink};
}}
QAbstractSpinBox#TravelDateField:hover,QAbstractSpinBox#TravelDateField:focus {{
    border-color:{edge};
}}
QDateEdit#TravelDateField::drop-down {{
    subcontrol-origin:padding;subcontrol-position:top right;width:30px;
    border:0;border-top-right-radius:9px;border-bottom-right-radius:9px;background:transparent;
}}
QDateEdit#TravelDateField::drop-down:hover {{background:{hover};}}
QDateEdit#TravelDateField::down-arrow {{
    image:url("{paths}/down-{variant}.svg");width:12px;height:12px;
}}
""".format(paths=paths, **colors)


def date_field(owner, value, minimum=None, maximum=None):
    parse = lambda text: QDate.fromString(text, 'yyyy-MM-dd')
    field = QDateEdit(parse(value))
    field.setObjectName('TravelDateField')
    field.setDisplayFormat('yyyy-MM-dd')
    field.setCalendarPopup(True)
    colors = travel_colors(owner)
    field.setCalendarWidget(_TravelCalendar(colors))
    field.setStyleSheet(_field_style(colors))
    if minimum:
        field.setMinimumDate(parse(minimum))
    if maximum:
        field.setMaximumDate(parse(maximum))
    return field


class _ClockWheel(QListWidget):
    """A five-row, centre-picked list with real mouse-wheel and keyboard navigation."""
    PAD = 2
    ROW = 32

    def __init__(self, count, number, name, colors, parent):
        super().__init__(parent)
        self.count_values = count
        self._wheel_remainder = 0
        self._pressed_value = None
        self.setAccessibleName(name)
        self.setAccessibleDescription('滚轮或方向键可滚动，点击数字可选中')
        self.setObjectName('TravelClockWheel')
        self.setMinimumWidth(102)
        self.setFixedHeight(self.ROW * (2 * self.PAD + 1) + 2)
        self.setUniformItemSizes(True)
        self.setSelectionMode(QAbstractItemView.SelectionMode.SingleSelection)
        self.setVerticalScrollMode(QAbstractItemView.ScrollMode.ScrollPerItem)
        self.setVerticalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.setStyleSheet("""
QListWidget#TravelClockWheel {{
    color:{quiet};background:{pane};border:1px solid {line};border-radius:11px;outline:0;
    alternate-background-color:{pane};
}}
QListWidget#TravelClockWheel:focus {{border-color:{edge};}}
QListWidget#TravelClockWheel::item {{border:0;border-radius:7px;padding:0;margin:2px 7px;}}
QListWidget#TravelClockWheel::item:hover:!selected:!disabled {{color:{ink};background:{hover};}}
QListWidget#TravelClockWheel::item:selected {{color:{picked_ink};background:{picked};font-weight:700;}}
""".format(**colors))
        for row in range(count + self.PAD * 2):
            value = row - self.PAD
            valid = 0 <= value < count
            cell = QListWidgetItem(f'{value:02d}' if valid else '')
            cell.setTextAlignment(Qt.AlignmentFlag.AlignCenter)
            cell.setSizeHint(QSize(70, self.ROW))
            if not valid:
                cell.setFlags(Qt.ItemFlag.NoItemFlags)
            self.addItem(cell)
        self.currentRowChanged.connect(self._centre)
        self.choose(number)

    def showEvent(self, event):
        super().showEvent(event)
        self._centre(self.currentRow())

    def _centre(self, row):
        if self.PAD <= row < self.count_values + self.PAD:
            self.scrollToItem(self.item(row), QAbstractItemView.ScrollHint.PositionAtCenter)

    def value(self):
        return max(0, min(self.count_values - 1, self.currentRow() - self.PAD))

    def choose(self, number):
        self.setCurrentRow(max(0, min(self.count_values - 1, number)) + self.PAD)

    def mousePressEvent(self, event):
        if event.button() != Qt.MouseButton.LeftButton:
            super().mousePressEvent(event)
            return
        item = self.itemAt(event.position().toPoint())
        self._pressed_value = self.row(item) - self.PAD if item is not None else None
        self.setFocus(Qt.FocusReason.MouseFocusReason)
        event.accept()

    def mouseReleaseEvent(self, event):
        if event.button() != Qt.MouseButton.LeftButton:
            super().mouseReleaseEvent(event)
            return
        item = self.itemAt(event.position().toPoint())
        picked = self.row(item) - self.PAD if item is not None else None
        # Recenter after release. Moving rows on press makes Qt's release select
        # a different number that just scrolled underneath the pointer.
        if picked is not None and picked == self._pressed_value and 0 <= picked < self.count_values:
            self.choose(picked)
        self._pressed_value = None
        event.accept()

    def wheelEvent(self, event):
        delta = event.angleDelta().y()
        units = 120
        if not delta:
            delta = event.pixelDelta().y()
            units = self.ROW
        if self._wheel_remainder * delta < 0:
            self._wheel_remainder = 0
        self._wheel_remainder += delta
        steps = int(self._wheel_remainder / units)
        if steps:
            self._wheel_remainder -= steps * units
            self.choose(self.value() - steps)
        event.accept()

    def keyPressEvent(self, event):
        key = event.key()
        relative = {Qt.Key.Key_Up: -1, Qt.Key.Key_Down: 1,
                    Qt.Key.Key_PageUp: -5, Qt.Key.Key_PageDown: 5}
        if key in relative:
            self.choose(self.value() + relative[key])
        elif key == Qt.Key.Key_Home:
            self.choose(0)
        elif key == Qt.Key.Key_End:
            self.choose(self.count_values - 1)
        else:
            super().keyPressEvent(event)
            return
        event.accept()


class _TravelTimeField(QPushButton):
    timeChanged = Signal(QTime)

    def __init__(self, owner, initial):
        super().__init__()
        self.colors = travel_colors(owner)
        self._time = initial
        self.setObjectName('TravelTimeField')
        self.setAutoDefault(False)
        self.setStyleSheet("""
QPushButton#TravelTimeField {{
    text-align:left;color:{ink};background:{pane};border:1px solid {line};border-radius:10px;
    padding:6px 31px 6px 10px;min-height:22px;
}}
QPushButton#TravelTimeField:focus,QPushButton#TravelTimeField:hover {{border-color:{edge};}}
""".format(**self.colors))
        self._render_time()
        self.clicked.connect(self.open_picker)

    def _render_time(self):
        value = self._time.toString('HH:mm')
        self.setText(value)
        self.setAccessibleDescription(f'{value}，打开小时和分钟选择器')

    def time(self):
        return QTime(self._time)

    def setTime(self, value):
        if value.isValid() and value != self._time:
            self._time = QTime(value)
            self._render_time()
            self.timeChanged.emit(self.time())

    def paintEvent(self, event):
        super().paintEvent(event)
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        pen = QPen(QColor(self.colors['accent']), 1.45)
        pen.setCapStyle(Qt.PenCapStyle.RoundCap)
        painter.setPen(pen)
        x, y = self.width() - 16, self.height() // 2
        painter.drawLine(x - 4, y - 2, x, y + 2)
        painter.drawLine(x, y + 2, x + 4, y - 2)
        painter.end()

    def open_picker(self):
        dialog = Dialog(self)
        dialog.setWindowTitle('选择时间')
        dialog.setFixedWidth(318)
        layout = QVBoxLayout(dialog)
        help_label = QLabel('滚动或点选数字，再确认时间。', dialog)
        help_label.setObjectName('Muted')
        layout.addWidget(help_label)

        columns = QHBoxLayout()
        columns.setSpacing(14)
        layout.addLayout(columns)
        wheels = []
        for count, value, caption in ((24, self._time.hour(), '小时'), (60, self._time.minute(), '分钟')):
            column = QVBoxLayout()
            column.setSpacing(5)
            label = QLabel(caption, dialog)
            label.setObjectName('ToolEyebrow')
            label.setAlignment(Qt.AlignmentFlag.AlignCenter)
            wheel = _ClockWheel(count, value, caption, self.colors, dialog)
            label.setBuddy(wheel)
            column.addWidget(label)
            column.addWidget(wheel)
            columns.addLayout(column, 1)
            wheels.append(wheel)
        hours, minutes = wheels

        actions = QHBoxLayout()
        actions.addStretch()
        cancel = QPushButton('取消', dialog)
        cancel.setAutoDefault(False)
        cancel.clicked.connect(dialog.reject)
        confirm = QPushButton('确认', dialog)
        confirm.setObjectName('Primary')
        confirm.setDefault(True)
        confirm.clicked.connect(dialog.accept)
        actions.addWidget(cancel)
        actions.addWidget(confirm)
        layout.addLayout(actions)
        hours.setFocus(Qt.FocusReason.PopupFocusReason)
        dialog.setTabOrder(hours, minutes)
        dialog.setTabOrder(minutes, cancel)
        dialog.setTabOrder(cancel, confirm)
        if dialog.exec() == Dialog.DialogCode.Accepted:
            self.setTime(QTime(hours.value(), minutes.value()))


def time_field(owner, value):
    initial = QTime.fromString(value, 'HH:mm')
    return _TravelTimeField(owner, initial if initial.isValid() else QTime(9, 30))
