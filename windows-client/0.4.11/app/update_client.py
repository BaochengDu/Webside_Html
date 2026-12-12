"""Qt entry point for the in-app Windows updater."""
from __future__ import annotations
import os, secrets, shutil, subprocess, tempfile, threading
from pathlib import Path
from PySide6.QtCore import QObject, Signal, Slot, QTimer, QSettings
from PySide6.QtWidgets import (QApplication, QLabel, QPushButton,
    QVBoxLayout, QHBoxLayout, QProgressBar, QSystemTrayIcon)
from dialog_chrome import Dialog as QDialog, MessageBox as QMessageBox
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


class StartupProgress(QDialog):
    def __init__(self,hide_progress,use_old):
        super().__init__();self.can_hide=False;self.disposing=False;self.hide_progress=hide_progress
        self.setWindowTitle('潼Chat 更新');self.setMinimumWidth(340);self.set_caption_close(False)
        layout=QVBoxLayout(self);layout.addWidget(QLabel('加载中，请稍后'))
        bar=QProgressBar();bar.setRange(0,0);layout.addWidget(bar)
        layout.addWidget(QLabel('更新完成后会自动打开潼Chat。'))
        actions=QHBoxLayout();layout.addLayout(actions)
        self.hide_button=QPushButton('在后台继续');self.hide_button.setEnabled(False)
        self.hide_button.clicked.connect(hide_progress);actions.addWidget(self.hide_button)
        back=QPushButton('先打开旧版');back.clicked.connect(lambda:use_old());actions.addWidget(back)
    def allow_hide(self):
        self.can_hide=True;self.hide_button.setEnabled(True);self.set_caption_close(True)
    def closeEvent(self,event):
        if self.disposing:return super().closeEvent(event)
        event.ignore()
        if self.can_hide:self.hide_progress()
    def reject(self):
        if self.disposing:return super().reject()
        if self.can_hide:self.hide_progress()


class StartupUpdates(QObject):
    result=Signal(str,object)

    def __init__(self,app,root,current,create_window,*,check=None,stage=None,spawn=None,
                 wait_ms=2000,hide_ms=6000,download_ms=180000):
        super().__init__(app)
        self.app=app;self.root=root;self.current=current;self.create_window=create_window
        self.check=check if check is not None else lambda:load_update(RELEASE_RSA_N,current)
        self.stage=stage if stage is not None else lambda new:stage_package(root,new)
        self.spawn=spawn if spawn is not None else lambda new,tx:start_worker(root,current,new,tx)
        self.wait_ms=wait_ms;self.hide_ms=hide_ms;self.download_ms=download_ms
        self.state='checking';self.progress=None;self.tray=None;self.win=None
        self.result.connect(self.handle)

    def call_in_worker(self,kind,fn):
        def work():
            try:value=fn()
            except Exception as err:
                # A path, low-level exception or partial URL isn't useful in a UI alert.
                value=err if isinstance(err,UpdateError) else False
            try:self.result.emit(kind,value)
            except RuntimeError:
                if kind=='stage' and isinstance(value,Path):shutil.rmtree(value,ignore_errors=True)
        threading.Thread(target=work,daemon=True,name='TongChatStartupUpdate').start()

    def begin(self):
        self.app.setQuitOnLastWindowClosed(False)
        QTimer.singleShot(self.wait_ms,self.check_timeout)
        self.call_in_worker('check',self.check)

    def check_timeout(self):
        if self.state=='checking':self.open_old()

    def hide_progress(self):
        if not self.progress or not self.progress.can_hide:return
        if self.tray:
            self.progress.hide();self.tray.show()
        else:self.progress.showMinimized()

    def cleanup_progress(self):
        if self.tray:self.tray.hide();self.tray.deleteLater();self.tray=None
        if self.progress:
            self.progress.disposing=True;self.progress.close();self.progress.deleteLater();self.progress=None

    def open_old(self,message=''):
        if self.state not in ('checking','staging'):return
        self.state='opened'
        self.cleanup_progress()
        self.win=self.create_window()
        self.app.setQuitOnLastWindowClosed(True)
        if message:
            bar=self.win.statusBar()
            if bar is not None:bar.showMessage(message,12000)

    def slow_download(self):
        if self.state=='staging':self.open_old('更新暂未完成，已打开旧版。可以下次启动时重试。')

    @Slot(str,object)
    def handle(self,kind,value):
        if kind=='check':
            if self.state!='checking':return
            if value is None or value is False or isinstance(value,Exception):
                self.open_old();return
            self.new=value;self.state='staging'
            self.progress=StartupProgress(self.hide_progress,self.open_old)
            self.progress.show()
            if QSystemTrayIcon.isSystemTrayAvailable():
                self.tray=QSystemTrayIcon(self.app.windowIcon(),self)
                self.tray.setToolTip('潼Chat 正在更新')
                def restore(reason):
                    if self.progress and reason in (QSystemTrayIcon.ActivationReason.Trigger,QSystemTrayIcon.ActivationReason.DoubleClick):
                        self.progress.showNormal();self.progress.raise_();self.progress.activateWindow()
                self.tray.activated.connect(restore)
            QTimer.singleShot(self.hide_ms,self.progress,self.progress.allow_hide)
            QTimer.singleShot(self.download_ms,self.slow_download)
            self.call_in_worker('stage',lambda:self.stage(value))
            return
        if kind!='stage':return
        if self.state!='staging':
            if isinstance(value,Path):shutil.rmtree(value,ignore_errors=True)
            return
        if not isinstance(value,Path):
            self.open_old('更新没有完成，已打开旧版。');return
        try:self.spawn(self.new,value)
        except OSError:
            shutil.rmtree(value,ignore_errors=True)
            self.open_old('无法启动更新，已打开旧版。');return
        self.state='installing';self.cleanup_progress();self.app.exit(0)


def start_window(app,current,create_window):
    # The detached updater needs the first real window to acknowledge launch;
    # do not preflight again during a just installed or restored run.
    restored=os.environ.get('TONGCHAT_UPDATE_RESTORED')
    handoff=os.environ.get('TONGCHAT_UPDATE_READY')
    root=portable_root(__file__,current) if os.name=='nt' else None
    enabled=QSettings('TongChat','TongChatNative').value('updates/automatic',True,type=bool)
    if not root or not RELEASE_RSA_N or handoff or restored or not enabled:
        app._tongchat_main=create_window()
        if not enabled and not handoff and not restored:start_update_check(app._tongchat_main,current)
        else:
            QTimer.singleShot(0,mark_update_healthy)
            if os.environ.pop('TONGCHAT_UPDATE_RESTORED',''):
                QTimer.singleShot(0,lambda:QMessageBox.warning(app._tongchat_main,'已恢复之前的版本','更新没有完成，已恢复之前的版本。聊天记录和缓存未改动。'))
        return
    app._tongchat_preflight=StartupUpdates(app,root,current,create_window)
    QTimer.singleShot(0,app._tongchat_preflight.begin)


class Updates(QObject):
    done=Signal(object)
    failed_signal=Signal(str)

    def __init__(self,window,root,current):
        super().__init__(window)
        self.window=window;self.root=root;self.current=current
        self.on_success=None;self.on_error=None;self.staged=None;self.manual_install=False
        self.checking=False;self.report_check=False
        self.done.connect(self.completed)
        self.failed_signal.connect(self.errored)

    def job(self,fn,on_success,on_error):
        if self.on_success is not None:return
        self.on_success=on_success;self.on_error=on_error
        def work():
            try:self.done.emit(fn())
            except UpdateError as e:self.failed_signal.emit(str(e))
            except RuntimeError as e:
                try:self.failed_signal.emit('暂时无法完成更新，旧版本可以继续使用。')
                except RuntimeError:pass
            except Exception:
                try:self.failed_signal.emit('暂时无法完成更新，旧版本可以继续使用。')
                except RuntimeError:pass
        threading.Thread(target=work,name='TongChatUpdate',daemon=True).start()

    @Slot(object)
    def completed(self,result):
        cb=self.on_success;self.on_success=None;self.on_error=None
        if cb:cb(result)

    @Slot(str)
    def errored(self,message):
        cb=self.on_error;self.on_success=None;self.on_error=None
        if cb:cb(message)

    def status(self,message='',duration=0):
        bar=self.window.statusBar() if hasattr(self.window,'statusBar') else None
        if bar is not None:
            if message:bar.showMessage(message,duration)
            else:bar.clearMessage()

    def check(self,manual=False):
        if self.on_success is not None:
            if manual:
                if self.checking:self.report_check=True
                self.status('正在检查或下载更新，请稍候。',3500)
            return
        self.checking=True;self.report_check=manual
        if manual:self.status('正在检查更新…')
        def finish_check():
            explicit=self.report_check
            self.checking=False;self.report_check=False
            if explicit:self.status()
            return explicit
        def checked(new):
            explicit=finish_check()
            if not new:
                if explicit:QMessageBox.information(self.window,'检查更新',f'没有发现新版本。当前版本：{self.current}。')
                return
            self.found(new,manual=explicit)
        def check_failed(message):
            if finish_check():QMessageBox.warning(self.window,'检查更新失败',message)
        self.job(lambda:load_update(RELEASE_RSA_N,self.current),checked,check_failed)

    def manual_check(self):
        self.check(manual=True)

    def found(self,new,manual=False):
        if not new:return
        settings=getattr(self.window,'settings',None)
        automatic=settings.value('updates/automatic',True,type=bool) if settings else True
        if manual or not automatic:
            prompt=f'潼Chat {new.version} 已发布。下载后会核验安装包，不会改动聊天记录。现在下载更新？'
            if QMessageBox.question(self.window,'发现新版本',prompt,QMessageBox.StandardButton.Yes|QMessageBox.StandardButton.No,QMessageBox.StandardButton.No)!=QMessageBox.StandardButton.Yes:
                self.status()
                return
        self.new=new;self.manual_install=manual
        self.status(f'正在下载潼Chat {new.version}…')
        self.job(self.stage,self.staged_ok,self.failed)

    def stage(self):
        return stage_package(self.root,self.new)

    def staged_ok(self,tx):
        self.staged=tx
        # Program-owned activities (including quote forms and unsent chat) are not interrupted.
        active=getattr(self.window,'active',None)
        asked=self.manual_install or QApplication.activeModalWidget() is not None or bool(active)
        if asked and QMessageBox.question(self.window,'更新已就绪',f'潼Chat {self.new.version} 已下载并通过校验。现在重启安装更新？',QMessageBox.StandardButton.Yes|QMessageBox.StandardButton.No,QMessageBox.StandardButton.No)!=QMessageBox.StandardButton.Yes:
            # The next normal startup checks again. Never interrupt a user task.
            shutil.rmtree(tx,ignore_errors=True);self.staged=None;self.status()
            return
        try:start_worker(self.root,self.current,self.new,tx)
        except OSError:
            shutil.rmtree(tx,ignore_errors=True);self.staged=None;self.failed('无法启动更新程序，旧版本未改动。');return
        shutdown=getattr(self.window,'quit_for_update',None)
        if callable(shutdown):shutdown()
        else:QApplication.instance().exit(0)

    def failed(self,message):
        self.status()
        QMessageBox.warning(self.window,'更新未完成',message)

def update_controller(window,current):
    if os.name!='nt':return None
    root=portable_root(__file__,current)
    if not root or not RELEASE_RSA_N:return None
    existing=getattr(window,'_tongchat_updates',None)
    if existing:return existing
    window._tongchat_updates=Updates(window,root,current)
    return window._tongchat_updates

def manual_update_check(window,current):
    controller=update_controller(window,current)
    if controller is None:
        QMessageBox.warning(window,'无法检查更新','当前安装不支持安全的应用内更新，请从官网下载正式安装包。')
        return None
    controller.manual_check()
    return controller

def start_update_check(window,current):
    """Call once after constructing/showing the real app window."""
    if os.name!='nt':return None
    QTimer.singleShot(0,mark_update_healthy)
    if os.environ.pop('TONGCHAT_UPDATE_RESTORED',''):
        QTimer.singleShot(0,lambda:QMessageBox.warning(window,'已恢复之前的版本','新版本未能正常启动，已恢复之前的版本。聊天记录和缓存未改动。'))
        return None
    existing=getattr(window,'_tongchat_updates',None)
    controller=update_controller(window,current)
    if controller is not None and existing is None:QTimer.singleShot(750,controller.check)
    return controller
