"""Upgrade the binary manifest and replace classes.dex; keep all other APK contents."""
import hashlib,struct
from pathlib import Path
from zipfile import ZipFile
from copy import copy
ROOT=Path(__file__).resolve().parent
base=ROOT/'base.apk'
assert hashlib.file_digest(base.open('rb'),'sha256').hexdigest()=='eb8ad1418f297528da3317b70c63ca909bd200dd81c5298e364a0b7f34e83d83'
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
                    assert width==20 and dtype==0x10 and value==32
                    codes.append(at+16)
                if id<len(resources) and resources[id]==0x0101021c:
                    assert width==20 and dtype==3 and raw_idx in (value,0xffffffff)
                    names.append(value)
        pos+=length
    assert len(codes)==len(names)==1
    struct.pack_into('<I',b,codes[0],33)
    pos,head,length=pool
    count,styles,flags,strings,style_start=struct.unpack_from('<IIIII',b,pos+8)
    assert styles==0 and style_start==0
    index=struct.unpack_from('<I',b,pos+head+4*names[0])[0]
    wire=lambda s:(bytes((len(s),len(s)))+s.encode()+b'\0') if flags&0x100 else (struct.pack('<H',len(s))+s.encode('utf-16le')+b'\0\0')
    old,new=wire('2.0.18'),wire('2.0.19')
    at=pos+strings+index; assert b[at:at+len(old)]==old and len(old)==len(new)
    b[at:at+len(old)]=new
    return bytes(b)
patched={'classes.dex','AndroidManifest.xml'}
with ZipFile(base) as src, ZipFile(ROOT/'unsigned.apk','w') as out:
    for entry in src.infolist():
        n=entry.filename
        if n.startswith('META-INF/'):continue
        raw=src.read(entry)
        if n=='AndroidManifest.xml':raw=manifest(raw)
        elif n=='classes.dex':raw=(ROOT/'classes.dex').read_bytes()
        out.writestr(copy(entry),raw)
with ZipFile(base) as src, ZipFile(ROOT/'unsigned.apk') as out:
    assert out.testzip() is None
    assert all(src.read(n)==out.read(n) for n in src.namelist() if not n.startswith('META-INF/') and n not in patched)
