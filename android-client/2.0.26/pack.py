from pathlib import Path
from zipfile import ZipFile
import hashlib,sys
base,build,out=map(Path,sys.argv[1:])
with base.open('rb') as f:
    assert hashlib.file_digest(f,'sha256').hexdigest()=='81d80999105b164f02d75febff4d3e6525582cdc449168ce1a245df9fce803d4'
changes={'AndroidManifest.xml','classes.dex','classes4.dex','assets/offline/video-subtitles.html'}
with ZipFile(base) as a, ZipFile(build) as b, ZipFile(out,'w') as c:
    for info in a.infolist():
        name=info.filename
        if name.startswith('META-INF/') and name.endswith(('.SF','.RSA','.DSA','.EC','MANIFEST.MF')):continue
        c.writestr(info,(b if name in changes else a).read(name))
with ZipFile(base) as a, ZipFile(out) as b:
    assert not b.testzip()
    assert {name for name in b.namelist() if a.read(name)!=b.read(name)}==changes
print('Exactly four unsigned ZIP entries changed; all signatures, resources and remaining DEX/files preserved or recreated as appropriate.')
