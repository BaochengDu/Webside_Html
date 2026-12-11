"""Windows-only: DPAPI fixture for unattended upgrade of actual installer EXEs."""
import hashlib
import http.cookiejar
import json
import os
from pathlib import Path
import sys
import time

import chat_data
from service import Service, protect
from update_core import MANIFEST_URL
from update_key import RELEASE_RSA_N


def snapshot(directory):
    return {str(p.relative_to(directory)):hashlib.sha256(p.read_bytes()).hexdigest()
            for p in directory.rglob('*') if p.is_file()}


def check_account(client):
    assert client.last_account()['username']=='ci_user'
    secret=next(iter(client.jar.snapshot()),None) if hasattr(client.jar,'snapshot') else next(iter(client.jar),None)
    assert secret.name=='__Host-bowen-cloud' and secret.value=='not-a-real-ci-cookie'
    assert client.get_private('ci_user','fixture')==b'This is a synthetic encrypted chat cache.'
    assert client.get_private('different_user','fixture') is None


def main():
    assert sys.platform=='win32'
    mode, work, program, expected_pin=sys.argv[1:]
    work,program=Path(work),Path(program)
    state=chat_data.state_dir()
    cache=work/'PrivateChatCache'
    audit=work/'untouched.json'
    assert Path(os.environ['LOCALAPPDATA']).resolve()==(work/'MockLocalAppData').resolve()
    assert Path(sys.executable).resolve()==(program/'runtime/python.exe').resolve()
    if mode=='seed':
        assert (program/'app/version.txt').read_bytes()==b'0.4.1\n'
        chat_data.configure(str(cache),str(program))
        old=Service()
        expires=int(time.time()+600)
        old.jar.set_cookie(http.cookiejar.Cookie(0,'__Host-bowen-cloud','not-a-real-ci-cookie',None,False,'duyuetong.com',False,False,'/',True,True,expires,False,None,None,{'HttpOnly':None},False))
        old.persist()
        old.remember_account({'username':'ci_user','nickname':'CI Fixture'})
        old.save_private('ci_user','fixture',b'This is a synthetic encrypted chat cache.')
        assert b'_rest' in protect((state/'session.dat').read_bytes(),True)
        assert (state/'last-account.dat').is_file()
        audit.write_text(json.dumps({'originalProfile':snapshot(state),'data':snapshot(cache)}),encoding='utf-8')
    elif mode=='check':
        assert (program/'app/version.txt').read_bytes()==b'0.4.2\n'
        shared=json.loads(audit.read_text(encoding='utf-8'))
        assert snapshot(state)==shared['originalProfile']
        assert snapshot(cache)==shared['data']
        assert chat_data.offline_dir(state)==cache/'offline'
        assert MANIFEST_URL=='https://duyuetong.com/windows-release/latest-v3.json'
        assert hashlib.sha256(hex(RELEASE_RSA_N).encode('ascii')).hexdigest()==expected_pin
        new=Service()
        check_account(new)
        new.persist()
        canonical=protect((state/'session.dat').read_bytes(),True)
        assert b'"rest"' in canonical and b'"_rest"' not in canonical
        check_account(Service())  # A second real DPAPI reopen, still no network.
        assert snapshot(cache)==shared['data']
    else:
        raise ValueError(mode)
    print('Native Windows',mode,'passed with disposable synthetic data only.')
if __name__=='__main__':main()
