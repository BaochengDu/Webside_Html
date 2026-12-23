#!/usr/bin/env python3
"""Static verification: does not install, sign, or contact the production service."""
import hashlib, io, os, struct, subprocess, tempfile, zlib, zipfile
from pathlib import Path
from PIL import Image
import build_new_android_app as b
sdk=Path(os.environ['ANDROID_BUILD_TOOLS'])
candidate=Path('TongChatNext-2.0.60-UNSIGNED.apk')
with zipfile.ZipFile(candidate) as z, tempfile.TemporaryDirectory() as d:
    assert z.testzip() is None
    pics=b.icon_assets(Path('branding_assets.json'))
    for k,v in pics.items():
        assert z.read(k)==v;Image.open(io.BytesIO(v)).verify()
    for name,vals in b.DEX_LITERALS.items():
        data=z.read(name)
        for v in vals:assert b.rename_literal(v).encode()+b'\0' in data
    assert b.OLD_CHANNEL.encode() not in z.read('classes.dex')
    assert b.OLD_MIRROR.encode() not in z.read('classes.dex')
    assert b.sha(z.read('classes3.dex'))=='82b239e648cedc8d45bafd57b8f32688d3a24055478f4443407485ab8ad264a2'
    for name in set(b.DEX_LITERALS)|{'classes3.dex'}:
        data=z.read(name)
        assert hashlib.sha1(data[32:]).digest()==data[12:32]
        assert struct.unpack_from('<I',data,8)[0]==zlib.adler32(data[12:])&0xffffffff
        file=Path(d)/name;file.write_bytes(data)
        subprocess.run([str(sdk/'dexdump'),str(file)],stdout=subprocess.DEVNULL,check=True)
def tool(*args):
    return subprocess.check_output([str(sdk/args[0]),*args[1:]],text=True)
badging=tool('aapt2','dump','badging',str(candidate))
assert "package: name='com.duyuetong.tongchat' versionCode='74' versionName='2.0.60'" in badging
assert "launchable-activity: name='com.dubaocheng.toolkit.MainActivity'" in badging
assert "application-label:'潼Chat'" in badging
manifest=tool('aapt2','dump','xmltree','--file','AndroidManifest.xml',str(candidate))
for literal in [b.NEW+'.chat-photo-camera',b.NEW+'.updates',b.NEW+'.ACTION_CALENDAR_CHANGED']:
    assert literal in manifest
resource=tool('aapt2','dump','resources',str(candidate))
for path in b.ICON_PATHS.values():assert path+' type=PNG' in resource
subprocess.run([str(sdk/'zipalign'),'-c','-P','16','4',str(candidate)],check=True)
print('PASS: PNG resource links, native launch entry, new app identity/authorities, OTA channel, chat patch, DEX checksums/disassembly, ZIP CRC/alignment')
