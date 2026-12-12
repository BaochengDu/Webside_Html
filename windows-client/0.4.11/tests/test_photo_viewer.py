"""Qt offscreen regression against the production win_chat.PhotoViewer route."""
from PySide6.QtCore import QBuffer, QIODevice, QPoint, QPointF, Qt, QTimer
from PySide6.QtGui import QColor, QImage, QWheelEvent
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QWidget
import win_chat

app = QApplication([])
owner = QWidget()
owner.show()


def png(w, h):
    img = QImage(w, h, QImage.Format.Format_RGB32)
    img.fill(QColor('#630ef8'))
    img.setPixelColor(w - 1, h - 1, QColor('#ff4432'))
    target = QBuffer()
    target.open(QIODevice.OpenModeFlag.WriteOnly)
    assert img.save(target, 'PNG')
    return bytes(target.data())


def mouse(button):
    QTest.mouseClick(button, Qt.MouseButton.LeftButton)
    app.processEvents()


mid = 'testedPhoto'
original = png(1800, 1300)
thumb = png(90, 65)
requests, callbacks, saved = [], [], []
win_chat.local_photo = lambda *_: thumb


def fetch(src, kind, thread, ident, cb, user_action=False):
    assert src is owner and thread == 't1' and ident == mid
    requests.append((kind, user_action))
    callbacks.append(cb)


win_chat.fetch_photo = fetch
win_chat.save_photo = lambda parent, data, ident: saved.append((data, ident))
viewer = win_chat.PhotoViewer(owner, 't1', mid)
viewer.setModal(True)
viewer.show()
viewer.activateWindow()
app.processEvents()
assert requests == [('get', True)]
assert viewer.canvas.picture.pixmap().size().width() == 90
assert not viewer.copy.isEnabled() and not viewer.save.isEnabled()
app.clipboard().setText('untouched')
viewer.copy_now()
assert app.clipboard().text() == 'untouched'
callbacks.pop()(None, Exception('test expired'))
app.processEvents()
assert viewer.retry.isVisible() and not viewer.copy.isEnabled()
mouse(viewer.retry)
assert requests == [('get', True), ('get', True)]
callbacks.pop()(original, None)
app.processEvents()
canvas = viewer.canvas
assert viewer.copy.isEnabled() and viewer.save.isEnabled()
assert canvas.picture.pixmap().width() == 1800
assert canvas.transform().m11() < 1.0

mouse(viewer.copy)
clip = app.clipboard().image()
assert (clip.width(), clip.height()) == (1800,1300)
assert clip.pixelColor(1799,1299).name() == '#ff4432'
app.clipboard().setText('keyboard shortcut test')
canvas.setFocus()
QTest.keyClick(canvas, Qt.Key.Key_C, Qt.KeyboardModifier.ControlModifier)
app.processEvents()
assert app.clipboard().image().width() == 1800
mouse(viewer.save)
assert saved == [(original, mid)]

mouse(viewer.original)
assert canvas.transform().m11() == 1.0
p = canvas.viewport().rect().center() + QPoint(100, 50)
anchor_before = canvas.mapToScene(p)
wheel = QWheelEvent(QPointF(p), QPointF(canvas.viewport().mapToGlobal(p)), QPoint(), QPoint(0, 120),
                    Qt.MouseButton.NoButton, Qt.KeyboardModifier.NoModifier,
                    Qt.ScrollPhase.ScrollUpdate, False)
QApplication.sendEvent(canvas.viewport(), wheel)
app.processEvents()
assert canvas.transform().m11() > 1
assert (canvas.mapToScene(p) - anchor_before).manhattanLength() < 3
horizontal = canvas.horizontalScrollBar().value()
vertical = canvas.verticalScrollBar().value()
QTest.mousePress(canvas.viewport(), Qt.MouseButton.LeftButton,
                 Qt.KeyboardModifier.NoModifier, p)
QTest.mouseMove(canvas.viewport(), p + QPoint(24, 64))
QTest.mouseRelease(canvas.viewport(), Qt.MouseButton.LeftButton,
                   Qt.KeyboardModifier.NoModifier, p + QPoint(24, 64))
app.processEvents()
assert canvas.horizontalScrollBar().value() == horizontal - 24
assert canvas.verticalScrollBar().value() == vertical - 64
mouse(viewer.fit)
assert canvas.transform().m11() < 1 and canvas.fitting
assert canvas.horizontalScrollBar().maximum() == canvas.verticalScrollBar().maximum() == 0

viewer.grab().save('/tmp/tong-ux-photo-viewer-test.png')
viewer.close()
app.processEvents()
owner.close()
print('PASS: thumbnail first, error/retry, copy pixels (button+Ctrl+C), raw save, pointer-anchored wheel zoom, drag-panning, fit reset')
