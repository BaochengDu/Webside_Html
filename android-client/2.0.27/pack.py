from zipfile import ZipFile
from hashlib import file_digest
from pathlib import Path
import sys

base,build,out=map(Path,sys.argv[1:])
with base.open('rb') as f:
    assert file_digest(f,'sha256').hexdigest()=='01807473ae3fd4a747610924ff68e166328d3032c0250d8e7dbd1a8d1dfdab21'
changes={'AndroidManifest.xml','classes4.dex'}
with ZipFile(base) as a, ZipFile(build) as b, ZipFile(out,'w') as c:
    for i in a.infolist():
        n=i.filename
        if n.startswith('META-INF/') and n.endswith(('.SF','.RSA','.DSA','.EC','MANIFEST.MF')):continue
        c.writestr(i,(b if n in changes else a).read(n))
with ZipFile(base) as a, ZipFile(out) as b:
    assert b.testzip() is None
    assert {n for n in b.namelist() if a.read(n)!=b.read(n)}==changes
print('Changed only classes4.dex and versioned manifest; primary DEX and resource payloads byte-for-byte unchanged.')
