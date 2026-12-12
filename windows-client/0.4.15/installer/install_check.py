"""Validate local, non-overlapping installer locations before writing program files."""
import ctypes
import os
import re
import sys
from pathlib import Path

def local_path(s):
    if not re.match(r'^[A-Za-z]:\\',s) or s.startswith(('\\\\','//')) or any(ord(c)<32 for c in s) or any(c in s[2:] for c in '\x00<>:"|?*'):
        raise ValueError('请选择本机磁盘上的有效文件夹。')
    pieces=s[3:].strip('\\/').replace('/','\\').split('\\')
    if not pieces or not pieces[0] or any(re.fullmatch(r'(?i)(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?',x) or not x or x in ('.','..') or x.endswith((' ','.')) for x in pieces):
        raise ValueError('不要选择磁盘根目录、系统设备或不规范的文件夹名称。')
    p=Path(s)
    k=ctypes.windll.kernel32
    kind=k.GetDriveTypeW(str(Path(p.anchor)))
    if kind!=3:raise ValueError('请选择本机固定磁盘，例如 C 盘、D 盘。')
    for q in (p,*p.parents):
        info=k.GetFileAttributesW(str(q))
        if info>=0 and info&0x400:raise ValueError('不能使用链接或重定向文件夹。')
        if q.exists() and not q.is_dir():raise ValueError('路径里的某一项不是文件夹。')
    return p

def check(program, data, old):
    from chat_data import _cache_root, _path, state_dir
    p=local_path(program);d=local_path(data); current=Path(_cache_root(_path(state_dir())))
    if p==current or p in current.parents or current in p.parents:
        raise ValueError('不能覆盖现有聊天记录目录。')
    if p==d or p in d.parents or d in p.parents:
        raise ValueError('程序目录和聊天数据目录必须分开，不能互相包含。')
    home=Path(os.environ['LOCALAPPDATA'])/'TongChatNative'
    if p==home or p in home.parents or home in p.parents:
        raise ValueError('不能把程序安装在现有聊天数据目录。')
    if p.exists() and next(p.iterdir(),None) is not None:
        prior=Path(old) if old else None
        if (prior is None or prior!=p or not all((p/x).is_file() for x in ('Uninstall.exe','app/version.txt','runtime/pythonw.exe','TongChat.cmd'))):
            raise ValueError('程序目录非空，请选择新建的子文件夹，避免覆盖其他文件。')
    return True

if __name__=='__main__':
    try:
        if len(sys.argv)==3 and sys.argv[1]=='--prefill':
            from chat_data import _cache_root, _path, state_dir
            old=os.fspath(_cache_root(_path(state_dir())))
            local_path(old)
            Path(sys.argv[2]).write_text('[Setup]\nDataDirectory='+old+'\n',encoding='utf-16')
        else:check(*sys.argv[1:]);print('OK')
    except (ValueError,OSError,KeyError,TypeError) as ex:
        print(str(ex));sys.exit(2)

