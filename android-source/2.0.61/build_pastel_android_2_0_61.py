#!/usr/bin/env python3
"""2.0.61 app-owned theme overlay on exact 2.0.60 candidate; unsigned only.
Accepts an exact 2.0.60 signed/unsigned APK; signature entries are not copied.
Uses pinned, reviewed native edits and CSS suffixes. No network, keys or user files.
"""
from pathlib import Path
import argparse,hashlib,json,re,struct,zipfile,zlib,copy
from build_new_android_app import manifest_pool
def sha(b):return hashlib.sha256(b).hexdigest()
def signature(name):
    return bool(re.match(r'^META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC)|SIG-[^/]+)$',name,re.I))
def content_digest(z):
    h=hashlib.sha256()
    for n in sorted(x for x in z.namelist() if not signature(x)):
        h.update(n.encode('utf-8')+b'\0'+hashlib.sha256(z.read(n)).digest())
    return h.hexdigest()
def bump_manifest(data):
    pool,starts=manifest_pool(data)
    assert pool.count('2.0.60')==1 and 'com.duyuetong.tongchat' in pool
    start,end=starts[pool.index('2.0.60')]
    old=data[start:end];assert old=='2.0.60'.encode('utf-16le')
    b=bytearray(data);b[start:end]='2.0.61'.encode('utf-16le')
    typ,h,z=struct.unpack_from('<HHI',b,0);assert typ==3 and z==len(b)
    p=h;found=False
    while p<z:
        t,head,size=struct.unpack_from('<HHI',b,p)
        assert size>=head>=8 and p+size<=z
        if t==0x102:
            e=p+head;ns,name,aoff,asz,count=struct.unpack_from('<IIHHH',b,e)
            if pool[name]=='manifest':
                assert asz==20
                for i in range(count):
                    a=e+aoff+i*asz;ns,idx,raw,vsize,r0,dtype,val=struct.unpack_from('<IIIHBBI',b,a)
                    if pool[idx]=='versionCode':
                        assert dtype==0x10 and val==74;struct.pack_into('<I',b,a+16,75);found=True;break
                break
        p+=size
    assert found and len(b)==len(data)
    return bytes(b)
def patch_entry(data,plan,name):
    assert sha(data)==plan['sha256'],name
    b=bytearray(data);last=-1
    for e in plan['edits']:
        p=e['offset'];old=bytes.fromhex(e['before']);new=bytes.fromhex(e['after'])
        assert p>=last and len(old)==len(new) and data[p:p+len(old)]==old,(name,e['method'])
        b[p:p+len(old)]=new;last=p+len(old)
    if name.endswith('.dex'):
        assert b[:4]==b'dex\n'
        b[12:32]=hashlib.sha1(b[32:]).digest()
        struct.pack_into('<I',b,8,zlib.adler32(b[12:])&0xffffffff)
    assert len(b)==len(data)
    return bytes(b)
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--base',default='TongChatNext-2.0.60-UNSIGNED-UNALIGNED.apk')
    ap.add_argument('--output',default='TongChatNext-2.0.61-UNSIGNED-UNALIGNED.apk')
    args=ap.parse_args();root=Path(__file__).resolve().parent
    plan=json.loads((root/'theme_native_plan.json').read_text())
    css=json.loads((root/'theme_css_suffixes.json').read_text())
    src=Path(args.base);out=Path(args.output);assert src.resolve()!=out.resolve()
    modified={}
    with zipfile.ZipFile(src) as z:
        assert content_digest(z)==plan['base_content_digest'],'Base is not the pinned 2.0.60 content'
        for name,p in plan['native_entries'].items(): modified[name]=patch_entry(z.read(name),p,name)
        for name,p in css.items():
            data=z.read(name);assert sha(data)==p['sha256'],name
            modified[name]=data+p['suffix'].encode('utf-8')
        modified['AndroidManifest.xml']=bump_manifest(z.read('AndroidManifest.xml'))
        with zipfile.ZipFile(out,'w',allowZip64=False) as dst:
            for i in z.infolist():
                if signature(i.filename):continue
                dst.writestr(copy.copy(i),modified.get(i.filename,z.read(i)))
            dst.comment=z.comment
    with zipfile.ZipFile(src) as z,zipfile.ZipFile(out) as dst:
        assert dst.testzip() is None
        keep={n for n in z.namelist() if not signature(n)}
        assert set(dst.namelist())==keep
        changed={n for n in keep if z.read(n)!=dst.read(n)}
        assert changed==set(modified),(changed,set(modified))
        print('Changed only',len(changed),'reviewed theme/version entries; unchanged',len(keep)-len(changed),'entries')
    print('UNSIGNED APK SHA256',sha(out.read_bytes()))
if __name__=='__main__':main()
