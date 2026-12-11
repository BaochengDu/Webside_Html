"""Preserve all unrelated original entries; change only patched DEXes and append local tool assets."""
import hashlib,struct
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
from copy import copy
ROOT=Path(__file__).resolve().parent
base=ROOT/'base.apk'
assert hashlib.file_digest(base.open('rb'),'sha256').hexdigest()=='048372e63c8d94b5d62662277fb2d6b8d5ab884651748364a88145c2bd42b117'
def manifest(raw):
    b=bytearray(raw);pos=8;codes=[];names=[];pool=None
    while pos<len(b):
        kind,head,length=struct.unpack_from('<HHI',b,pos)
        assert length>=head>=8 and pos+length<=len(b)
        if kind==1:pool=(pos,head,length)
        if kind==0x0180: resources=struct.unpack_from('<'+'I'*((length-head)//4),b,pos+head)
        if kind==0x0102:
            _,_,start,width,n,*_=struct.unpack_from('<IIHHHHHH',b,pos+16)
            for ix in range(n):
                at=pos+16+start+ix*width
                _,id,raw_idx,_,_,dtype,value=struct.unpack_from('<IIIHBBI',b,at)
                if id<len(resources) and resources[id]==0x0101021b:
                    assert width==20 and dtype==0x10 and value==31
                    codes.append(at+16)
                if id<len(resources) and resources[id]==0x0101021c:
                    assert width==20 and dtype==3 and raw_idx in (value,0xffffffff)
                    names.append(value)
        pos+=length
    assert len(codes)==len(names)==1
    struct.pack_into('<I',b,codes[0],32)
    pos,head,length=pool
    count,styles,flags,strings,style_start=struct.unpack_from('<IIIII',b,pos+8)
    assert styles==0 and style_start==0
    index=struct.unpack_from('<I',b,pos+head+4*names[0])[0]
    wire=lambda s:(bytes((len(s),len(s)))+s.encode()+b'\0') if flags&0x100 else (struct.pack('<H',len(s))+s.encode('utf-16le')+b'\0\0')
    old,new=wire('2.0.17'),wire('2.0.18')
    at=pos+strings+index; assert b[at:at+len(old)]==old and len(old)==len(new)
    b[at:at+len(old)]=new
    return bytes(b)
patched={'classes.dex','classes2.dex','classes3.dex','assets/offline/arcade/native-ranking.js'}
with ZipFile(base) as src, ZipFile(ROOT/'unsigned.apk','w') as out:
    for entry in src.infolist():
        n=entry.filename
        if n.startswith('META-INF/'):continue
        raw=src.read(entry)
        if n=='AndroidManifest.xml':raw=manifest(raw)
        elif n.endswith('/arcade/native-ranking.js'):raw=(ROOT/'rank-native.js').read_bytes()
        elif n in patched:raw=(ROOT/'patched/build/apk'/n).read_bytes()
        out.writestr(copy(entry),raw)
    out.writestr('classes6.dex',(ROOT/'addon/classes.dex').read_bytes(),compress_type=ZIP_DEFLATED)
    for p in sorted((ROOT/'meeting').iterdir()):out.writestr('assets/meeting/'+p.name,p.read_bytes(),compress_type=ZIP_DEFLATED)
with ZipFile(base) as src, ZipFile(ROOT/'unsigned.apk') as out:
    assert out.testzip() is None
    assert all(src.read(n)==out.read(n) for n in src.namelist() if not n.startswith('META-INF/') and n not in patched|{'AndroidManifest.xml'})
    assert not any(n.endswith('.java') or n.endswith('.smali') for n in out.namelist())
