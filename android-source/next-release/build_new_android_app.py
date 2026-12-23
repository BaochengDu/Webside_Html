#!/usr/bin/env python3
"""Owner-authorized conversion of the pinned 2.0.60 candidate to a separate app.

Keep the original Java classes and backend; change only Android app identity,
collision-prone providers/actions, the dedicated OTA channel and launcher art.
A separate signing step is mandatory; no keys, passwords or credentials here.
"""
from __future__ import annotations
import argparse, base64, copy, hashlib, json, re, struct, zipfile, zlib
from pathlib import Path
OLD='com.dubaocheng.toolkit'
NEW='com.duyuetong.tongchat'
OLD_CHANNEL='/android-release/toolkit.json'
NEW_CHANNEL='/android-release/tongnew.json'
OLD_MIRROR='/android-release/BowenToolkit-'
NEW_MIRROR='/android-release/TongChatNext-'
VERSION='2.0.60'
VERSION_CODE=74
BASE_CANDIDATE='4ed5d3ea8f08b8abfe58a2040dd6efd1e95bb44a9613f2c166c268f41ddcb25f'
ICON_SHA='052d57c042eeefd13dbbd087c0bf91587226676859ca6e1bd7e84c7de5a54b3d'
BASE_CONTENT='835eaa3f18237797787e13539d9149efeebb8a2c88802f6d4a452b00b111e475'
# The namespace of fully-qualified Activity/Provider/Service classes is *not*
# the installed application ID; preserve all existing Java descriptors.
MANIFEST_LITERALS=[
    OLD, OLD+'.chat-photo-camera',OLD+'.updates',OLD+'.ACTION_CALENDAR_CHANGED',
]
DEX_LITERALS={
    'classes.dex':[
        OLD, OLD+'.OPEN_NOTICE.',OLD+'.OPEN_VERIFIED_UPDATE',OLD+'.updates','package:'+OLD,
        OLD_CHANNEL,OLD_MIRROR,
    ],
    'classes11.dex':[OLD+'.ACTION_CALENDAR_CHANGED',OLD+'.CALENDAR_OPEN',OLD+'.CALENDAR_REMINDER'],
    'classes21.dex':[OLD+'.FREQUENT_WIDGET'],
    'classes22.dex':[OLD+'.widget.TRAVEL_EXPIRE',OLD+'.widget.TRAVEL_MAP',OLD+'.widget.TRAVEL_OPEN'],
    'classes23.dex':[OLD+'.HOME_TOOL'],
}
ICON_PATHS={
    'res/drawable/app_icon.xml':'res/drawable/app_icon.png',
    'res/drawable/app_icon_background.xml':'res/drawable/app_icon_background.png',
    'res/drawable/app_icon_foreground.xml':'res/drawable/app_icon_foreground.png',
}
def sha(b):return hashlib.sha256(b).hexdigest()
def u32(b,i):return struct.unpack_from('<I',b,i)[0]
def u16(b,i):return struct.unpack_from('<H',b,i)[0]
def rename_literal(t):
    if t==OLD_CHANNEL:return NEW_CHANNEL
    if t==OLD_MIRROR:return NEW_MIRROR
    return t.replace(OLD,NEW)
def replace_at(b,start,end,old,new):
    assert len(new)==len(old)==end-start
    assert b[start:end]==old
    b[start:end]=new
def manifest_pool(b):
    typ,h,size=struct.unpack_from('<HHI',b,0);assert typ==3 and size==len(b)
    p=h;vals=[];starts=[]
    while p<size:
        typ,head,z=struct.unpack_from('<HHI',b,p);assert z>=head>=8
        if typ==1:
            count,styles,flags,ss,st=struct.unpack_from('<IIIII',b,p+8)
            assert flags&0x100==0
            for i in range(count):
                off=p+ss+u32(b,p+head+4*i);n=u16(b,off);assert n<0x8000
                at=off+2;end=at+2*n;assert b[end:end+2]==b'\0\0'
                vals.append(b[at:end].decode('utf-16le'));starts.append((at,end))
            return vals,starts
        p+=z
    raise ValueError('manifest string pool missing')
def patch_manifest(b):
    vals,starts=manifest_pool(b);result=bytearray(b)
    for literal in MANIFEST_LITERALS:
        assert vals.count(literal)==1,literal
        start,end=starts[vals.index(literal)]
        replace_at(result,start,end,literal.encode('utf-16le'),rename_literal(literal).encode('utf-16le'))
    after,_=manifest_pool(result)
    assert NEW in after and NEW+'.updates' in after and NEW+'.chat-photo-camera' in after
    assert OLD+'.MainActivity' in after and OLD+'.ChatPhotoCameraProvider' in after
    return bytes(result)
def patch_dex(b,path):
    assert b[:4]==b'dex\n'
    count,off=struct.unpack_from('<II',b,0x38)
    vals=[];starts=[]
    for i in range(count):
        p=u32(b,off+4*i)
        while b[p]&128:p+=1
        p+=1;q=b.index(0,p)
        vals.append(b[p:q]);starts.append((p,q))
    updated=vals.copy();result=bytearray(b)
    for literal in DEX_LITERALS[path]:
        old=literal.encode();new=rename_literal(literal).encode()
        assert vals.count(old)==1,(path,literal)
        i=vals.index(old);p,q=starts[i]
        replace_at(result,p,q,old,new);updated[i]=new
    for i,(old,new) in enumerate(zip(vals,updated)):
        if old!=new:
            assert i==0 or updated[i-1]<new,(path,i,updated[i-1],new)
            assert i==len(updated)-1 or new<updated[i+1],(path,i,new,updated[i+1])
    result[12:32]=hashlib.sha1(result[32:]).digest()
    struct.pack_into('<I',result,8,zlib.adler32(result[12:])&0xffffffff)
    assert len(result)==len(b)
    return bytes(result)
def patch_resources(b):
    a=OLD.encode('utf-16le');n=NEW.encode('utf-16le')
    assert b.count(a)==1 and len(a)==len(n)
    out=b.replace(a,n)
    for before,after in ICON_PATHS.items():
        a=before.encode();n=after.encode()
        assert out.count(a)==1 and len(a)==len(n),(before,out.count(a))
        out=out.replace(a,n)
    assert len(out)==len(b)
    return out
def content_digest(z):
    h=hashlib.sha256()
    for name in sorted(z.namelist()):
        h.update(name.encode('utf-8')+b'\0'+hashlib.sha256(z.read(name)).digest())
    return h.hexdigest()
def icon_assets(branding):
    bundle=json.loads(branding.read_text())
    assert bundle['source_sha256']==ICON_SHA
    assert set(bundle['assets'])==set(ICON_PATHS.values())
    out={}
    for name,asset in bundle['assets'].items():
        data=base64.b64decode(asset['base64'],validate=True)
        assert sha(data)==asset['sha256'] and data[:8]==b'\x89PNG\r\n\x1a\n'
        out[name]=data
    return out
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--candidate',default='TongChat-Android-2.0.60-UNSIGNED-UNALIGNED.apk');ap.add_argument('--branding',default='branding_assets.json');ap.add_argument('--output',default='TongChatNext-2.0.60-UNSIGNED-UNALIGNED.apk')
    args=ap.parse_args();src=Path(args.candidate);out=Path(args.output);branding=Path(args.branding)
    with zipfile.ZipFile(src) as candidate:
        assert content_digest(candidate)==BASE_CONTENT,'Candidate entry bytes differ from pinned baseline'
    pictures=icon_assets(branding)
    changed=set();replaced=set()
    with zipfile.ZipFile(src) as zin, zipfile.ZipFile(out,'w',allowZip64=False) as zout:
        for i in zin.infolist():
            data=zin.read(i);name=i.filename
            if name=='AndroidManifest.xml':
                data=patch_manifest(data);changed.add(name)
            elif name=='resources.arsc':
                data=patch_resources(data);changed.add(name)
            elif name in DEX_LITERALS:
                data=patch_dex(data,name);changed.add(name)
            elif name in ICON_PATHS:
                i=copy.copy(i);i.filename=ICON_PATHS[name];data=pictures[i.filename];replaced.add(name)
            zout.writestr(i,data)
        zout.comment=zin.comment
    assert changed=={'AndroidManifest.xml','resources.arsc'}|set(DEX_LITERALS)
    assert replaced==set(ICON_PATHS)
    with zipfile.ZipFile(src) as zin,zipfile.ZipFile(out) as zout:
        assert zout.testzip() is None
        assert set(zout.namelist())==(set(zin.namelist())-replaced)|set(pictures)
        assert {n for n in zin.namelist() if n not in replaced and zin.read(n)!=zout.read(n)}==changed
        assert all(zout.read(n)==pictures[n] for n in pictures)
        print('Verified original candidate preserved:',len(zin.namelist())-len(replaced)-len(changed),'entries')
    print('New package',NEW,VERSION,VERSION_CODE,'unsigned SHA256',sha(out.read_bytes()))
if __name__=='__main__':main()
