from PySide6.QtCore import Qt, QTimer
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QLabel, QPlainTextEdit, QLineEdit, QPushButton, QScrollArea, QVBoxLayout, QWidget
from dialog_chrome import Dialog, InputDialog, MessageBox
from theme import style
from update_client import StartupProgress

app=QApplication([])
root=QWidget()
root.setStyleSheet(style(False))
root.show()
def shown():
    w=app.activeModalWidget()
    assert isinstance(w,Dialog)
    assert w.windowFlags()&Qt.WindowType.FramelessWindowHint
    assert w.findChild(QLabel,'DialogTitle').text()==w.windowTitle()
    return w
def click(label):
    b=next(x for x in shown().findChildren(QPushButton) if x.text()==label)
    QTest.mouseClick(b,Qt.MouseButton.LeftButton)
errors=[]
def step(fn):
    def safe():
        try:fn()
        except BaseException as e:
            errors.append(e)
            if app.activeModalWidget():app.activeModalWidget().reject()
    QTimer.singleShot(25,safe)

# Original layout and connected signals survive adoption into the card.
d=Dialog(root);d.setWindowTitle('设置外观');old=QVBoxLayout(d)
info=QLabel('原表单内容');old.addWidget(info)
d.show();app.processEvents()
assert d.findChild(QWidget,'DialogContent').layout() is old
assert info.isVisible() and d.findChild(QLabel,'DialogTitle').text()=='设置外观'
d.hide();d.show();app.processEvents()
assert len(d.findChildren(QLabel,'DialogTitle'))==1
QTest.mouseClick(d.findChild(QPushButton,'DialogClose'),Qt.MouseButton.LeftButton)
assert not d.isVisible()

SB=MessageBox.SB
step(lambda:click('稍后'))
assert MessageBox.question(root,'更新已就绪','已经验签。现在重启？',SB.Yes|SB.No,SB.No)==SB.No
step(lambda:click('立即重启'))
assert MessageBox.question(root,'更新已就绪','已经验签。现在重启？',SB.Yes|SB.No,SB.No)==SB.Yes
step(lambda:QTest.keyClick(shown(),Qt.Key.Key_Return))
assert MessageBox.question(root,'删除会话','只删除本机记录。')==SB.No
step(lambda:QTest.keyClick(shown(),Qt.Key.Key_Escape))
assert MessageBox.question(root,'撤回消息','撤回后显示占位。')==SB.No
def set_field():
    x=shown().findChild(QLineEdit)
    x.setText('测试备注')
    click('确定')
step(set_field)
assert InputDialog.getText(root,'设置备注','添加备注',text='旧备注')==('测试备注',True)
def set_multi():
    shown().findChild(QPlainTextEdit).setPlainText('第一行\n第二行')
    click('确定')
step(set_multi)
assert InputDialog.getMultiLineText(root,'编辑消息','消息内容')==('第一行\n第二行',True)
assert not errors,errors

# Non-modal launch progress retains safe close conditions and its controls.
actions=[]
startup=StartupProgress(lambda:actions.append('hidden'), lambda _:actions.append('old'))
startup.show();app.processEvents()
assert not startup.findChild(QPushButton,'DialogClose').isEnabled()
startup.allow_hide();app.processEvents()
assert startup.findChild(QPushButton,'DialogClose').isEnabled()
QTest.mouseClick(startup.findChild(QPushButton,'DialogClose'),Qt.MouseButton.LeftButton)
assert actions==['hidden']
startup.disposing=True;startup.close()

# Slim bars use the available scroll range and do not lose native wheel/key actions.
s=QScrollArea(root)
s.resize(220,130)
s.setWidget(QLabel('测试\n'*85))
s.show();root.resize(235,145);app.processEvents()
vertical=s.verticalScrollBar()
assert vertical.maximum()>0 and vertical.width()<=14
vertical.setValue(40);assert vertical.value()==40
for is_dark in (False,True):
    root.setStyleSheet(style(is_dark));app.processEvents()
    assert vertical.width()<=14
print('PASS: frame/reparent/reopen, Chinese buttons, safe Enter/Escape, multiline edit, startup progress behavior, slim scroll bars light/dark')
