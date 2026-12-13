from pathlib import Path
from zipfile import ZipFile
import struct,hashlib,re,sys
base=Path('base.apk')
def sha(b):return hashlib.sha256(b).hexdigest()
manifest_name='AndroidManifest.xml'
assert sha(base.read_bytes())=='62e7d01423954509fbfc21f810987c46e7a6a437d20d064eff6fd7b7fb95b02d'
def bump(raw):
 a=bytearray(raw)
 u16=lambda p:struct.unpack_from('<H',a,p)[0]
 u32=lambda p:struct.unpack_from('<I',a,p)[0]
 old=['2.0.43'.encode(),'2.0.43'.encode('utf-16le')]
 new=['2.0.44'.encode(),'2.0.44'.encode('utf-16le')]
 assert u16(0)==3 and u32(4)==len(a)
 p=u16(2);pool=None;version=None
 while p<len(a):
  tag=u16(p);header=u16(p+2);size=u32(p+4)
  assert size>=header>=8 and p+size<=len(a)
  if tag==1:
   assert pool is None
   pool=(p,header,size,u32(p+8),u32(p+16),u32(p+20))
  if tag==0x0180:
   ids=[u32(q) for q in range(p+header,p+size,4)]
  if tag==0x0102:
   begin,step,n=u16(p+24),u16(p+26),u16(p+28)
   for i in range(n):
    q=p+16+begin+i*step; j=u32(q+4)
    attr=ids[j] if j<len(ids) else 0
    if attr==0x0101021b:
     assert a[q+15]==0x10 and u32(q+16)==57
     struct.pack_into('<I',a,q+16,58)
    elif attr==0x0101021c:
     assert a[q+15]==3
     version=u32(q+16)
  p+=size
 assert pool is not None and version is not None
 p,header,size,count,flags,strings=pool
 assert version<count
 start=p+strings+u32(p+header+4*version)
 enc=0 if flags&0x100 else 1
 # a short version string has two UTF-8 char/byte length prefixes or a single UTF-16 length.
 assert a[start:start+2]==(b'\x06\x06' if enc==0 else b'\x06\x00')
 start+=2
 assert a[start:start+len(old[enc])]==old[enc]
 a[start:start+len(old[enc])]=new[enc]
 assert len(a)==len(raw) and sum(x!=y for x,y in zip(a,raw))==2
 return a

with ZipFile(base) as orig,ZipFile('intermediate.apk') as patched,ZipFile('unsigned.apk','w') as out:
 assert orig.testzip() is None and 'classes10.dex' not in orig.namelist()
 for entry in orig.infolist():
  if re.match(r'META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC))$',entry.filename,re.I): continue
  data=orig.read(entry)
  if entry.filename==manifest_name:data=bump(data)
  elif entry.filename=='classes.dex':data=patched.read('classes.dex')
  out.writestr(entry,data)
 out.writestr('classes10.dex',Path('review-dex/classes.dex').read_bytes(),compress_type=8)
