"""Qt entry point for the in-app Windows updater."""
from __future__ import annotations
import os, secrets, shutil, subprocess, tempfile, threading
from pathlib import Path
from PySide6.QtCore import QObject, Signal, Slot, QTimer
from PySide6.QtWidgets import QApplication, QMessageBox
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

class Updates(QObject):
    done=Signal(object)
    failed_signal=Signal(str)

    def __init__(self,window,root,current):
        super().__init__(window)
        self.window=window;self.root=root;self.current=current
        self.on_success=None;self.on_error=None;self.staged=None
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

    def check(self):
        self.job(lambda:load_update(RELEASE_RSA_N,self.current),self.found,lambda _:None)

    def found(self,new):
        if not new:return
        settings=getattr(self.window,'settings',None)
        automatic=settings.value('updates/automatic',True,type=bool) if settings else True
        if not automatic and QMessageBox.question(self.window,'发现新版本',f'潼Chat {new.version} 已发布，现在下载更新？')!=QMessageBox.StandardButton.Yes:return
        self.new=new
        if hasattr(self.window,'statusBar'):
            bar=self.window.statusBar()
            if bar is not None:bar.showMessage(f'正在下载潼Chat {new.version}…')
        self.job(self.stage,self.staged_ok,self.failed)

    def stage(self):
        tx=Path(tempfile.mkdtemp(prefix='.tongchat-update-',dir=self.root.parent))
        try:
            archive=tx/'update.zip';download(self.new,archive)
            extract_update(archive,tx/'staged',self.new.version);archive.unlink()
            standalone=tx/'worker';standalone.mkdir()
            for f in (self.root/'runtime').iterdir():
                if f.is_file() and f.suffix.lower() in ('.dll','.zip','.exe','.pyd'):
                    shutil.copyfile(f,standalone/f.name)
            (standalone/'python313._pth').write_text('python313.zip\n.\n',encoding='ascii')
            for f in ('update_core.py','update_worker.py'):
                shutil.copyfile(self.root/'app'/f,standalone/f)
            return tx
        except Exception:
            shutil.rmtree(tx,ignore_errors=True);raise

    def staged_ok(self,tx):
        self.staged=tx
        # Program-owned activities (including quote forms and unsent chat) are not interrupted.
        active=getattr(self.window,'active',None)
        asked=QApplication.activeModalWidget() is not None or bool(active)
        if asked and QMessageBox.question(self.window,'更新已就绪',f'潼Chat {self.new.version} 已下载。现在重启安装更新？')!=QMessageBox.StandardButton.Yes:
            # The next normal startup checks again. Never interrupt a user task.
            shutil.rmtree(tx,ignore_errors=True);self.staged=None
            return
        try:
            standalone=tx/'worker';token=secrets.token_hex(32)
            restored_env=os.environ.copy();restored_env.pop('TONGCHAT_UPDATE_RESTORED',None)
            subprocess.Popen([str(standalone/'pythonw.exe'),str(standalone/'update_worker.py'),str(self.root),
                              str(os.getpid()),self.current,self.new.version,token],
                             cwd=standalone,env=restored_env,creationflags=CREATE_NO_WINDOW)
        except OSError:
            shutil.rmtree(tx,ignore_errors=True);self.staged=None;self.failed('无法启动更新程序，旧版本未改动。');return
        shutdown=getattr(self.window,'quit_for_update',None)
        if callable(shutdown):shutdown()
        else:QApplication.instance().exit(0)

    def failed(self,message):
        bar=self.window.statusBar() if hasattr(self.window,'statusBar') else None
        if bar:bar.clearMessage()
        QMessageBox.warning(self.window,'更新未完成',message)

def start_update_check(window,current):
    """Call once after constructing/showing the real app window."""
    if os.name!='nt':return None
    QTimer.singleShot(0,mark_update_healthy)
    if os.environ.pop('TONGCHAT_UPDATE_RESTORED',''):
        QTimer.singleShot(0,lambda:QMessageBox.warning(window,'已恢复之前的版本','新版本未能正常启动，已恢复之前的版本。聊天记录和缓存未改动。'))
        return None
    root=portable_root(__file__,current)
    if not root or not RELEASE_RSA_N:return None
    if getattr(window,'_tongchat_updates',None):return window._tongchat_updates
    window._tongchat_updates=Updates(window,root,current)
    QTimer.singleShot(750,window._tongchat_updates.check)
    return window._tongchat_updates
