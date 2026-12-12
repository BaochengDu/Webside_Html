from pathlib import Path
from zipfile import ZipFile
from copy import copy
import struct, hashlib, sys
d=Path(sys.argv[1])
base=d/'base.apk'
assert hashlib.file_digest(base.open('rb'),'sha256').hexdigest()=='49665ea891f97f02c2a0a6defd27fffe1cf56a9f7905d4fedc010e38ced5fde5'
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
                assert width==20 and dtype==0x10 and value==52
                codes.append(at+16)
            if id<len(resources) and resources[id]==0x0101021c:
                assert width==20 and dtype==3 and raw_idx in (value,0xffffffff)
                names.append(value)
    pos+=length
 assert len(codes)==len(names)==1
 struct.pack_into('<I',b,codes[0],53)
 pos,head,length=pool
 count, styles, flags, strings, style_start=struct.unpack_from('<IIIII',b,pos+8)
 assert styles==0 and style_start==0
 offsets=list(struct.unpack_from('<'+'I'*count,b,pos+head))
 s=offsets[names[0]]
 is_utf8=bool(flags&0x100)
 wire=lambda value: (bytes((len(value),len(value)))+value.encode()+b'\0') if is_utf8 else (struct.pack('<H',len(value))+value.encode('utf-16le')+b'\0\0')
 old,new=wire('2.0.38'),wire('2.0.39')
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

changed={'AndroidManifest.xml','classes.dex','classes4.dex','classes6.dex','assets/offline/arcade/native-ranking.js'}
with ZipFile(base) as src, ZipFile(d/'reassembled.apk') as dex, ZipFile(d/'unsigned.apk','w') as out:
 for entry in src.infolist():
    fname=entry.filename
    if fname.startswith('META-INF/'):continue
    raw=src.read(entry)
    if fname=='AndroidManifest.xml':raw=manifest(raw)
    elif fname=='assets/offline/arcade/native-ranking.js':raw=(d/'decoded'/fname).read_bytes()
    elif fname in changed:raw=dex.read(fname)
    out.writestr(copy(entry),raw)
 out.writestr('classes8.dex',(d/'addon/classes.dex').read_bytes(),compress_type=8)
with ZipFile(base) as src, ZipFile(d/'unsigned.apk') as out:
 assert out.testzip() is None
 assert set(out.namelist())=={n for n in src.namelist() if not n.startswith('META-INF/')}|{'classes8.dex'}
 observed={n for n in src.namelist() if not n.startswith('META-INF/') and src.read(n)!=out.read(n)}
 assert observed==changed,observed
 print('Changed:',sorted(observed),'Added: classes8.dex')
