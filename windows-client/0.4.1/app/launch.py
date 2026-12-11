"""GUI launcher: fail visibly rather than disappearing on a Python exception."""
import ctypes, os, sys, traceback
from pathlib import Path
try:
    from main import run
    run()
except Exception:
    try:
        log=Path(os.environ['LOCALAPPDATA'])/'TongChatNative'/'startup-error.txt'
        log.parent.mkdir(parents=True,exist_ok=True)
        log.write_text(traceback.format_exc(),encoding='utf-8')
        message='潼Chat 无法启动。请双击 TongChat-Debug.cmd 查看具体错误。'
        if sys.platform=='win32':ctypes.windll.user32.MessageBoxW(None,message,'潼Chat',0x10)
    except Exception:pass
    raise

