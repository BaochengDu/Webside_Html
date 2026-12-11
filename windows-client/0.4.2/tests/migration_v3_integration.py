"""One-time migration then cryptographically valid higher update; disposable key only."""
from argparse import ArgumentParser
import hashlib
import http.cookiejar
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
from types import SimpleNamespace
from unittest.mock import patch
from zipfile import ZipFile

SRC=Path(__file__).resolve().parent.parent

def run(*args,**kw):
    return subprocess.run(args,check=True,**kw)

def import_old(install, archive):
    old=install/'prior_service.py'
    with ZipFile(archive) as base:old.write_bytes(base.read('app/service.py'))
    spec=importlib.util.spec_from_file_location('prior_service',old)
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
    return m

class WinOS:
    name='nt'
    def __getattr__(self,key):return getattr(os,key)

def profile_test(temp, staged, archive):
    import chat_data, service
    old=import_old(temp,archive)
    home=temp/'LocalAppData';state=home/'TongChatNative'
    install=temp/'app-installed';install.mkdir()
    for name in ('Uninstall.exe','app/version.txt','runtime/pythonw.exe','TongChat.cmd'):
        entry=install/name;entry.parent.mkdir(parents=True,exist_ok=True);entry.write_bytes(b'old installer fixture')
    with ZipFile(archive) as official_old:
        assert b"QSettings('TongChat','TongChatNative')" in official_old.read('app/main.py')
    assert "QSettings('TongChat','TongChatNative')" in (staged/'app/main.py').read_text()
    cached=temp/'existing chat folder'
    def private_blob(raw,decrypt=False):
        fixture=b'unique mock Windows profile\0'
        if decrypt:
            if not raw.startswith(fixture):raise OSError('wrong Windows profile')
            return raw[len(fixture):]
        return fixture+raw

    with patch.dict(os.environ, {'LOCALAPPDATA':str(home)}):
        chat_data.configure(str(cached),str(install))
        with patch.object(old,'os',WinOS()), patch.object(old,'protect',private_blob):
            service_old=old.Service()
            token=http.cookiejar.Cookie(0,'__Host-bowen-cloud','synthetic-valid-cookie',None,False,'duyuetong.com',False,False,'/',True,True,int(time.time()+600),False,None,None,{},False)
            service_old.jar.set_cookie(token)
            service_old.persist()
            service_old.remember_account({'username':'tester','nickname':'Fixture owner'})
            service_old.save_private('tester','chat',b'private encrypted fixture cache')

        extra=state/'session.json'
        extra.write_bytes(b'optional fixture left untouched')
        write_snapshot=lambda base:{p.relative_to(base):p.read_bytes() for p in base.rglob('*') if p.is_file()}
        before=write_snapshot(state);cached_before=write_snapshot(cached)
        # Verify the test really simulates pre-migration Cookie.__dict__ records.
        old_records=json.loads(private_blob(before[Path('session.dat')],True))
        assert '_rest' in old_records[0] and 'rest' not in old_records[0]
        assert Path(chat_data.state_dir())==state and cached_before
        exe_env=os.environ|{'PYTHONPATH':str(staged/'app')}
        # The installer calls this validator after reading the saved cache path.
        # Adapt only Win32 filesystem calls, keeping its original path isolation logic.
        spec=importlib.util.spec_from_file_location('installer_check',staged/'installer/install_check.py')
        check=importlib.util.module_from_spec(spec);spec.loader.exec_module(check)
        assert chat_data._cache_root(chat_data._path(state))==cached
        with patch.object(check,'local_path',chat_data._path):
            assert check.check(str(install),str(cached),str(install))
            try:check.check(str(state),str(cached),str(install))
            except ValueError:pass
            else:raise AssertionError('installer accepted the credential directory')
        # Same program folder, as in NSIS's File section. Use the exact new app code.
        shutil.copytree(staged/'app',install/'app',dirs_exist_ok=True)
        run(sys.executable,str(staged/'app/chat_data.py'),'--configure','--data-dir',str(cached),'--install-dir',str(install),env=exe_env)
        assert write_snapshot(state)==before and write_snapshot(cached)==cached_before

        def account_exchange(opener,req,raw,timeout):
            jar=next(h.cookiejar for h in opener.handlers if hasattr(h,'cookiejar'))
            jar.add_cookie_header(req)
            if req.get_header('Cookie')!='__Host-bowen-cloud=synthetic-valid-cookie':
                raise service.ServiceError('请登录潼Chat。',401)
            return {'username':'tester','nickname':'Fixture owner'}
        with patch.object(service,'os',WinOS()), patch.object(service,'protect',private_blob):
            client=service.Service();client._exchange=account_exchange
            assert client.last_account()['username']=='tester'
            assert client.get_private('tester','chat')==b'private encrypted fixture cache'
            assert client.get_private('other','chat') is None
            assert client.account()['username']=='tester'
            assert write_snapshot(state)==before and write_snapshot(cached)==cached_before
            client.persist()
            cookies=json.loads(private_blob((state/'session.dat').read_bytes(),True))
            assert 'rest' in cookies[0] and '_rest' not in cookies[0]
            normalized=service.Service()
            normalized._exchange=account_exchange
            assert normalized.last_account()['username']=='tester'
            assert normalized.account()['username']=='tester'
            cookies[0]['expires']=int(time.time()-100)
            (state/'session.dat').write_bytes(private_blob(json.dumps(cookies).encode()))
            expired=service.Service();expired._exchange=account_exchange
            assert expired.last_account() is None
            try:expired.account()
            except service.ServiceError as e:assert e.status==401
            else:raise AssertionError('expired cookie treated as valid')
            assert expired.get_private('tester','chat')==b'private encrypted fixture cache'
    print('Same-profile login/current folder/custom data retained; expired cookie needs relogin without loss of cache.')

def crypto_test(temp,staged,key,archive):
    import update_client, update_core, update_worker
    from update_key import RELEASE_RSA_N
    from update_core import MINIMUM
    release='0.4.3'
    updater=staged/'installer'
    program={n:b'old formula\n' for n in MINIMUM}
    for f in ('update_core.py','update_worker.py','update_client.py','update_key.py'):
        program['app/'+f]=(staged/'app'/f).read_bytes()
    program['app/version.txt']=b'0.4.2\n'
    package=temp/f'TongChat-Windows-x64-{release}.zip'
    payload=temp/'manifest.payload'
    signature=temp/'manifest.sig'
    manifest=temp/'latest-v3.json'
    with ZipFile(package,'w') as z:
        for n, b in program.items():
            if n=='app/version.txt':b=b'0.4.3\n'
            if n=='app/main.py':b=b'new formula\n'
            z.writestr(n,b)
    env=os.environ|{'PYTHONPATH':str(staged/'app')}
    command=(sys.executable,str(updater/'sign_manifest.py'),release,str(package))
    run(*command,str(payload),'--prepare-payload',env=env)
    run('openssl','dgst','-sha256','-sign',str(key),'-out',str(signature),str(payload))
    run(*command,str(manifest),'--attach-signature',str(signature),env=env)
    raw=manifest.read_bytes()
    selected=update_core.parse_manifest(raw,RELEASE_RSA_N,'0.4.2')
    assert selected.version=='0.4.3'
    assert update_core.parse_manifest(raw,RELEASE_RSA_N,'0.4.3') is None
    with ZipFile(archive) as official_old:
        v2_code=official_old.read('app/update_key.py').decode()
    import re
    v2=int(re.search(r'^RELEASE_RSA_N = (0x[0-9a-f]+)$',v2_code,re.M)[1],16)
    for blob, public in ((raw,v2),(raw,None),(raw.replace(b'"signature": "',b'"signature": "A'),RELEASE_RSA_N)):
        try:update_core.parse_manifest(blob,public,'0.4.2')
        except update_core.UpdateError:pass
        else:raise AssertionError('wrong or missing trust unexpectedly accepted')

    fetched=[]
    class FileResponse:
        def __init__(self,path,url):
            self.source=path.open('rb');self.headers={'Content-Length':str(path.stat().st_size)}
            self.url=url
        def read(self,count):return self.source.read(count)
        def geturl(self):return self.url
        def __enter__(self):return self
        def __exit__(self,*exc):self.source.close()
    def open_url(req,timeout):
        url=req.full_url;fetched.append(url)
        path={update_core.MANIFEST_URL:manifest,selected.package:package}[url]
        return FileResponse(path,url)
    assert update_core.MANIFEST_URL.endswith('/latest-v3.json')
    opener=SimpleNamespace(open=open_url)
    got=update_core.load_update(RELEASE_RSA_N,'0.4.2',opener=opener)
    assert got==selected
    installer_dir=temp/'client-program';installer_dir.mkdir()
    for name,data in program.items():
        f=installer_dir/name;f.parent.mkdir(parents=True,exist_ok=True);f.write_bytes(data)
    outside=temp/'retained-dpapi-cookie';outside.write_bytes(b'synthetic-no-touch')
    offline=temp/'retained-cache';offline.write_bytes(b'synthetic-chat')
    stg=lambda: update_client.stage_package(installer_dir,got)
    fetch=lambda info,target: update_core.download(info,target,opener=opener)
    with patch.object(update_client,'download',fetch):
        tx=stg()
        try:update_worker.install(installer_dir,tx/'staged',tx/'previous',lambda _:object(),lambda _:False)
        except RuntimeError:pass
        else:raise AssertionError('expected rollback on rejected health acknowledgement')
        assert (installer_dir/'app/version.txt').read_bytes()==b'0.4.2\n'
        tx=stg()
        update_worker.install(installer_dir,tx/'staged',tx/'previous',lambda _:object(),lambda _:True)
        assert (installer_dir/'app/version.txt').read_bytes()==b'0.4.3\n'
        assert (installer_dir/'app/update_key.py').read_bytes()==program['app/update_key.py']
        assert outside.read_bytes()==b'synthetic-no-touch' and offline.read_bytes()==b'synthetic-chat'
    assert fetched==[update_core.MANIFEST_URL,selected.package,selected.package]
    print('V3 synthetic 0.4.2→0.4.3 signature, wrong-key rejection, stage, rollback, and successful worker install passed.')

def main():
    command=ArgumentParser(description=__doc__)
    command.add_argument('--base',type=Path,required=True)
    command.add_argument('--full-suite',action='store_true')
    args=command.parse_args()
    archive=args.base.resolve()
    with tempfile.TemporaryDirectory(prefix='tongchat-disposable-migration-',dir='/tmp') as directory:
        temp=Path(directory);private=temp/'DISPOSABLE-TEST-PRIVATE.pem';public=temp/'DISPOSABLE-TEST-PUBLIC.pem'
        run('openssl','genpkey','-algorithm','RSA','-pkeyopt','rsa_keygen_bits:3072','-out',str(private),stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        run('openssl','pkey','-in',str(private),'-pubout','-out',str(public))
        fingerprint=hashlib.sha256(subprocess.check_output(['openssl','pkey','-pubin','-in',str(public),'-outform','DER'])).hexdigest()
        sys.path.insert(0,str(SRC/'installer'))
        from pin_public_key import read_public_key
        try:read_public_key(private)
        except ValueError:pass
        else:raise AssertionError('private PEM accepted by public pin tool')
        staged=temp/'staged-test-migration'
        run(sys.executable,str(SRC/'installer/prepare_migration.py'),'--base',str(archive),'--public-pem',str(public),'--fingerprint',fingerprint,'--out',str(staged))
        sys.path.insert(0,str(staged/'app'))
        profile_test(temp,staged,archive)
        crypto_test(temp,staged,private,archive)
        if args.full_suite:
            cache=temp/'font-cache';cache.mkdir()
            env=os.environ|{'PYTHONPATH':str(staged/'app')+os.pathsep+os.environ.get('PYTHONPATH',''),
                           'QT_QPA_PLATFORM':'offscreen','XDG_CACHE_HOME':str(cache)}
            run(sys.executable,'-m','unittest','discover','-s',str(SRC/'tests'),env=env)
            for name in ('smoke_account_ai.py','smoke_scroll.py','smoke_startup.py','smoke_manual_updates.py'):
                run(sys.executable,str(SRC/'tests'/name),env=env)

if __name__=='__main__':main()
