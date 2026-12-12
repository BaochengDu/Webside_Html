from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
from copy import copy
from struct import unpack_from,pack_into
import hashlib
D=Path(__file__).parent
base=D.parent/'tong-sudoku-build/base237.apk'
assert hashlib.file_digest(base.open('rb'),'sha256').hexdigest()=='e4de721b291b079bfcbaa472eb6b7259beb72c178c58c132e35d70a9118e01e1'
def manifest(raw):
    b=bytearray(raw)
    pos=8;pool=None;res=None;name=None;code=None
    while pos<len(b):
        kind,head,length=unpack_from('<HHI',b,pos)
        assert length>=head>=8 and pos+length<=len(b)
        if kind==1:pool=(pos,head)
        if kind==0x0180:res=unpack_from('<'+'I'*((length-head)//4),b,pos+head)
        if kind==0x0102:
            _,_,start,width,n,*_=unpack_from('<IIHHHHHH',b,pos+16)
            for ix in range(n):
                at=pos+16+start+ix*width
                _,ident,raw_idx,_,_,dtype,value=unpack_from('<IIIHBBI',b,at)
                if ident<len(res) and res[ident]==0x0101021b:
                    assert width==20 and dtype==0x10 and value==51 and code is None
                    code=at+16
                if ident<len(res) and res[ident]==0x0101021c:
                    assert width==20 and dtype==3 and raw_idx in (value,0xffffffff) and name is None
                    name=value
        pos+=length
    assert code and name is not None and pool
    p,h=pool
    cnt,styles,flags,start,_=unpack_from('<5I',b,p+8)
    assert name<cnt
    idx=p+start+unpack_from('<I',b,p+h+name*4)[0]
    def wire(t):return (bytes([len(t),len(t)])+t.encode()+b'\0') if flags&0x100 else (len(t).to_bytes(2,'little')+t.encode('utf-16le')+b'\0\0')
    old,new=wire('2.0.37'),wire('2.0.38')
    assert len(old)==len(new) and raw[idx:idx+len(old)]==old
    b[idx:idx+len(old)]=new;pack_into('<I',b,code,52)
    return bytes(b)
replacements={
    'classes.dex':(D/'build/patch/build/apk/classes.dex').read_bytes(),
    'assets/offline/games.html':(D/'overlay/games.html').read_bytes(),
    'assets/offline/arcade/native-ranking.js':(D/'overlay/arcade/native-ranking.js').read_bytes(),
}
added={
    'classes7.dex':(D/'build/dex/classes.dex').read_bytes(),
    **{f'assets/offline/arcade/sudoku.{ext}':(D/f'overlay/arcade/sudoku.{ext}').read_bytes() for ext in ['js','css']}
}
output=D/'unsigned.apk'
with ZipFile(base) as src, ZipFile(output,'w') as out:
    entries=set(src.namelist())
    assert replacements.keys() <= entries and not added.keys() & entries
    for entry in src.infolist():
        fname=entry.filename
        if fname.startswith('META-INF/'):continue
        before=src.read(entry)
        raw=manifest(before) if fname=='AndroidManifest.xml' else replacements.get(fname,before)
        out.writestr(copy(entry),raw)
    for fname,raw in added.items():out.writestr(fname,raw,compress_type=ZIP_DEFLATED)
with ZipFile(base) as src,ZipFile(output) as out:
    assert out.testzip() is None
    skip={'AndroidManifest.xml',*replacements}
    assert all(src.read(n)==out.read(n) for n in src.namelist() if not n.startswith('META-INF/') and n not in skip)
    assert all(out.read(n)==raw for n,raw in {**replacements,**added}.items())
print(output)
