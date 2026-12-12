from pathlib import Path
from tempfile import TemporaryDirectory
from PySide6.QtCore import QSettings, QTimer, Qt
from PySide6.QtGui import QImage
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QFileDialog, QLabel, QMenu, QWidget
from moment_compose import MomentComposer, MentionPicker, compose_moment
from native_ui import button
from theme import style


def main():
    q = QApplication.instance() or QApplication([])

    class App(QWidget):
        def __init__(self):
            super().__init__()
            self.settings = QSettings('TongChatTest', 'Moments')
            self.owner = {'username': 'owner'}
            self.friends = [
                {'username': 'owner'},
                {'username': 'friend1', 'nickname': '好友1'},
                {'username': 'friend2', 'nickname': '好友2'},
            ]
            self.status = QLabel(self)
            self.api = self
            self.calls = []
            self.refreshed = 0
            self.pending = []
            self.setStyleSheet(style())
            self.button = button('发表动态', lambda: compose_moment(self, None, self.refresh))
            self.button.setParent(self)

        def job(self, fn, cb, scope):
            self.pending.append((fn, cb))

        def call(self, path, body):
            self.calls.append((path, body))
            return {'status': 'pending' if body.get('photos') else 'published'}

        def run(self, error=None):
            fn, callback = self.pending.pop(0)
            callback(None if error else fn(), error)

        def refresh(self):
            self.refreshed += 1

    a = App()
    a.show()
    q.processEvents()
    original_choose = QFileDialog.getOpenFileNames

    with TemporaryDirectory() as tmp:
        paths = [str(Path(tmp) / f'{i}.png') for i in range(3)]
        image = QImage(320, 260, QImage.Format.Format_RGB32)
        image.fill(Qt.GlobalColor.magenta)
        assert all(image.save(path) for path in paths)
        QFileDialog.getOpenFileNames = lambda *args: (paths, '')

        for photos in (False, True):
            def use_composer():
                d = q.activeModalWidget()
                assert isinstance(d, MomentComposer)
                assert d.with_photos == photos
                assert not d.publish.isEnabled()
                assert d.findChild(QWidget, 'DialogFrame') is not None
                assert '谁可以看' not in [w.text() for w in d.findChildren(QLabel)]
                if photos:
                    d.add_photos()
                    assert len(d.photos) == 2
                    assert d.publish.isEnabled()
                    d.remove_photo(0)
                    assert len(d.photos) == 1
                    body = ''
                else:
                    d.text.setPlainText('好友动态')
                    def choose_friend():
                        picker = q.activeModalWidget()
                        assert isinstance(picker, MentionPicker)
                        assert picker.users.count() == 2
                        picker.users.item(0).setCheckState(Qt.CheckState.Checked)
                        picker.accept()
                    QTimer.singleShot(0, choose_friend)
                    d.mention.click()
                    body = '好友动态\n@friend1'
                    assert d.body() == body
                d.publish.click()
                assert d.busy and not d.publish.isEnabled()
                d.reject()
                assert d.isVisible()
                a.run(OSError('连接失败'))
                assert d.error.text() == '连接失败' and d.publish.isEnabled()
                assert d.body() == body
                d.publish.click()
                a.run()

            def choose_mode():
                menu = q.activePopupWidget()
                assert isinstance(menu, QMenu)
                item = menu.actions()[int(photos)]
                QTimer.singleShot(0, use_composer)
                menu.setActiveAction(item)
                QTest.keyClick(menu, Qt.Key.Key_Return)
            QTimer.singleShot(0, choose_mode)
            a.button.click()
            path, payload = a.calls[-1]
            assert path == ('/api/friend-media' if photos else '/api/friends')
            assert payload['body'] == ('' if photos else '好友动态\n@friend1')
            if photos:
                assert len(payload['photos']) == 1
                assert '审核' in a.status.text()
        assert a.refreshed == 2
    QFileDialog.getOpenFileNames = original_choose

    reply = MomentComposer(a, 'post-id', a.refresh)
    reply.show()
    q.processEvents()
    assert not hasattr(reply, 'photo_row') and not hasattr(reply, 'mention')
    reply.text.setPlainText('z' * 1001)
    assert not reply.publish.isEnabled()
    reply.text.setPlainText('只发文字回复')
    reply.publish.click()
    a.run()
    assert a.calls[-1][1]['parent'] == 'post-id'
    print('Moments toolbar, text and photo modes, real PNG preparation, @ picker, retry and reply passed.')


if __name__ == '__main__':
    main()
