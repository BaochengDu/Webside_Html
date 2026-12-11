"""Build the Windows x64 Qt Widgets-only package from its prior official runtime and pypdf."""
import os, re, sys, shutil, hashlib
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from collections import defaultdict
import pefile

BASE=Path(sys.argv[1]).resolve()
SITE=Path(sys.argv[2]).resolve()
OUT=Path(sys.argv[3]).resolve()
ROOT=Path(__file__).resolve().parent
PFX='runtime/site-packages/'
QT=PFX+'PySide6/'
QT_PY=['QtCore.pyd','QtGui.pyd','QtWidgets.pyd']
BATS={'TongChat.cmd':r'''@echo off
setlocal
cd /d "%~dp0"
if not exist "%~dp0runtime\pythonw.exe" goto error
start "" "%~dp0runtime\pythonw.exe" "%~dp0app\launch.py"
exit /b
:error
echo Please extract the full ZIP before launching.
pause
''','TongChat-Debug.cmd':r'''@echo off
cd /d "%~dp0"
"%~dp0runtime\python.exe" -X faulthandler "%~dp0app\main.py"
pause
'''}
def imports(binary):
    p=pefile.PE(data=binary,fast_load=True)
    p.parse_data_directories(directories=[1,13])
    return {v.dll.decode().lower() for t in ('DIRECTORY_ENTRY_IMPORT','DIRECTORY_ENTRY_DELAY_IMPORT') for v in getattr(p,t,[])}
assert hashlib.file_digest(BASE.open('rb'),'sha256').hexdigest()=='dae9adab02a4d905a3426505ebd0371aff317737bbe467966a4fd10acac8b5f1'
with ZipFile(BASE) as src:
    files=src.namelist(); bins=defaultdict(list)
    for path in files:
        pp=Path(path)
        if path.startswith('runtime/') and pp.suffix in ('.pyd','.dll','.exe'):
            bins[pp.name.lower()].append(path)
    queue={QT+x for x in QT_PY}|{'runtime/python.exe','runtime/pythonw.exe'}
    queue|={p for p in files if p.startswith(QT) and any('/plugins/'+folder+'/' in p for folder in ['platforms','imageformats','styles','iconengines']) and p.endswith('.dll')}
    queue|={p for p in files if p.startswith(PFX+'shiboken6/') and p.endswith('.pyd')}
    queue|={p for p in files if p.startswith('runtime/') and not p.startswith(PFX) and p.endswith(('.pyd','.dll'))}
    live=set()
    while queue:
        path=queue.pop()
        if path in live:continue
        live.add(path)
        blob=src.read(path)
        for name in imports(blob):
            queue.update(x for x in bins.get(name,[]) if x not in live)
        for b in re.findall(rb'PySide6\.(Qt\w+)\x00',blob) if path.endswith('.pyd') else []:
            name=b.decode().lower()+'.pyd'
            assert name in bins,name
            queue.update(x for x in bins[name] if x not in live)
    assert not any('webengine' in p.lower() for p in live)
    required={QT+x for x in ['QtCore.pyd','QtGui.pyd','QtWidgets.pyd','plugins/platforms/qwindows.dll']}
    assert required<=live,required-live
    with ZipFile(OUT,'w',ZIP_DEFLATED,compresslevel=5) as out:
        for p in files:
            if p in live or p.startswith('runtime/') and not p.startswith(PFX) and not p.endswith(('.pyd','.dll','.exe')) or p in {
                QT+'__init__.py', QT+'_config.py', QT+'_git_pyside_version.py', PFX+'shiboken6/__init__.py', PFX+'shiboken6/_config.py', PFX+'shiboken6/_git_shiboken_module_version.py',
            }:
                out.writestr(p,src.read(p))
        for p in SITE.rglob('*'):
            r=p.relative_to(SITE)
            if p.is_file() and '__pycache__' not in r.parts and (r.parts[0]=='pypdf' or r.parts[0].startswith('pypdf-')):out.write(p,PFX+r.as_posix())
        for p in ROOT.glob('*.py'):
            if p.name.startswith(('build_','test_')):continue
            out.write(p,'app/'+p.name)
        for k,v in BATS.items():out.writestr(k,v.replace('\n','\r\n'))
        out.write(ROOT/'README.md','使用说明.md')
with ZipFile(OUT) as z:
    names=z.namelist()
    assert z.testzip() is None and len(set(names))==len(names)
    assert not any('webengine' in s.lower() or s.endswith(('.html','.js')) for s in names)
    assert {'app/launch.py','runtime/pythonw.exe','runtime/python313._pth',*required}<=set(names)
    print('Verified native runtime:',len(names),'entries;',OUT.stat().st_size,'bytes')
print(hashlib.file_digest(OUT.open('rb'),'sha256').hexdigest())
