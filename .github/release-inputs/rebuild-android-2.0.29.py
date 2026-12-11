"""Reconstruct the exact already-signed APK from verified official 2.0.28 bytes."""
import bz2
import hashlib
import sys
from pathlib import Path
BASE="466a3c7212dc4b40e3256bc19695ec101b139d76719ab76b241d96bee75fedb4"
RESULT="98297e1eafc39659f1d4ba4636a4dc4adc2ee25e0503bf18638ffa5b13cf17e6"
SIZE=65955435
basefile,deltafile,outfile=map(Path,sys.argv[1:])
old=basefile.read_bytes()
assert len(old)==65947243 and hashlib.sha256(old).hexdigest()==BASE
patch=deltafile.read_bytes()
assert patch[:8]==b'BSDIFF40'
def number(b):
    assert len(b)==8
    v=int.from_bytes(b,'little')
    return -(v&0x7fffffffffffffff) if v>>63 else v
c0,c1,size=(number(patch[i:i+8]) for i in (8,16,24))
assert size==SIZE and c0>=0 and c1>=0 and 32+c0+c1<=len(patch)
c=bz2.decompress(patch[32:32+c0]);d=bz2.decompress(patch[32+c0:32+c0+c1]);e=bz2.decompress(patch[32+c0+c1:])
data=bytearray(SIZE);oldp=newp=cp=dp=ep=0
while newp<SIZE:
    x,y,z=(number(c[i:i+8]) for i in (cp,cp+8,cp+16))
    cp+=24
    assert x>=0 and y>=0 and newp+x+y<=SIZE and dp+x<=len(d) and ep+y<=len(e)
    if x:
        block=d[dp:dp+x]
        if 0<=oldp and oldp+x<=len(old):
            data[newp:newp+x]=bytes((a+b)&255 for a,b in zip(block,memoryview(old)[oldp:oldp+x]))
        else:
            data[newp:newp+x]=bytes((v+(old[oldp+i] if 0<=oldp+i<len(old) else 0))&255 for i,v in enumerate(block))
    newp+=x;oldp+=x;dp+=x
    data[newp:newp+y]=e[ep:ep+y]
    newp+=y;ep+=y;oldp+=z
assert hashlib.sha256(data).hexdigest()==RESULT
outfile.write_bytes(data)
