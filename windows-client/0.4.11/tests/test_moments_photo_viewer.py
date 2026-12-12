"""Exercise the production Moments tile without account/network or disk writes."""
from types import SimpleNamespace
from PySide6.QtCore import QBuffer, QIODevice, Qt
from PySide6.QtGui import QColor, QImage
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QVBoxLayout, QWidget
from shiboken6 import isValid
from social_native import moment_photo, PhotoDialog
import social_native

app = QApplication([])


def image(w, h):
    pic = QImage(w, h, QImage.Format.Format_RGB32)
    pic.fill(QColor('#d549f2'))
    buf = QBuffer()
    buf.open(QIODevice.OpenModeFlag.WriteOnly)
    assert pic.save(buf, 'PNG')
    return bytes(buf.data())


thumb = image(40, 60)
original = image(1500, 1850)
unexpected_refresh = image(800, 750)
calls = []
pending = []
saved = []
photo_id = 'test-moment-photo'
social_native.save_photo = lambda parent, raw, mid: saved.append((raw,mid))


class Window(QWidget):
    def __init__(self):
        super().__init__()
        self.api = SimpleNamespace(call=self.call)
    def call(self, route, params, raw):
        assert route == '/api/friend-media' and raw is True
        assert params['photo'] == photo_id
        calls.append(dict(params))
        return thumb if params.get('thumb') == 1 else original
    def cached_job(self, key, load, done):
        assert key in ('thumb:moment:' + photo_id, 'image:moment:' + photo_id)
        data = load()
        if key.startswith('thumb:'):
            done(data, None)
        else:
            pending.append((data, done))


window = Window()
layout = QVBoxLayout(window)
tile = moment_photo(window, {'id':photo_id})
layout.addWidget(tile)
window.show()
app.processEvents()
assert calls == [{'photo':photo_id,'thumb':1}]
QTest.mouseClick(tile, Qt.MouseButton.LeftButton)
app.processEvents()
assert calls == [{'photo':photo_id,'thumb':1},{'photo':photo_id}]
viewer = next(d for d in window.findChildren(PhotoDialog) if d.isVisible())
assert viewer.canvas.picture.pixmap().width() == 40
assert not viewer.copy.isEnabled()
raw, callback = pending.pop()
callback(raw, None)
assert viewer.copy.isEnabled()
QTest.mouseClick(viewer.copy, Qt.MouseButton.LeftButton)
assert app.clipboard().image().width() == 1500 and app.clipboard().image().height() == 1850
QTest.mouseClick(viewer.original, Qt.MouseButton.LeftButton)
callback(unexpected_refresh, None) # cached_job can report an old and a refreshed result
assert viewer.canvas.picture.pixmap().width() == 1500 and viewer.canvas.transform().m11()==1
QTest.mouseClick(viewer.save, Qt.MouseButton.LeftButton)
assert saved == [(original, photo_id)]
viewer.close()
app.processEvents()
# Closing the dialog before the authorized fetch finishes must not touch Qt's
# disposed dialog. Test the separate fresh callback, not the delivered guard.
QTest.mouseClick(tile, Qt.MouseButton.LeftButton)
app.processEvents()
second = next(d for d in window.findChildren(PhotoDialog) if d.isVisible())
data, late = pending.pop()
second.close()
from PySide6.QtCore import QCoreApplication, QEvent
QCoreApplication.sendPostedEvents(None,QEvent.Type.DeferredDelete)
assert not isValid(second)
late(data,None)
window.close()
print('PASS: Moments requests thumbnail first, opens same full original viewer on click, ignores duplicate/later callback, copies full pixels and saves fetched bytes')
