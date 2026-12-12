"""Qt entry point for the in-app Windows updater."""
from __future__ import annotations
import os, secrets, shutil, subprocess, tempfile, threading
from pathlib import Path
from PySide6.QtCore import QObject, Signal, Slot, QTimer
from PySide6.QtWidgets import QApplication
from dialog_chrome import MessageBox as QMessageBox
from update_core import UpdateError, download, extract_update, load_update, portable_root
from update_key import RELEASE_RSA_N
from update_worker import CREATE_NO_WINDOW

def mark_update_healthy():
    path=os.environ.pop('TONGCHAT_UPDATE_READY','')
    token=os.environ.pop('TONGCHAT_UPDATE_TOKEN','')
    if not path or len(token)!=64:return
    try:
        f=Path(path)
        if f.name=='ready' and f.parent.name.startswith('.tongchat-update-'):
            with f.open('x',encoding='ascii') as opened:opened.write(token)
            QTimer.singleShot(7000,lambda:shutil.rmtree(f.parent,ignore_errors=True))
    except OSError:pass

def stage_package(root,new):
    tx=Path(tempfile.mkdtemp(prefix='.tongchat-update-',dir=root.parent))
    try:
        archive=tx/'update.zip';download(new,archive)
        extract_update(archive,tx/'staged',new.version);archive.unlink()
        standalone=tx/'worker';standalone.mkdir()
        for f in (root/'runtime').iterdir():
            if f.is_file() and f.suffix.lower() in ('.dll','.zip','.exe','.pyd'):
                shutil.copyfile(f,standalone/f.name)
        (standalone/'python313._pth').write_text('python313.zip\n.\n',encoding='ascii')
        for f in ('update_core.py','update_worker.py'):
            shutil.copyfile(root/'app'/f,standalone/f)
        return tx
    except Exception:
        shutil.rmtree(tx,ignore_errors=True);raise


def start_worker(root,current,new,tx):
    standalone=tx/'worker';token=secrets.token_hex(32)
    env=os.environ.copy()
    for k in ('TONGCHAT_UPDATE_RESTORED','TONGCHAT_UPDATE_READY','TONGCHAT_UPDATE_TOKEN'):
        env.pop(k,None)
    return subprocess.Popen([str(standalone/'pythonw.exe'),str(standalone/'update_worker.py'),str(root),
                             str(os.getpid()),current,new.version,token],
                            cwd=standalone,env=env,creationflags=CREATE_NO_WINDOW)


class Updates(QObject):
    """Quiet discovery, verified staging, and separate user-initiated install."""
    result=Signal(str,object)
    CHECK_MS=30*60*1000

    def __init__(self,window,root,current,*,check=None,stage=None,spawn=None):
        super().__init__(window)
        self.window=window;self.root=root;self.current=current
        self.fetch=check if check is not None else lambda:load_update(RELEASE_RSA_N,current)
        self.stage=stage if stage is not None else lambda new:stage_package(root,new)
        self.spawn=spawn if spawn is not None else lambda new,tx:start_worker(root,current,new,tx)
        self.state='idle';self.new=None;self.staged=None
        self.busy=None;self.manual=False;self.closed=False;self.prompting=False
        self.startup_retry=True
        self.prompt_after_download=False
        self.ready_prompt=QTimer(self);self.ready_prompt.setSingleShot(True)
        self.ready_prompt.timeout.connect(self.maybe_prompt_ready)
        self.result.connect(self.handle)
        self.interval=QTimer(self);self.interval.setInterval(self.CHECK_MS);self.interval.timeout.connect(self.check)
        app=QApplication.instance()
        if app:app.aboutToQuit.connect(self.close)

    def start(self):
        self.interval.start()
        QTimer.singleShot(1500,self,self.check)

    def automatic(self):
        conf=getattr(self.window,'settings',None)
        return conf.value('updates/automatic',True,type=bool) if conf else True

    def paint(self,state):
        self.state=state
        self.window.update_indicator.show_state(state,self.new.version if self.new else '',
                                                unread=not self.automatic())

    def run(self,kind,work):
        if self.closed or self.busy:return
        self.busy=kind
        def background():
            try:value=work()
            except UpdateError as exc:value=exc
            except Exception:value=UpdateError('更新暂未完成，请稍后重试。')
            if self.closed:
                if kind=='stage' and isinstance(value,Path):shutil.rmtree(value,ignore_errors=True)
                return
            try:self.result.emit(kind,value)
            except RuntimeError:
                if kind=='stage' and isinstance(value,Path):shutil.rmtree(value,ignore_errors=True)
        threading.Thread(target=background,daemon=True,name='TongChatUpdate').start()

    def check(self,manual=False):
        if self.closed or self.prompting:return
        if manual:
            self.prompt_after_download=True
            if self.state=='ready' and self.staged and not self.busy:
                self.ready_prompt.start(0)
                return
        if not manual and self.prompt_after_download and self.state=='ready':return
        if self.state=='downloading':
            if manual:self.hint('正在下载并校验更新，完成后会弹出安装确认。')
            return
        if self.busy:
            if manual:self.manual=True;self.hint('正在检查更新…')
            return
        if manual:self.hint('正在检查更新…')
        self.manual=manual
        self.run('check',self.fetch)

    def maybe_prompt_ready(self):
        if self.closed or not self.prompt_after_download or self.state!='ready' or not self.staged:
            return
        # Don't raise a hidden/tray window or show the confirmation over
        # another modal. Keep the intent until the user can respond.
        if (self.prompting or self.busy or not self.window.isVisible() or self.window.isMinimized()
                or QApplication.activeModalWidget()):
            self.ready_prompt.start(500)
            return
        self.activate()

    def hint(self,text):
        self.window.statusBar().showMessage(text,4500)

    def clear_staged(self):
        if self.staged:
            shutil.rmtree(self.staged,ignore_errors=True);self.staged=None

    def begin_download(self):
        if self.closed or not self.new or self.busy:return
        new=self.new
        self.paint('downloading')
        self.run('stage',lambda:self.stage(new))

    @Slot(str,object)
    def handle(self,kind,value):
        if self.closed:
            if kind=='stage' and isinstance(value,Path):shutil.rmtree(value,ignore_errors=True)
            return
        if kind!=self.busy:return
        self.busy=None
        if kind=='stage':
            if not isinstance(value,Path):
                manual=self.prompt_after_download
                self.prompt_after_download=False
                self.paint('failed')
                if manual:self.hint('下载或校验未完成，请重新检查更新。')
                return
            self.staged=value
            self.paint('ready')
            if self.prompt_after_download:self.ready_prompt.start(0)
            return
        manual,self.manual=self.manual,False
        if isinstance(value,Exception):
            self.prompt_after_download=False
            if manual:QMessageBox.warning(self.window,'检查更新失败',str(value))
            elif self.startup_retry:
                self.startup_retry=False
                QTimer.singleShot(60000,self,self.check)
            return
        self.startup_retry=False
        if value is None:
            self.prompt_after_download=False
            self.clear_staged();self.new=None;self.paint('idle')
            if manual:QMessageBox.information(self.window,'检查更新',f'没有发现新版本。当前版本：{self.current}。')
            return
        if value!=self.new:
            self.clear_staged()
            self.new=value;self.paint('available')
        if self.state=='ready':
            if self.prompt_after_download:self.ready_prompt.start(0)
            elif manual:self.activate()
            return
        if self.automatic():self.begin_download()
        elif manual:self.activate()

    def preference_changed(self):
        if self.state in ('available','failed'):
            self.paint(self.state)
            if self.automatic() and self.state=='available' and not self.prompting:self.begin_download()

    def ask(self,title,body):
        self.prompting=True
        try:
            answer=QMessageBox.question(self.window,title,body,
                QMessageBox.StandardButton.Yes|QMessageBox.StandardButton.No,QMessageBox.StandardButton.No)
            return answer==QMessageBox.StandardButton.Yes
        finally:self.prompting=False

    def activate(self):
        if self.closed or self.prompting or not self.new:return
        if self.busy=='check':
            self.manual=True;self.hint('正在检查更新…');return
        if self.state=='downloading':
            self.hint('正在后台下载并校验更新，完成后点这里安装。');return
        if self.state in ('available','failed'):
            if self.ask('发现新版本',f'潼Chat {self.new.version} 可用。点击「下载更新」，将在后台下载并校验安装包。'):
                self.begin_download()
            else:
                self.prompt_after_download=False
            return
        if self.state!='ready' or not self.staged:return
        self.prompt_after_download=False
        self.ready_prompt.stop()
        # Always warn about the restart; unsent text in open chat panes is not persisted.
        if not self.ask('更新已就绪',f'潼Chat {self.new.version} 已下载并通过校验。\n\n点击「重启安装」后，潼Chat 将重启并安装更新。\n聊天记录会保留，请先处理尚未发送的草稿。'):
            return
        tx=self.staged
        self.paint('installing')
        try:self.spawn(self.new,tx)
        except (OSError,UpdateError):
            self.clear_staged();self.paint('failed')
            QMessageBox.warning(self.window,'未能启动安装','当前版本未改动，可点击下载图标重试。')
            return
        self.staged=None  # worker now owns the transaction
        self.window.quit_for_update()

    def close(self):
        self.closed=True;self.interval.stop();self.ready_prompt.stop();self.clear_staged()


def update_controller(window,current):
    existing=getattr(window,'_tongchat_updates',None)
    if existing:return existing
    if os.name!='nt':return None
    root=portable_root(__file__,current)
    if not root or not RELEASE_RSA_N:return None
    window._tongchat_updates=Updates(window,root,current)
    return window._tongchat_updates


def manual_update_check(window,current):
    controller=update_controller(window,current)
    if controller is None:
        QMessageBox.warning(window,'无法检查更新','当前安装不支持安全的应用内更新，请从官网下载正式安装包。')
        return None
    controller.check(True)
    return controller


def start_window(app,current,create_window):
    app._tongchat_main=create_window()
    QTimer.singleShot(0,mark_update_healthy)
    if os.environ.pop('TONGCHAT_UPDATE_RESTORED',''):
        QTimer.singleShot(0,lambda:QMessageBox.warning(app._tongchat_main,'已恢复之前的版本','更新没有完成，已恢复之前的版本。聊天记录和缓存未改动。'))
        # Wait for the first regular background check after rollback, avoiding a loop.
        ctrl=update_controller(app._tongchat_main,current)
        if ctrl:ctrl.interval.start()
        return
    ctrl=update_controller(app._tongchat_main,current)
    if ctrl:ctrl.start()
