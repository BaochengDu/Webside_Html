"""Prepare, sign offline, or verify and attach a Windows v3 manifest signature."""
import argparse
import base64
import hashlib
import json
import re
import subprocess
from pathlib import Path
from zipfile import ZipFile

def encoded(data):
    return base64.urlsafe_b64encode(data).rstrip(b'=').decode('ascii')

def main():
    options=argparse.ArgumentParser(description=__doc__)
    options.add_argument('version')
    options.add_argument('package',type=Path)
    options.add_argument('out',type=Path)
    op=options.add_mutually_exclusive_group(required=True)
    op.add_argument('--key',type=Path,help='Offline signer only; do not transfer a private key.')
    op.add_argument('--prepare-payload',action='store_true',help='Write exact canonical bytes for an offline signer.')
    op.add_argument('--attach-signature',type=Path,help='Verify and attach an externally produced raw signature.')
    args=options.parse_args()
    from update_core import parse_manifest, urls_for
    from update_key import RELEASE_RSA_N
    if not isinstance(RELEASE_RSA_N,int):options.error('Pin the independently verified Windows v3 public key before signing.')
    if args.package.name!=f'TongChat-Windows-x64-{args.version}.zip':options.error('Package filename does not match this version.')
    with ZipFile(args.package) as package:
        code=package.read('app/update_key.py')
        match=re.search(rb'^RELEASE_RSA_N = (0x[0-9a-f]+)$',code,re.MULTILINE)
        if not match or int(match[1],16)!=RELEASE_RSA_N:
            options.error('Packaged app must preserve the v3 trust pin.')
        if b'https://duyuetong.com/windows-release/latest-v3.json' not in package.read('app/update_core.py'):
            options.error('Packaged app must preserve the v3 channel.')
        if package.read('app/version.txt')!=(args.version+'\n').encode('ascii'):
            options.error('Packaged app version must match the manifest.')
    with args.package.open('rb') as stream:
        digest=hashlib.file_digest(stream,'sha256').hexdigest()
    manifest=dict(version=args.version,package=urls_for(args.version)[1],size=args.package.stat().st_size,sha256=digest,product='TongChat Windows x64')
    payload=json.dumps(manifest,sort_keys=True,separators=(',',':')).encode('utf-8')
    if args.prepare_payload:
        data=payload
    else:
        if args.attach_signature:signature=args.attach_signature.read_bytes()
        else:
            signature=subprocess.check_output(['openssl','dgst','-sha256','-sign',str(args.key)],input=payload)
        envelope={'payload':encoded(payload),'signature':encoded(signature)}
        data=(json.dumps(envelope,indent=2)+'\n').encode('utf-8')
        parse_manifest(data,RELEASE_RSA_N)
    with args.out.open('xb') as stream:
        stream.write(data)
if __name__=='__main__':
    main()
