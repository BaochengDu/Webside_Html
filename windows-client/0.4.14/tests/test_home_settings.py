from main import App
from PySide6.QtWidgets import QApplication,QComboBox,QCheckBox,QListWidget,QPushButton
from pathlib import Path
import os,tempfile
q=QApplication([])
w=App(autoplay=False)
w.timer.stop()
w.fast_chat_timer.stop()
w.show()
p=Path(os.environ.get('TONGCHAT_TEST_SCREENSHOTS',tempfile.mkdtemp(prefix='tongchat-ui-')))
p.mkdir(parents=True,exist_ok=True)
def see(n):
    for _ in range(14):q.processEvents()
    assert w.grab().save(str(p/(n+'.png')))
w.switch('gear');see('settings')
controls=w.right.findChildren(QComboBox); assert len(controls)==2
for a in w.right.findChildren(QCheckBox):assert a.objectName()=='SettingToggle'
controls[0].setCurrentIndex(2);see('settings-dark')
controls[0].setCurrentIndex(1)
w.about_page();see('about')
w.switch('discover');see('discover-home')
assert sum(b.objectName()=='DiscoverOpen' for b in w.right.findChildren(QPushButton))==7
w.resize(835,545);see('discover-small')
for n in range(1,7):
    w.resize(1250,805)
    w.open_tool(n);see(f'tool-{n}')
    if n!=5:
        w.settings.setValue('theme','dark');w.apply_theme();see(f'tool-{n}-dark')
        w.settings.setValue('theme','light');w.apply_theme()
    w.resize(835,545);see(f'tool-{n}-small')
    w.discover_home()
print('settings, theme, Discover hub, all 6 desktop tool entry points checked')
