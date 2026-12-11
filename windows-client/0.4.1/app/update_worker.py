"""Detached installer. The running application's install tree is never its own cwd."""
from __future__ import annotations
import ctypes, os, shutil, subprocess, sys, time
from pathlib import Path
from update_core import MINIMUM, ROOTS, portable_root, version_tuple

CREATE_NO_WINDOW=0x08000000

def wait_for_exit(pid,seconds=90):
    if os.name!='nt':return False
    from ctypes import wintypes
    kernel=ctypes.WinDLL('kernel32',use_last_error=True)
    kernel.OpenProcess.argtypes=[wintypes.DWORD,wintypes.BOOL,wintypes.DWORD]
    kernel.OpenProcess.restype=wintypes.HANDLE
    kernel.WaitForSingleObject.argtypes=[wintypes.HANDLE,wintypes.DWORD]
    kernel.WaitForSingleObject.restype=wintypes.DWORD
    kernel.CloseHandle.argtypes=[wintypes.HANDLE]
    handle=kernel.OpenProcess(0x00100000,False,pid)
    if not handle:return ctypes.get_last_error()==87
    try:return kernel.WaitForSingleObject(handle,seconds*1000)==0
    finally:kernel.CloseHandle(handle)

def replace_retry(source,target,tries=30):
    for i in range(tries):
        try:source.replace(target);return
        except PermissionError:
            if i==tries-1:raise
            time.sleep(.12)

def launch(root,ready=None,token=None):
    env=os.environ.copy()
    if ready and token:
        env['TONGCHAT_UPDATE_READY']=str(ready)
        env['TONGCHAT_UPDATE_TOKEN']=token
    else:
        for k in ('TONGCHAT_UPDATE_READY','TONGCHAT_UPDATE_TOKEN'):env.pop(k,None)
        env['TONGCHAT_UPDATE_RESTORED']='1'
    return subprocess.Popen([str(root/'runtime/pythonw.exe'),str(root/'app/launch.py')],
                            env=env,cwd=root,creationflags=CREATE_NO_WINDOW)

def healthy(proc,ready,token,seconds=35):
    deadline=time.monotonic()+seconds;confirmed=False
    try:
        while proc.poll() is None and time.monotonic()<deadline:
            try:
                if ready.stat().st_size<=128 and ready.read_text('ascii')==token:
                    confirmed=True;return True
            except (OSError,UnicodeError):pass
            time.sleep(.2)
        return False
    finally:
        if not confirmed and proc.poll() is None:
            proc.terminate()
            try:proc.wait(5)
            except subprocess.TimeoutExpired:proc.kill();proc.wait(5)


def install(root,stage,backup,launcher,confirm):
    """Swap only known program entries. On any failure put all previous entries back."""
    root,stage,backup=map(Path,(root,stage,backup))
    backup.mkdir()
    moved=[];created=[]
    try:
        for item in ROOTS:
            target=root/item;new=stage/item
            if not new.exists():continue
            if target.exists():
                replace_retry(target,backup/item);moved.append(item)
            replace_retry(new,target);created.append(item)
        instance=launcher(root)
        if not confirm(instance):raise RuntimeError('new process did not acknowledge launch')
    except BaseException:
        failed=backup.parent/'failed';failed.mkdir(exist_ok=True)
        rollback_errors=[]
        for item in reversed(created):
            try:replace_retry(root/item,failed/item)
            except OSError as e:rollback_errors.append(e)
        for item in reversed(moved):
            try:replace_retry(backup/item,root/item)
            except OSError as e:rollback_errors.append(e)
        if rollback_errors:raise RuntimeError('rollback failed; retained full backups') from rollback_errors[0]
        raise

def alert(body):
    try:ctypes.windll.user32.MessageBoxW(None,body,'潼Chat 更新',0x10)
    except (OSError,AttributeError):pass

def main():
    if os.name!='nt' or len(sys.argv)!=6:return 2
    root=Path(sys.argv[1]).resolve()
    tx=Path(__file__).resolve().parent.parent
    stage=tx/'staged';backup=tx/'previous';ready=tx/'ready'
    parent=int(sys.argv[2]);old,current,token=sys.argv[3:]
    if (not portable_root(root/'app/main.py',old) or tx.parent!=root.parent or
        not tx.name.startswith('.tongchat-update-') or len(token)!=64):
        return 2
    if not wait_for_exit(parent):
        alert('更新未完成，旧版本未改动。请重新打开潼Chat。');return 3
    try:
        valid=(all((stage/x).is_file() for x in MINIMUM) and version_tuple(current)>version_tuple(old)
               and (stage/'app/version.txt').read_text('ascii')==current+'\n')
    except (OSError,ValueError,UnicodeError):valid=False
    if not valid:
        try:launch(root)
        except OSError:alert('更新包未通过检查，旧版本未改动。请重新打开潼Chat。')
        return 2
    lock=root/'.tongchat-updating'
    try: fd=os.open(lock,os.O_CREAT|os.O_EXCL|os.O_WRONLY)
    except FileExistsError:return 3
    os.close(fd)
    try:
        install(root,stage,backup,lambda r:launch(r,ready,token),lambda p:healthy(p,ready,token))
        shutil.rmtree(backup,ignore_errors=True)
        return 0
    except (OSError,RuntimeError):
        if portable_root(root/'app/main.py',old):
            try:launch(root)
            except OSError:alert('更新未完成，已恢复之前的版本。请重新打开潼Chat。')
        else:
            alert('更新未完成，程序文件的备份已保留。聊天记录和缓存未被改动。')
        return 4
    finally:
        lock.unlink(missing_ok=True)

if __name__=='__main__':raise SystemExit(main())
