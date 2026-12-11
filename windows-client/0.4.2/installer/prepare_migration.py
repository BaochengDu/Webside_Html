"""Stage the manual Windows v3 migration installer from the exact approved release base."""
import argparse
import hashlib
import importlib
from pathlib import Path
import re
import shutil
from zipfile import ZipFile

from pin_public_key import pin, read_public_key

SOURCE=Path(__file__).resolve().parent.parent
BASE_SHA='28ed09bfbbd58df6627a0a95d740add489cacd1b1c75f897e9fa081a951933b0'

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--base',type=Path,required=True)
    p.add_argument('--public-pem',type=Path,required=True)
    p.add_argument('--fingerprint',required=True,help='Signer-confirmed SHA-256 of SPKI DER')
    p.add_argument('--out',type=Path,required=True,help='New staging directory on a drive with ample space')
    args=p.parse_args()
    public,fingerprint=read_public_key(args.public_pem)
    if args.fingerprint.strip().lower()!=fingerprint:p.error('Public key does not match the confirmed fingerprint.')
    with args.base.open('rb') as stream:
        if hashlib.file_digest(stream,'sha256').hexdigest()!=BASE_SHA:p.error('0.4.1 base SHA-256 does not match.')
    with ZipFile(args.base) as baseline:
        previous=re.search(rb'^RELEASE_RSA_N = (0x[0-9a-f]+)$',baseline.read('app/update_key.py'),re.MULTILINE)
    if not previous or int(previous[1],16)==public:
        p.error('The migration requires a v3 key different from the official v2 public key.')
    out=args.out.resolve()
    out.mkdir()
    for directory, suffixes in {'app':('.py','.txt'),'installer':('.py','.nsi','.md','._pth')}.items():
        target=out/directory;target.mkdir()
        for f in sorted((SOURCE/directory).iterdir()):
            if f.is_file() and f.suffix in suffixes:
                shutil.copyfile(f,target/f.name)
    pin(args.public_pem,out/'app')
    # Unpack only safe update package roots with the actual application parser.
    import sys
    sys.path.insert(0,str(out/'app'))
    importlib.invalidate_caches()
    from update_core import extract_update
    installer=out/'installer'
    payload=extract_update(args.base,installer/'payload','0.4.1')
    assert (out/'app'/'version.txt').read_bytes()==b'0.4.2\n'
    for f in (out/'app').iterdir():
        if f.is_file():shutil.copyfile(f,payload/'app'/f.name)
    shutil.copyfile(payload/'TongChat.ico',installer/'TongChat.ico')
    print('Staged installer at',installer)
    print('V3 public fingerprint:',fingerprint)
    print('Run NSIS launcher.nsi, then setup-r2.nsi, after make_header.py.')
if __name__=='__main__':main()
