"""Emit a v2 manifest from a build ZIP. The key file must live outside the repo."""
import argparse
import base64
import hashlib
import json
import subprocess
from pathlib import Path

def encoded(data):
    return base64.urlsafe_b64encode(data).rstrip(b'=').decode('ascii')

def sign(manifest, key):
    payload=json.dumps(manifest,sort_keys=True,separators=(',',':')).encode('utf-8')
    signature=subprocess.check_output(['openssl','dgst','-sha256','-sign',str(key)],input=payload)
    return {'payload':encoded(payload),'signature':encoded(signature)}

def main():
    options=argparse.ArgumentParser(description=__doc__)
    options.add_argument('version')
    options.add_argument('package',type=Path)
    options.add_argument('out',type=Path)
    options.add_argument('--key',type=Path,required=True)
    args=options.parse_args()
    from update_core import parse_manifest, urls_for
    from update_key import RELEASE_RSA_N
    with args.package.open('rb') as stream:
        digest=hashlib.file_digest(stream,'sha256').hexdigest()
    manifest=dict(version=args.version,package=urls_for(args.version)[1],size=args.package.stat().st_size,sha256=digest,product='TongChat Windows x64')
    envelope=(json.dumps(sign(manifest,args.key),indent=2)+'\n').encode('utf-8')
    parse_manifest(envelope,RELEASE_RSA_N)
    with args.out.open('xb') as stream:
        stream.write(envelope)
if __name__=='__main__':
    main()
