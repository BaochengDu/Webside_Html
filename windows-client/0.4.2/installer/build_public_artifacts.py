"""Compile, package, and inspect the Windows v3 public build. Never reads a private key."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

HERE=Path(__file__).resolve().parent
PRODUCT='TongChat-Windows-x64'
ORIGIN=b'https://duyuetong.com/windows-release/latest-v3.json'
VERSION_PATHS={'app/version.txt','app/main.py','app/service.py'}

def run(*arguments,**kwargs):
    return subprocess.run([str(a) for a in arguments],check=True,**kwargs)

def public_hex(module):
    match=re.search(rb'^RELEASE_RSA_N = (0x[0-9a-f]+)$',module,re.MULTILINE)
    if not match:raise RuntimeError('Pinned v3 public modulus is missing.')
    return match[1]

def version_only(source,target):
    # Copy big unchanged runtime read-only together with the app.
    shutil.copytree(source,target,copy_function=os.link)
    parts={p:(target/p).read_bytes() for p in VERSION_PATHS}
    for p,b in parts.items():
        if p.endswith('version.txt'):
            assert b==b'0.4.2\n'
            updated=b'0.4.3\n'
        elif p.endswith('main.py'):
            assert b.count(b"APP_VERSION='0.4.2'")==1
            updated=b.replace(b"APP_VERSION='0.4.2'",b"APP_VERSION='0.4.3'")
        else:
            assert b.count(b'TongChat-Windows/0.4.2')==1
            updated=b.replace(b'TongChat-Windows/0.4.2',b'TongChat-Windows/0.4.3')
        path=target/p
        path.unlink()  # Hardlinked source must remain unchanged.
        path.write_bytes(updated)

def metadata(path):
    with path.open('rb') as f: digest=hashlib.file_digest(f,'sha256').hexdigest()
    return {'name':path.name,'sha256':digest,'sizeBytes':path.stat().st_size}

def verified_zip(archive,stage,base,version):
    with ZipFile(archive) as z, ZipFile(base) as original:
        assert z.testzip() is None
        names=z.namelist()
        assert len(names)==len(set(names)) and not any(n.endswith(('.pem','.key','.pyc','.pyo')) for n in names)
        assert z.read('app/version.txt')==(version+'\n').encode('ascii')
        assert ORIGIN in z.read('app/update_core.py')
        assert z.read('app/update_key.py')==(stage/'app/update_key.py').read_bytes()
        data=lambda entries:{i.filename:(i.CRC,i.file_size) for i in entries if not i.is_dir() and i.filename.startswith(('runtime/','ThirdParty/'))}
        assert data(z.infolist())==data(original.infolist())
        return {i.filename:(i.CRC,i.file_size) for i in z.infolist() if not i.is_dir()}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--base',type=Path,required=True)
    p.add_argument('--public-pem',type=Path,required=True)
    p.add_argument('--fingerprint',required=True)
    p.add_argument('--work',type=Path,required=True)
    p.add_argument('--makensis',type=Path,required=True)
    p.add_argument('--sevenzip',type=Path,required=True)
    a=p.parse_args()
    out=a.work.resolve();out.mkdir()
    stage=out/'stage';env=os.environ|{'PYTHONDONTWRITEBYTECODE':'1','PYTHONPATH':str(stage/'app')}
    run(sys.executable,HERE/'prepare_migration.py','--base',a.base.resolve(),'--public-pem',a.public_pem.resolve(),
        '--fingerprint',a.fingerprint,'--out',stage,env=env)
    installer=stage/'installer';payload=installer/'payload'
    assert ORIGIN in (payload/'app/update_core.py').read_bytes()
    modulus=public_hex((payload/'app/update_key.py').read_bytes())
    primary=out/f'{PRODUCT}-0.4.2.zip'
    next_package=out/'isolated-successor';next_package.mkdir()
    successor_zip=next_package/f'{PRODUCT}-0.4.3.zip'
    successor=out/'isolated-payload'
    version_only(payload,successor)

    def compile_setup():
        run(sys.executable,'make_header.py',cwd=installer,env=env)
        run(a.makensis.resolve(),'-V3','launcher.nsi',cwd=installer,env=env)
        run(a.makensis.resolve(),'-V3','setup-r2.nsi',cwd=installer,env=env)
        exe=out/'TongChat-Setup-x64-0.4.2.exe'
        (installer/exe.name).replace(exe)
        return exe

    def make_zip(folder,archive):
        run(sys.executable,installer/'pack_update.py',folder,archive,env=env)

    with ThreadPoolExecutor(max_workers=3) as jobs:
        exe_task=jobs.submit(compile_setup)
        updating=jobs.submit(make_zip,payload,primary)
        future=jobs.submit(make_zip,successor,successor_zip)
        exe=exe_task.result();updating.result();future.result()
    initial=verified_zip(primary,payload,a.base,'0.4.2')
    later=verified_zip(successor_zip,successor,a.base,'0.4.3')
    assert initial.keys()==later.keys()
    assert {n for n in initial if initial[n]!=later[n]}==VERSION_PATHS
    run(a.sevenzip.resolve(),'t',exe)
    with tempfile.TemporaryDirectory(prefix='inspect-exe-',dir=out) as verify:
        run(a.sevenzip.resolve(),'x',f'-o{verify}',exe,stdout=subprocess.DEVNULL)
        for f in ('version.txt','main.py','service.py','chat_data.py','update_core.py','update_client.py','update_key.py','update_worker.py','ai_chat.py'):
            source=(payload/'app'/f).read_bytes()
            assert any(c.is_file() and c.read_bytes()==source for c in Path(verify).rglob(f)),f
        assert any(p.is_file() and p.read_bytes()[:2]==b'MZ' for p in Path(verify).rglob('潼Chat.exe'))
        assert any(p.is_file() and p.read_bytes()[:2]==b'MZ' for p in Path(verify).rglob('pythonw.exe'))
    public_source=out/'windows-client'/'0.4.2'
    for part in ('app','installer','tests'):
        source=stage/part if part=='app' else HERE.parent/part
        destination=public_source/part;destination.mkdir(parents=True)
        for path in sorted(source.iterdir()):
            if path.is_file() and path.suffix in ('.py','.txt','.nsi','.md','._pth','.ps1'):
                shutil.copyfile(path,destination/path.name)
    for name in ('README.md','WINDOWS-V3-MIGRATION.md'):
        shutil.copyfile(HERE.parent/name,public_source/name)
    info={'v3PublicFingerprint':a.fingerprint,'pinModulusHexSha256':hashlib.sha256(modulus).hexdigest(),
          'migrationInstaller':metadata(exe),'migrationZip':metadata(primary),'isolatedNextZip':metadata(successor_zip)}
    (out/'public-build.json').write_text(json.dumps(info,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(info,indent=2))
if __name__=='__main__':main()
