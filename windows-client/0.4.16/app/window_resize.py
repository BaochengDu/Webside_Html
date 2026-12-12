"""Resize a frameless Qt window from all four edges with one corner indicator."""
from PySide6.QtCore import QEvent, QObject, QRect, Qt
from PySide6.QtGui import QPainter
from PySide6.QtWidgets import QStyle, QStyleOptionSizeGrip, QWidget

Left, Top, Right, Bottom = Qt.Edge.LeftEdge, Qt.Edge.TopEdge, Qt.Edge.RightEdge, Qt.Edge.BottomEdge


def drag_geometry(start, edges, delta, minimum, maximum):
    """Resize without moving the opposite edge; clamp to the Qt size limits."""
    x, y, w, h = start.getRect()
    if edges & (Left | Right):
        new = w + (-delta.x() if edges & Left else delta.x())
        new = max(minimum.width(), min(maximum.width(), new))
        if edges & Left:
            x += w - new
        w = new
    if edges & (Top | Bottom):
        new = h + (-delta.y() if edges & Top else delta.y())
        new = max(minimum.height(), min(maximum.height(), new))
        if edges & Top:
            y += h - new
        h = new
    return QRect(x, y, w, h)


class _ResizeHandle(QWidget):
    def __init__(self, window, edges, cursor, mark=False):
        super().__init__(window)
        self.owner, self.edges, self.mark = window, edges, mark
        self.press_origin = self.press_geometry = None
        self.setObjectName('WindowResizeGrip' if mark else 'WindowResizeEdge')
        self.setAttribute(Qt.WidgetAttribute.WA_NoSystemBackground)
        self.setCursor(cursor)
        if mark:
            self.setAccessibleName('拖动调整窗口大小')

    def paintEvent(self, event):
        if self.mark:
            option = QStyleOptionSizeGrip()
            option.initFrom(self)
            option.corner = Qt.Corner.BottomRightCorner
            painter = QPainter(self)
            self.style().drawControl(QStyle.ControlElement.CE_SizeGrip, option, painter, self)
            painter.end()

    def mousePressEvent(self, event):
        if event.button() != Qt.MouseButton.LeftButton:
            return super().mousePressEvent(event)
        event.accept()
        handle = self.owner.windowHandle()
        if handle is not None and handle.startSystemResize(self.edges):
            return
        self.press_origin = event.globalPosition().toPoint()
        self.press_geometry = self.owner.geometry()

    def mouseMoveEvent(self, event):
        if self.press_origin is None or not event.buttons() & Qt.MouseButton.LeftButton:
            return super().mouseMoveEvent(event)
        delta = event.globalPosition().toPoint() - self.press_origin
        self.owner.setGeometry(drag_geometry(self.press_geometry, self.edges, delta,
                                              self.owner.minimumSize(), self.owner.maximumSize()))
        event.accept()

    def mouseReleaseEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton:
            self.press_origin = self.press_geometry = None
            event.accept()
        else:
            super().mouseReleaseEvent(event)

    def hideEvent(self, event):
        self.press_origin = self.press_geometry = None
        super().hideEvent(event)


class WindowResizeEdges(QObject):
    """Thin hit zones overlay the frameless window without occupying layout space."""
    def __init__(self, window):
        super().__init__(window)
        self.window = window
        cs = Qt.CursorShape
        self.handles = (
            _ResizeHandle(window, Left, cs.SizeHorCursor),
            _ResizeHandle(window, Top, cs.SizeVerCursor),
            _ResizeHandle(window, Right, cs.SizeHorCursor),
            _ResizeHandle(window, Bottom, cs.SizeVerCursor),
            _ResizeHandle(window, Top | Left, cs.SizeFDiagCursor),
            _ResizeHandle(window, Top | Right, cs.SizeBDiagCursor),
            _ResizeHandle(window, Bottom | Left, cs.SizeBDiagCursor),
            _ResizeHandle(window, Bottom | Right, cs.SizeFDiagCursor, mark=True),
        )
        window.installEventFilter(self)
        self.refresh()

    def refresh(self):
        w, h = self.window.width(), self.window.height()
        can_resize = not (self.window.isMaximized() or self.window.isFullScreen()
                          or self.window.isMinimized())
        b, c = 5, 13
        rects = ((0, c, b, h-2*c), (c, 0, w-2*c, b),
                 (w-b, c, b, h-2*c), (c, h-b, w-2*c, b),
                 (0, 0, c, c), (w-c, 0, c, c),
                 (0, h-c, c, c), (w-c, h-c, c, c))
        for handle, rect in zip(self.handles, rects):
            handle.setGeometry(*rect)
            handle.setVisible(can_resize)
            if can_resize:
                handle.raise_()

    def eventFilter(self, obj, event):
        if event.type() in (QEvent.Type.Resize, QEvent.Type.Show,
                            QEvent.Type.WindowStateChange, QEvent.Type.LayoutRequest):
            self.refresh()
        return False
