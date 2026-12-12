#!/usr/bin/env python3
from pathlib import Path
from zipfile import ZipFile
from copy import copy
import hashlib, struct
work=Path(__file__).resolve().parent.parent
base=work/'baseline.apk'
with base.open('rb') as f:
    assert hashlib.file_digest(f,'sha256').hexdigest()=='c2a049ff374015634c5508f390e917bcc0ac88f21ce6a422d260badd6bd19940'

def manifest(raw):
    b=bytearray(raw); pos=8; codes=[]; names=[]; pool=None
    while pos<len(b):
        kind, head, length=struct.unpack_from('<HHI',b,pos)
        assert length>=head>=8 and pos+length<=len(b)
        if kind==1:pool=(pos,head,length)
        if kind==0x0180: resources=struct.unpack_from('<'+'I'*((length-head)//4),b,pos+head)
        if kind==0x0102:
            _,_,start,width,n,*_=struct.unpack_from('<IIHHHHHH',b,pos+16)
            for i in range(n):
                at=pos+16+start+i*width
                _,id,raw_idx,_,_,dtype,value=struct.unpack_from('<IIIHBBI',b,at)
                if id<len(resources) and resources[id]==0x0101021b:
                    assert width==20 and dtype==0x10 and value==50
                    codes.append(at+16)
                if id<len(resources) and resources[id]==0x0101021c:
                    assert width==20 and dtype==3 and raw_idx in (value,0xffffffff)
                    names.append(value)
        pos+=length
    assert len(codes)==len(names)==1
    struct.pack_into('<I',b,codes[0],51)
    pos,head,length=pool
    count, styles, flags, strings, style_start=struct.unpack_from('<IIIII',b,pos+8)
    assert styles==0 and style_start==0
    s=struct.unpack_from('<I',b,pos+head+4*names[0])[0]
    wire=lambda value: (bytes((len(value),len(value)))+value.encode()+b'\0') if flags&0x100 else (struct.pack('<H',len(value))+value.encode('utf-16le')+b'\0\0')
    old,new=wire('2.0.36'),wire('2.0.37')
    at=pos+strings+s
    assert len(old)==len(new) and b[at:at+len(old)]==old
    b[at:at+len(old)]=new
    assert len(b)==len(raw)
    return bytes(b)

patched={'classes.dex',*(f'classes{i}.dex' for i in range(2,7))}
result=work/'TongChat-2.0.37-staged-unsigned.apk'
with ZipFile(base) as src, ZipFile(work/'compiled.apk') as compiled, ZipFile(result,'w') as out:
    for entry in src.infolist():
        name=entry.filename
        if name.startswith('META-INF/'): continue
        raw=src.read(entry)
        if name=='AndroidManifest.xml': raw=manifest(raw)
        if name in patched: raw=compiled.read(name)
        out.writestr(copy(entry),raw)
with ZipFile(base) as src, ZipFile(result) as out:
    assert out.testzip() is None
    assert {n for n in src.namelist() if not n.startswith('META-INF/')}==set(out.namelist())
    delta={n for n in out.namelist() if src.read(n)!=out.read(n)}
    assert delta==patched|{'AndroidManifest.xml'},delta
print(result)
print('Changed contents:',', '.join(sorted(delta)))
