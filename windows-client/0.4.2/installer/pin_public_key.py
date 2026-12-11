"""Prepare the Windows v3 updater from a verified RSA public PEM, never a private key."""
import argparse
import hashlib
import re
import subprocess
from pathlib import Path

def openssl(*arguments, public_bytes):
    return subprocess.run(['openssl',*arguments],input=public_bytes,check=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE).stdout

def read_public_key(source):
    pem=Path(source).read_bytes().strip()
    blocks=(b'PUBLIC KEY',b'RSA PUBLIC KEY')
    if not any(re.fullmatch(rb'-----BEGIN '+label+rb'-----\r?\n(?:[A-Za-z0-9+/=]{1,80}\r?\n)+-----END '+label+rb'-----',pem) for label in blocks):
        raise ValueError('Provide exactly one public-only RSA PEM block.')
    openssl('pkey','-pubin','-pubcheck','-noout',public_bytes=pem)
    modulus=openssl('rsa','-pubin','-modulus','-noout',public_bytes=pem)
    found=re.fullmatch(rb'Modulus=([0-9A-Fa-f]+)\s*',modulus)
    if not found:raise ValueError('Cannot parse RSA modulus.')
    n=int(found[1],16)
    detail=openssl('rsa','-pubin','-text','-noout',public_bytes=pem)
    exponent=re.search(rb'\bExponent:\s*([0-9]+)',detail,re.IGNORECASE)
    if n.bit_length() not in (3072,4096) or not n&1 or not exponent or exponent[1]!=b'65537':
        raise ValueError('Use a 3072- or 4096-bit RSA public key with exponent 65537.')
    der=openssl('pkey','-pubin','-pubout','-outform','DER',public_bytes=pem)
    asn=openssl('asn1parse','-inform','DER',public_bytes=der)
    if not re.search(rb'\bOBJECT\s*:\s*rsaEncryption\s*$',asn,re.MULTILINE):
        raise ValueError('Use a regular RSA key suitable for RSASSA-PKCS1-v1_5, not an RSA-PSS-only key.')
    return n, hashlib.sha256(der).hexdigest()

def pin(source,app):
    app=Path(app)
    core=app/'update_core.py'
    if "https://duyuetong.com/windows-release/latest-v3.json" not in core.read_text(encoding='utf-8'):
        raise ValueError('Wrong source tree: the Windows v3 update channel is not configured.')
    target=app/'update_key.py'
    if not re.search(r'^RELEASE_RSA_N = None$', target.read_text(encoding='utf-8'),re.MULTILINE):
        raise ValueError('Use an unpinned staging copy; this helper does not rekey a pinned client.')
    n,fingerprint=read_public_key(source)
    target.write_text(f'# Dedicated offline Windows v3 release public key. Never distribute the signer.\nRELEASE_RSA_N = {n:#x}\n',encoding='utf-8')
    return fingerprint

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('public_pem',type=Path)
    p.add_argument('--app',type=Path,required=True)
    args=p.parse_args()
    try:print('Confirmed v3 SPKI DER SHA-256:',pin(args.public_pem,args.app))
    except (OSError,ValueError,subprocess.CalledProcessError) as exc:p.error(str(exc))

if __name__=='__main__':main()
