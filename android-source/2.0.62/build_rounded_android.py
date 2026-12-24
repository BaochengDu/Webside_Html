"""Rebuild exact 2.0.61 APK with rounded brand bitmap and version only.
Align with the Android SDK and sign using existing com.duyuetong.tongchat key.
"""
from pathlib import Path
import argparse,hashlib,io,zipfile,struct,sys,copy,re
from PIL import Image,ImageDraw
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'next-release'))
from build_new_android_app import manifest_pool
BASE_SHA='222ff6612c3d94ba69ca018b0d54881d0f93714ad13af3f1b570a11156e6bfed'
LOGO_SHA='052d57c042eeefd13dbbd087c0bf91587226676859ca6e1bd7e84c7de5a54b3d'
def hash_file(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def signature(name):return bool(re.match(r'^META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC)|SIG-[^/]+)$',name,re.I))
def manifest(data):
    pool,starts=manifest_pool(data)
    assert pool.count('2.0.61')==1 and 'com.duyuetong.tongchat' in pool
    start,end=starts[pool.index('2.0.61')]
    assert data[start:end]=='2.0.61'.encode('utf-16le')
    b=bytearray(data);b[start:end]='2.0.62'.encode('utf-16le')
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
                        assert dtype==0x10 and val==75;struct.pack_into('<I',b,a+16,76);found=True;break
                break
        p+=size
    assert found
    return bytes(b)
def legacy_icon(logo):
    im=Image.open(logo).convert('RGB').resize((512,512),Image.Resampling.LANCZOS).convert('RGBA')
    n=2048;m=Image.new('L',(n,n));ImageDraw.Draw(m).rounded_rectangle((0,0,n-1,n-1),radius=round(n*.26),fill=255)
    im.putalpha(m.resize((512,512),Image.Resampling.LANCZOS))
    q=io.BytesIO();im.save(q,'PNG',optimize=True);return q.getvalue()
def main():
    p=argparse.ArgumentParser();p.add_argument('--base',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--logo',type=Path,default=Path(__file__).resolve().parents[1]/'next-release/logo-source.png');args=p.parse_args()
    assert hash_file(args.base)==BASE_SHA and hash_file(args.logo)==LOGO_SHA
    with zipfile.ZipFile(args.base) as z:
        change={'AndroidManifest.xml':manifest(z.read('AndroidManifest.xml')),'res/drawable/app_icon.png':legacy_icon(args.logo)}
        # Adaptive launcher XML/layers remain untouched: Android applies the actual
        # system-selected circle or squircle mask on API 26+.
        with zipfile.ZipFile(args.output,'w') as dst:
            for item in z.infolist():
                if not signature(item.filename):dst.writestr(copy.copy(item),change.get(item.filename,z.read(item)))
            dst.comment=z.comment
    with zipfile.ZipFile(args.base) as z,zipfile.ZipFile(args.output) as dst:
        assert dst.testzip() is None
        assert set(dst.namelist())=={n for n in z.namelist() if not signature(n)}
        assert {n for n in dst.namelist() if dst.read(n)!=z.read(n)}==set(change)
        icon=Image.open(io.BytesIO(dst.read('res/drawable/app_icon.png')));assert icon.getpixel((0,0))[3]==0 and icon.getpixel((256,256))[3]==255
    print('Only version and legacy rounded artwork changed; adaptive icon retains system mask.',hash_file(args.output))
if __name__=='__main__':main()
