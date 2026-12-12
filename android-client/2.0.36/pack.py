from pathlib import Path
from zipfile import ZipFile
from copy import copy
import struct, hashlib
d=Path(__file__).parent
base=d.parent/'BowenToolkit-2.0.35.apk'
assert hashlib.file_digest(base.open('rb'),'sha256').hexdigest()=='44fd0172e50edf2bb9c687b02d96be21e4f08fc98a6a97aa07b19fe8cfa4d15b'
def manifest(raw):
 b=bytearray(raw); pos=8; codes=[]; names=[]; pool=None
 while pos<len(b):
    kind, head, length=struct.unpack_from('<HHI',b,pos)
    assert length>=head>=8 and pos+length<=len(b)
    if kind==1:pool=(pos,head,length)
    if kind==0x0180: resources=struct.unpack_from('<'+'I'*((length-head)//4),b,pos+head)
    if kind==0x0102:
        _,_,start,width,n,*_=struct.unpack_from('<IIHHHHHH',b,pos+16)
        for ix in range(n):
            at=pos+16+start+ix*width
            _,id,raw_idx,_,_,dtype,value=struct.unpack_from('<IIIHBBI',b,at)
            if id<len(resources) and resources[id]==0x0101021b:
                assert width==20 and dtype==0x10 and value==49
                codes.append(at+16)
            if id<len(resources) and resources[id]==0x0101021c:
                assert width==20 and dtype==3 and raw_idx in (value,0xffffffff)
                names.append(value)
    pos+=length
 assert len(codes)==len(names)==1
 struct.pack_into('<I',b,codes[0],50)
 pos,head,length=pool
 count, styles, flags, strings, style_start=struct.unpack_from('<IIIII',b,pos+8)
 assert styles==0 and style_start==0
 offsets=list(struct.unpack_from('<'+'I'*count,b,pos+head))
 s=offsets[names[0]]
 is_utf8=bool(flags&0x100)
 wire=lambda value: (bytes((len(value),len(value)))+value.encode()+b'\0') if is_utf8 else (struct.pack('<H',len(value))+value.encode('utf-16le')+b'\0\0')
 old,new=wire('2.0.35'),wire('2.0.36')
 at=pos+strings+s
 assert b[at:at+len(old)]==old
 end=pos+length
 delta=len(new)-len(old)
 data=b[pos+strings:at]+new+b[at+len(old):end]
 header=b[pos:pos+strings]
 for i,o in enumerate(offsets):
    if o>s: struct.pack_into('<I',header,head+4*i,o+delta)
 data+=b'\0'*((-len(header)-len(data))%4)
 length2=len(header)+len(data)
 struct.pack_into('<I',header,4,length2)
 b[pos:end]=header+data
 struct.pack_into('<I',b,4,len(b))
 return bytes(b)

patched={'classes.dex','classes6.dex'}
result=d.parent/'TongChat-2.0.36-staged-unsigned.apk'
with ZipFile(base) as src, ZipFile(d.parent/'compiled.apk') as compiled, ZipFile(result,'w') as out:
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
 assert {n for n in out.namelist() if src.read(n)!=out.read(n)}==patched|{'AndroidManifest.xml'}
print(result)
