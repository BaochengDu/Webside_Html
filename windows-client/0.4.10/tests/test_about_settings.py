"""Native Qt offscreen test on the 0.4.9 runtime with 0.4.10 overlay."""
from tempfile import TemporaryDirectory
from PySide6.QtCore import Qt, QSettings
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QCheckBox, QLabel, QPushButton
from main import APP_VERSION, App
import update_client

app = QApplication([])
def click(b):
    QTest.mouseClick(b, Qt.MouseButton.LeftButton)
    app.processEvents()
def button(where, *, text=None, name=None):
    return next(b for b in where.findChildren(QPushButton) if b.isVisible() and
                ((text is not None and b.text() == text) or (name is not None and b.accessibleName() == name)))

with TemporaryDirectory() as config:
    QSettings.setDefaultFormat(QSettings.Format.IniFormat)
    QSettings.setPath(QSettings.Format.IniFormat, QSettings.Scope.UserScope, config)
    calls=[]
    update_client.manual_update_check=lambda w,v:calls.append((w,v))
    window=App(autoplay=False)
    window.timer.stop()
    window.fast_chat_timer.stop()
    window.settings.setValue('updates/automatic', False)
    window.resize(835,545)
    window.show()
    app.processEvents()
    click(window.nav['gear'])
    assert window.active==('settings',None)
    assert window.list.count()==2
    assert [window.list.item(i).data(Qt.ItemDataRole.UserRole)[0] for i in range(2)] == ['settings','about']
    assert not any(b.text()=='检查更新' for b in window.right.findChildren(QPushButton) if b.isVisible())
    assert not any(b.text()=='发现新版本时自动更新' for b in window.right.findChildren(QCheckBox) if b.isVisible())
    info=button(window.list,name='打开关于潼Chat')
    pix=info.icon().pixmap(28,28)
    assert not pix.isNull() and pix.toImage().hasAlphaChannel()
    image=pix.toImage(); w,h=image.width(),image.height()
    assert image.pixelColor(w//2, int(h*.13)).alpha()>40
    assert image.pixelColor(w//2, int(h*.69)).alpha()>40
    click(info)
    assert window.active==('about',None) and not window.routes
    click(button(window.right,text='检查更新'))
    assert calls==[(window,APP_VERSION)]
    def label_text():
        return {x.text() for x in window.right.findChildren(QLabel) if x.isVisible()}
    assert '版本信息' in label_text() and '潼Chat帮助' in label_text()
    assert any(APP_VERSION in x and '当前版本' in x for x in label_text())
    switch=next(x for x in window.right.findChildren(QCheckBox) if x.isVisible())
    assert not switch.isChecked()
    switch.click();app.processEvents()
    assert switch.isChecked() and window.settings.value('updates/automatic',type=bool)
    assert button(window.right,text='投诉结果').isVisible()
    assert button(window.right,text='询问客服').isVisible()
    click(button(window.list,name='通用'))
    assert window.active==('settings',None) and not window.routes
    click(button(window.list,name='关于潼Chat'))
    assert next(x for x in window.right.findChildren(QCheckBox) if x.isVisible()).isChecked()
    window.grab().save('/tmp/tong-about-preview.png')
    click(button(window.right,text='询问客服'))
    assert window.tab=='chat' and window.active==('ai','support')
    assert window.nav['chat'].isChecked() and '网站客服' in label_text()
    assert window.editor.toPlainText()=='' and not window.owner and not window.routes
    window._force_exit=True
    window.close()
print('PASS: sidebar icon, clean navigation, version, persisted automatic updates, manual update, native AI support, guest entry')
