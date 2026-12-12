"""Native zoom/pan surface for viewing chat attachments at full resolution."""
from PySide6.QtCore import Qt, QTimer
from PySide6.QtGui import QKeySequence, QPainter, QPixmap, QShortcut
from PySide6.QtWidgets import (
    QApplication, QDialog, QFrame, QGraphicsScene, QGraphicsView,
    QHBoxLayout, QLabel, QMenu, QPushButton, QSizeGrip, QStackedLayout,
    QVBoxLayout, QWidget,
)


class PhotoCanvas(QGraphicsView):
    """Draw the source once, preserving scene coordinates and full image pixels."""
    def __init__(self, parent, zoom_changed):
        super().__init__(parent)
        self.setObjectName('PhotoCanvas')
        self.setFrameShape(QFrame.Shape.NoFrame)
        self.setScene(QGraphicsScene(self))
        self.picture = self.scene().addPixmap(QPixmap())
        self.picture.setTransformationMode(Qt.TransformationMode.SmoothTransformation)
        self.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
        self.setResizeAnchor(QGraphicsView.ViewportAnchor.AnchorViewCenter)
        self.setTransformationAnchor(QGraphicsView.ViewportAnchor.NoAnchor)
        self.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.setFocusPolicy(Qt.FocusPolicy.StrongFocus)
        self.setAccessibleName('图片预览，滚轮缩放，按住左键拖动')
        self.scale_changed = zoom_changed
        self.fitting = True
        self.drag_origin = None

    def set_photo(self, pixmap):
        self.picture.setPixmap(pixmap)
        self.setSceneRect(self.picture.boundingRect())
        self.fit_photo()

    def _fit_scale(self):
        box = self.sceneRect()
        if box.isEmpty():
            return 1.0
        return min(1.0, max(1, self.viewport().width() - 18) / box.width(),
                   max(1, self.viewport().height() - 18) / box.height())

    def _scale(self, value):
        self.resetTransform()
        self.scale(value, value)
        self.scale_changed(value)
        self._cursor()

    def fit_photo(self):
        self.fitting = True
        self._scale(self._fit_scale())
        self.centerOn(self.sceneRect().center())

    def original_size(self):
        if self.picture.pixmap().isNull():
            return
        self.fitting = False
        self._scale(1.0)
        self.centerOn(self.sceneRect().center())

    def zoom(self, multiplier, point=None):
        if self.picture.pixmap().isNull():
            return
        if point is None:
            point = self.viewport().rect().center()
        old = self.transform().m11()
        # Bound the transform and let Qt's scene draw from the original pixmap;
        # do not create very large intermediate pixmaps at high zoom.
        value = min(10., max(min(0.15, 0.55 * self._fit_scale()), old * multiplier))
        if abs(value - old) < 0.000001:
            return
        anchor = self.mapToScene(point)
        self.fitting = False
        self._scale(value)
        drift = self.mapFromScene(anchor) - point
        self.horizontalScrollBar().setValue(self.horizontalScrollBar().value() + drift.x())
        self.verticalScrollBar().setValue(self.verticalScrollBar().value() + drift.y())

    def resizeEvent(self, event):
        super().resizeEvent(event)
        if hasattr(self, 'picture') and self.fitting:
            self.fit_photo()

    def wheelEvent(self, event):
        distance = event.angleDelta().y() or event.pixelDelta().y()
        if distance and not self.picture.pixmap().isNull():
            self.zoom(1.18 ** max(-3., min(3., distance / 120.)), event.position().toPoint())
            event.accept()
            return
        super().wheelEvent(event)

    def _cursor(self):
        pannable = (self.horizontalScrollBar().maximum() > 0 or
                    self.verticalScrollBar().maximum() > 0)
        if self.drag_origin is not None:
            cursor = Qt.CursorShape.ClosedHandCursor
        elif pannable:
            cursor = Qt.CursorShape.OpenHandCursor
        else:
            cursor = Qt.CursorShape.ArrowCursor
        self.viewport().setCursor(cursor)

    def mousePressEvent(self, event):
        if (event.button() == Qt.MouseButton.LeftButton and
                (self.horizontalScrollBar().maximum() > 0 or self.verticalScrollBar().maximum() > 0)):
            self.drag_origin = (event.position().toPoint(), self.horizontalScrollBar().value(),
                                self.verticalScrollBar().value())
            self._cursor()
            event.accept()
            return
        super().mousePressEvent(event)

    def mouseMoveEvent(self, event):
        if self.drag_origin is not None:
            start, x, y = self.drag_origin
            offset = event.position().toPoint() - start
            self.horizontalScrollBar().setValue(x - offset.x())
            self.verticalScrollBar().setValue(y - offset.y())
            event.accept()
            return
        super().mouseMoveEvent(event)

    def mouseReleaseEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton and self.drag_origin is not None:
            self.drag_origin = None
            self._cursor()
            event.accept()
            return
        super().mouseReleaseEvent(event)


class _Title(QWidget):
    def mousePressEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton and self.window().windowHandle():
            if self.window().windowHandle().startSystemMove():
                event.accept()
                return
        super().mousePressEvent(event)


class PhotoDialog(QDialog):
    """Presentation only. Chat supplies session-scoped fetch and save callbacks."""
    def __init__(self, parent, cached_thumb, fetch, decode, save, spinner_factory):
        super().__init__(parent)
        self.fetch, self.decode, self.save_image = fetch, decode, save
        self.raw = None
        self.full_image = None
        self.fetching = False
        self.setAttribute(Qt.WidgetAttribute.WA_DeleteOnClose)
        self.setWindowTitle('查看图片')
        self.setWindowFlag(Qt.WindowType.FramelessWindowHint, True)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground)
        self.setObjectName('ChatPhotoDialog')
        self.setMinimumSize(490, 348)
        self.resize(820, 620)
        self._apply_photo_style(parent)
        margins = QVBoxLayout(self)
        margins.setContentsMargins(2, 2, 2, 2)
        shell = QWidget()
        shell.setObjectName('PhotoShell')
        margins.addWidget(shell)
        outer = QVBoxLayout(shell)
        outer.setContentsMargins(12, 10, 12, 8)
        outer.setSpacing(8)

        title = _Title(shell)
        title_bar = QHBoxLayout(title)
        title_bar.setContentsMargins(6, 0, 0, 0)
        name = QLabel('查看图片')
        name.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        name.setObjectName('PhotoHeading')
        title_bar.addWidget(name, 1)
        self.close_button = self._button('×', self.reject, 'PhotoClose', '关闭查看图片')
        title_bar.addWidget(self.close_button)
        outer.addWidget(title)

        visual = QWidget()
        stack = QStackedLayout(visual)
        stack.setStackingMode(QStackedLayout.StackingMode.StackAll)
        self.percent = QLabel('100%')
        self.percent.setObjectName('PhotoStatus')
        self.percent.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.percent.setMinimumWidth(44)
        self.canvas = PhotoCanvas(visual, lambda ratio: self.percent.setText(f'{ratio:.0%}'))
        stack.addWidget(self.canvas)
        mask = QWidget()
        mask.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        mask.setAttribute(Qt.WidgetAttribute.WA_NoSystemBackground)
        mask_layout = QVBoxLayout(mask)
        mask_layout.addStretch(1)
        self.spinner = spinner_factory(mask)
        mask_layout.addWidget(self.spinner, 0, Qt.AlignmentFlag.AlignHCenter)
        mask_layout.addStretch(1)
        stack.addWidget(mask)
        stack.setCurrentWidget(mask)
        outer.addWidget(visual, 1)

        controls = QHBoxLayout()
        controls.setSpacing(5)
        self.smaller = self._button('−', lambda: self.canvas.zoom(1 / 1.22), accessible='缩小')
        self.larger = self._button('+', lambda: self.canvas.zoom(1.22), accessible='放大')
        self.fit = self._button('适应窗口', self.canvas.fit_photo)
        self.original = self._button('原尺寸', self.canvas.original_size)
        self.save = self._button('保存图片', self.save_now, 'PhotoPrimary')
        self.copy = self._button('复制图片', self.copy_now)
        self.retry = self._button('重试', self.start)
        self.retry.hide()
        self.status = QLabel('正在加载原图…')
        self.status.setObjectName('PhotoStatus')
        self.status.setWordWrap(True)
        outer.addWidget(self.status)
        for widget in (self.smaller, self.percent, self.larger, self.fit, self.original):
            controls.addWidget(widget)
        controls.addStretch()
        for widget in (self.retry, self.copy, self.save):
            controls.addWidget(widget)
        controls.addWidget(QSizeGrip(shell), 0, Qt.AlignmentFlag.AlignBottom)
        outer.addLayout(controls)

        self.canvas.viewport().setContextMenuPolicy(Qt.ContextMenuPolicy.CustomContextMenu)
        self.canvas.viewport().customContextMenuRequested.connect(self.context)
        self._shortcut(QKeySequence.StandardKey.Copy, self.copy_now)
        self._shortcut('Ctrl+0', self.canvas.fit_photo)
        self._shortcut('Ctrl+1', self.canvas.original_size)
        self._shortcut('Ctrl+=', lambda: self.canvas.zoom(1.22))
        self._shortcut('Ctrl+-', lambda: self.canvas.zoom(1/1.22))
        self._set_image_actions(False)
        thumb = cached_thumb()
        if thumb:
            self.thumb(thumb, None)
        else:
            fetch('thumb', self.thumb, False)
        QTimer.singleShot(0, self, self.start)

    def _apply_photo_style(self, parent):
        prefs = getattr(parent, 'settings', None)
        mode = prefs.value('theme', 'system') if prefs is not None else 'system'
        app = QApplication.instance()
        dark = mode == 'dark' or mode == 'system' and app.styleHints().colorScheme() == Qt.ColorScheme.Dark
        shell, canvas, fg, muted, line, hover = (
            '#292236', '#1d1827', '#f1e8ff', '#c4b4da', '#4c4261', '#463558'
        ) if dark else ('#fcfafe', '#f0ebf7', '#251d37', '#716384', '#e2d8ef', '#ede1ff')
        self.setStyleSheet(f'''
#ChatPhotoDialog {{background: transparent;}}
#PhotoShell {{background:{shell};border:1px solid {line};border-radius:15px;}}
#PhotoCanvas {{background:{canvas};border:0;border-radius:9px;}}
#PhotoHeading {{font-size:17px;font-weight:650;color:{fg};}}
#PhotoStatus {{color:{muted};font-size:12px;}}
#PhotoShell QPushButton {{background:transparent;border:1px solid {line};border-radius:7px;
  padding:4px 8px;color:{fg};}}
#PhotoShell QPushButton:hover,#PhotoShell QPushButton:focus {{background:{hover};}}
#PhotoShell QPushButton:disabled {{color:{muted};}}
#PhotoShell QPushButton#PhotoPrimary {{background:#ffe58c;border-color:#e6cc73;color:#332540;font-weight:600;}}
#PhotoShell QPushButton#PhotoPrimary:hover,#PhotoShell QPushButton#PhotoPrimary:focus {{background:#ffdc72;}}
#PhotoShell QPushButton#PhotoClose {{background:transparent;border:0;font-size:18px;}}
#PhotoShell QPushButton#PhotoClose:hover,#PhotoShell QPushButton#PhotoClose:focus {{background:{hover};}}
''')

    def _button(self, text, slot, name='', accessible=None):
        b = QPushButton(text)
        b.setAutoDefault(False)
        b.setCursor(Qt.CursorShape.PointingHandCursor)
        if name:
            b.setObjectName(name)
        if accessible:
            b.setAccessibleName(accessible)
        b.clicked.connect(slot)
        return b

    def _shortcut(self, sequence, callback):
        shortcut = QShortcut(QKeySequence(sequence), self)
        shortcut.setContext(Qt.ShortcutContext.WidgetWithChildrenShortcut)
        shortcut.activated.connect(callback)

    def _set_image_actions(self, on):
        for widget in (self.copy, self.save, self.fit, self.original, self.larger, self.smaller):
            widget.setEnabled(on)

    def start(self):
        if self.fetching or self.raw:
            return
        self.fetching = True
        self.retry.hide()
        self.spinner.show()
        self.spinner.timer.start()
        self.status.setText('正在加载原图…')
        self.fetch('get', self.loaded, True)

    def thumb(self, raw, error):
        if raw and not self.raw and not error:
            pixmap = self.decode(raw)
            if not pixmap.isNull():
                self.canvas.set_photo(pixmap)

    def loaded(self, raw, error):
        self.fetching = False
        self.spinner.hide()
        self.spinner.timer.stop()
        pixmap = self.decode(raw)
        if error or pixmap.isNull():
            self.status.setText('原图无法加载（可能已过期）。')
            self.retry.show()
            return
        self.raw = raw
        self.full_image = pixmap.toImage()
        self.canvas.set_photo(pixmap)
        self._set_image_actions(True)
        self.status.setText('滚轮缩放 · 按住左键拖动')
        self.canvas.setFocus(Qt.FocusReason.OtherFocusReason)

    def copy_now(self):
        if self.full_image is not None:
            QApplication.clipboard().setImage(self.full_image)
            self.status.setText('原图已复制到剪贴板')

    def save_now(self):
        if self.raw is not None:
            self.save_image(self, self.raw)

    def context(self, point):
        if self.raw is None:
            return
        m = QMenu(self)
        m.setObjectName('ChatContextMenu')
        m.addAction('复制图片', self.copy_now)
        m.addAction('保存图片', self.save_now)
        m.exec(self.canvas.viewport().mapToGlobal(point))
