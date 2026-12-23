#!/usr/bin/env python3
"""Build an *unsigned* precisely patched candidate from the exact official artifact.
A pinned native chat-menu patch plus three game assets; no signing or developer secrets required.
Use original signing custody and Android build-tools zipalign/apksigner separately.
"""
from pathlib import Path
import hashlib, struct, zipfile, sys, re
from patch_chat_retry_tile import patch as patch_chat_retry_tile
BASE_SHA = 'fd3bb5ac70b9c3e67c9c6df4c10dc3903ca94416722bffdf6f6570f4cd510a66'
expected_assets={f'assets/preview-hub/online-games.{e}' for e in ('mjs','css','html')}
base=Path('official-2.0.59.apk')
out=Path('TongChat-Android-2.0.60-UNSIGNED-UNALIGNED.apk')
overlay=Path('merged')
assert hashlib.sha256(base.read_bytes()).hexdigest()==BASE_SHA

def u16(b,i):return struct.unpack_from('<H',b,i)[0]
def u32(b,i):return struct.unpack_from('<I',b,i)[0]
def parse_manifest(b):
    typ,hs,size=struct.unpack_from('<HHI',b,0)
    assert typ==3 and size==len(b)
    pos=hs; pool=None; strings=[]; starts=[]
    while pos<size:
        typ,head,z=struct.unpack_from('<HHI',b,pos)
        assert z>=head>=8 and pos+z<=size
        if typ==1:
            count,stylecnt,flags,ss,styles=struct.unpack_from('<IIIII',b,pos+8)
            assert not (flags & 0x100), 'Expected UTF-16 pool'
            for i in range(count):
                off=pos+ss+u32(b,pos+head+i*4)
                n=u16(b,off); assert not n&0x8000
                start=off+2; end=start+n*2
                assert b[end:end+2]==b'\0\0'
                strings.append(b[start:end].decode('utf-16le'))
                starts.append((start,end))
            pool=pos
        elif typ==0x102:
            assert pool is not None
            ext=pos+head
            ns,name,attrStart,attrSize,attrCount=struct.unpack_from('<IIHHH',b,ext)
            if strings[name]=='manifest':
                assert attrSize==20
                attrs={}
                for i in range(attrCount):
                    at=ext+attrStart+i*attrSize
                    ns,idx,raw,valSize,res0,dtype,val=struct.unpack_from('<IIIHBBI',b,at)
                    assert valSize==8
                    attrs[strings[idx]]=(at,raw,dtype,val)
                return strings,starts,attrs
        pos+=z
    raise ValueError('No manifest start tag')
def patch_manifest(b):
    strings,starts,attrs=parse_manifest(b)
    at,raw,dtype,val=attrs['versionCode']; assert dtype==0x10 and val==73
    n_at,n_raw,n_dtype,n_val=attrs['versionName'];assert n_dtype==3 and strings[n_val]=='2.0.59'
    assert n_raw==n_val or n_raw==0xffffffff
    assert strings[attrs['package'][3]]
    name_start,name_end=starts[n_val]
    result=bytearray(b)
    struct.pack_into('<I',result,at+16,74)
    result[name_start:name_end]='2.0.60'.encode('utf-16le')
    ss,starts,aa=parse_manifest(result)
    assert aa['versionCode'][3]==74 and ss[aa['versionName'][3]]=='2.0.60'
    assert {k:v for k,v in attrs.items() if k!='versionCode'}=={k:v for k,v in aa.items() if k!='versionCode'}
    assert len(b)==len(result)
    print('Manifest validated:',ss[aa['package'][3]],ss[aa['versionName'][3]],aa['versionCode'][3])
    return bytes(result)
def signature(name):
    return bool(re.match(r'^META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC)|SIG-[^/]+)$',name,re.I))

changed=set()
with zipfile.ZipFile(base) as z, zipfile.ZipFile(out,'w',allowZip64=False) as dst:
    for i in z.infolist():
        if signature(i.filename):
            print('Removing old signature metadata:',i.filename);continue
        data=z.read(i)
        if i.filename=='AndroidManifest.xml':
            data=patch_manifest(data);changed.add(i.filename)
        elif i.filename=='classes3.dex':
            data=patch_chat_retry_tile(data);changed.add(i.filename)
        elif i.filename in expected_assets:
            data=(overlay/i.filename).read_bytes();changed.add(i.filename)
        dst.writestr(i,data)
    dst.comment=z.comment
assert changed==expected_assets|{'AndroidManifest.xml','classes3.dex'}
with zipfile.ZipFile(base) as src,zipfile.ZipFile(out) as dst:
    assert dst.testzip() is None
    assert set(dst.namelist())=={x for x in src.namelist() if not signature(x)}
    actual={x for x in dst.namelist() if src.read(x)!=dst.read(x)}
    assert actual==changed,actual
    assert all(src.getinfo(x).compress_type==dst.getinfo(x).compress_type for x in dst.namelist())
print('Verified content changes only:',', '.join(sorted(changed)))
print('UNSIGNED/UNALIGNED:',out,hashlib.sha256(out.read_bytes()).hexdigest())
