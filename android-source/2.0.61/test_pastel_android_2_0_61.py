#!/usr/bin/env python3
"""APK static QA. The candidate must still be signed and device-tested."""
import hashlib,json,os,re,struct,subprocess,tempfile,zipfile,zlib
from pathlib import Path
from build_pastel_android_2_0_61 import content_digest,patch_entry,signature
sdk=Path(os.environ['ANDROID_BUILD_TOOLS'])
base=Path('TongChatNext-2.0.60-UNSIGNED-UNALIGNED.apk')
out=Path('TongChatNext-2.0.61-UNSIGNED.apk')
plan=json.loads(Path('theme_native_plan.json').read_text())
css=json.loads(Path('theme_css_suffixes.json').read_text())
with zipfile.ZipFile(base) as src,zipfile.ZipFile(out) as dst,tempfile.TemporaryDirectory() as temp:
    assert content_digest(src)==plan['base_content_digest'];assert dst.testzip() is None
    changed={n for n in dst.namelist() if src.read(n)!=dst.read(n)}
    assert changed==set(plan['native_entries'])|set(css)|{'AndroidManifest.xml'}
    for n,p in plan['native_entries'].items():
        old,new=src.read(n),dst.read(n)
        assert new==patch_entry(old,p,n)
        if n.endswith('.dex'):
            assert len(old)==len(new)
            assert hashlib.sha1(new[32:]).digest()==new[12:32]
            assert struct.unpack_from('<I',new,8)[0]==zlib.adler32(new[12:])&0xffffffff
            f=Path(temp)/n;f.write_bytes(new)
            subprocess.run([str(sdk/'dexdump'),str(f)],stdout=subprocess.DEVNULL,check=True)
    for n,p in css.items():
        assert dst.read(n)==src.read(n)+p['suffix'].encode('utf-8')
    # Image retry/send logic, package update route, and logo remain unchanged.
    for a,b in [(0x16878,0x16afc),(0x10f70,0x10fd0),(0x10eb4,0x10edc)]:
        assert src.read('classes3.dex')[a:b]==dst.read('classes3.dex')[a:b]
    for n in ['assets/preview-hub/online-games.mjs','assets/preview-hub/online-board.mjs','assets/preview-hub/online-games.html','res/drawable/app_icon.png','res/drawable/app_icon_background.png','res/drawable/app_icon_foreground.png']:
        assert src.read(n)==dst.read(n)
    assert b'/android-release/tongnew.json\0' in dst.read('classes.dex')
    assert b'/android-release/TongChatNext-\0' in dst.read('classes.dex')
    # All 21 sparse-switch keys sorted; original dark targets remain valid.
    old,new=src.read('classes3.dex'),dst.read('classes3.dex')
    off=0xef30
    kind,n=struct.unpack_from('<HH',new,off);assert kind==0x200 and n==21
    keys=struct.unpack_from('<'+'I'*n,new,off+4);assert tuple(sorted(set(keys)))==keys
    targets=struct.unpack_from('<'+'i'*n,new,off+4+n*4)
    assert sorted(targets)==sorted(struct.unpack_from('<'+'i'*n,old,off+4+n*4))
def run(*args):
    return subprocess.check_output([str(sdk/args[0]),*args[1:]],text=True)
badging=run('aapt2','dump','badging',str(out))
assert "package: name='com.duyuetong.tongchat' versionCode='75' versionName='2.0.61'" in badging
assert "launchable-activity: name='com.dubaocheng.toolkit.MainActivity'" in badging
res=run('aapt2','dump','resources',str(out))
assert '0x01010435=#ff7550b8' in res and '0x01010054=#fffff5fc' in res
for literal in ['#ff805500','#ff256347','#ffdef5ea','#ffffebac']:
    assert literal in res  # semantic widget amber/green/today unchanged
subprocess.run([str(sdk/'zipalign'),'-c','-P','16','4',str(out)],check=True)
print('PASS: exact pinned theme edits, unchanged chat/online JS/identity/logo/semantic colors, DEX checksums + disassembly + sorted dark theme keys, native launch/resource/16KiB zip alignment.')
