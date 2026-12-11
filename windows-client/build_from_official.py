"""Build a fresh Windows x64 portable package with official vendor dependencies.

Usage: python build_from_official.py <deps-directory> <pypdf-site-directory> <output.zip>
See packaging notes for version-pinned downloads. pefile must be importable.
"""
import hashlib
import re
import sys
from collections import defaultdict
from contextlib import ExitStack
from pathlib import Path, PurePosixPath
from zipfile import ZipFile, ZIP_DEFLATED
import pefile

def imports(data):
    imagem = pefile.PE(data=data, fast_load=True)
    try:
        imagem.parse_data_directories(directories=[1, 13])
        return {x.dll.decode('ascii').lower()
                for table in ('DIRECTORY_ENTRY_IMPORT','DIRECTORY_ENTRY_DELAY_IMPORT')
                for x in getattr(imagem,table,[])}
    finally:
        imagem.close()

def main():
    root = Path(__file__).resolve().parent
    deps, extra, output = map(Path, sys.argv[1:])
    code = (root/'build_windows.py').read_text(encoding='utf-8')
    # Reuse the original pair of exact launcher templates only; never execute
    # its legacy "extract existing portable ZIP" process.
    import ast
    bats=next(ast.literal_eval(node.value) for node in ast.parse(code).body
              if isinstance(node,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='BATS' for t in node.targets))
    pfx='runtime/site-packages/'
    qt=pfx+'PySide6/'
    orig=deps/'python-3.13.11-embed-amd64.zip'
    wheels=sorted(deps.glob('*.whl')) or sorted((deps/'wheels').glob('*.whl'))
    assert len(wheels)==2 and all('6.11.3' in w.name and 'win_amd64' in w.name for w in wheels)
    assert {w.name.split('-')[0].lower() for w in wheels}=={'pyside6_essentials','shiboken6'}
    with ExitStack() as ctx:
        py=ctx.enter_context(ZipFile(orig))
        sources={'runtime/'+n:(py,n) for n in py.namelist() if not n.endswith('/')}
        for file in wheels:
            z=ctx.enter_context(ZipFile(file))
            for n in z.namelist():
                if n.endswith('/') or '.data/' in n:continue
                if '..' in PurePosixPath(n).parts or n.startswith('/'):raise ValueError(n)
                if n.startswith(('PySide6/','shiboken6/')) and (not n.endswith(('.lib','.pdb','.exp'))):
                    sources[pfx+n]=(z,n)
                if '.dist-info/licenses/' in n or ('.dist-info/' in n and PurePosixPath(n).name in ('METADATA','LICENSE')):
                    sources[pfx+n]=(z,n)
        possible=defaultdict(list)
        for n in sources:
            if n.endswith(('.dll','.exe','.pyd')):possible[PurePosixPath(n).name.lower()].append(n)
        queue={qt+n for n in ('QtCore.pyd','QtGui.pyd','QtWidgets.pyd')}
        queue|={n for n in sources if n.startswith(qt+'plugins/') and any('/'+folder+'/' in n for folder in ('platforms','styles','imageformats','iconengines')) and n.endswith('.dll')}
        queue|={n for n in sources if n.startswith(pfx+'shiboken6/') and n.endswith('.pyd')}
        queue|={n for n in sources if not n.startswith(pfx) and n.endswith(('.pyd','.dll','.exe'))}
        known=set()
        while queue:
            k=queue.pop()
            if k in known:continue
            known.add(k);a,b=sources[k];data=a.read(b)
            for d in imports(data):queue.update(n for n in possible.get(d,[]) if n not in known)
            if k.endswith('.pyd'):
                for match in re.findall(rb'PySide6\.(Qt\w+)\x00',data):
                    module=match.decode().lower()+'.pyd'
                    assert module in possible,module
                    queue.update(n for n in possible[module] if n not in known)
        if any('webengine' in n.lower() for n in known):raise RuntimeError('A browser binary entered the package')
        with ZipFile(output,'w',ZIP_DEFLATED,compresslevel=5) as out:
            for n,(a,zname) in sorted(sources.items()):
                if n.endswith('._pth') and not n.startswith(pfx):
                    out.writestr(n,'python313.zip\n.\nsite-packages\n..\\app\nimport site\n')
                elif n in known or not n.startswith(pfx) or '.dist-info/' in n or n in {
                    qt+'__init__.py',qt+'_config.py',qt+'_git_pyside_version.py',
                    pfx+'shiboken6/__init__.py',pfx+'shiboken6/_config.py',pfx+'shiboken6/_git_shiboken_module_version.py'}:
                    out.writestr(n,a.read(zname))
            for f in extra.rglob('*'):
                rel=f.relative_to(extra)
                if f.is_file() and '__pycache__' not in rel.parts and (rel.parts[0]=='pypdf' or rel.parts[0].startswith('pypdf-')):out.write(f,pfx+rel.as_posix())
            for name in ('launch.py','main.py','assets.py','games.py','native_ui.py','service.py','theme.py','tools_ui.py'):
                out.write(root/name,'app/'+name)
            for f,cmd in bats.items():out.writestr(f,cmd.replace('\n','\r\n'))
            out.write(root/'README.md','使用说明.md')
    with ZipFile(output) as out:
        ns=set(out.namelist())
        assert out.testzip() is None
        assert {'TongChat.cmd','app/launch.py','runtime/pythonw.exe',qt+'QtWidgets.pyd',qt+'plugins/platforms/qwindows.dll',
                pfx+'pypdf/__init__.py'}<=ns
        assert not any('webengine' in n.lower() or n.endswith(('.html','.js')) for n in ns)
    print(output,output.stat().st_size,hashlib.file_digest(output.open('rb'),'sha256').hexdigest())

if __name__=='__main__':main()
