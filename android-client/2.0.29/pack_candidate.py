from zipfile import ZipFile
from pathlib import Path
from hashlib import sha256
import sys
if len(sys.argv)<5:raise SystemExit('base rebuilt output classes.dex [classes4.dex ...]')
base,rebuilt,out=map(Path,sys.argv[1:4])
allowed={'AndroidManifest.xml',*sys.argv[4:]}
if sha256(base.read_bytes()).hexdigest()!='466a3c7212dc4b40e3256bc19695ec101b139d76719ab76b241d96bee75fedb4':raise ValueError('baseline mismatch')
if any(x!='AndroidManifest.xml' and not (x.startswith('classes') and x.endswith('.dex')) for x in allowed):raise ValueError('unexpected entry')
def signature(n):return n.startswith('META-INF/') and n.endswith(('.SF','.RSA','.DSA','.EC','MANIFEST.MF'))
with ZipFile(base) as a, ZipFile(rebuilt) as b, ZipFile(out,'x') as c:
 for n in allowed:
  assert n in a.namelist() and n in b.namelist(),n
 for i in a.infolist():
  n=i.filename
  if not signature(n):c.writestr(i,(b if n in allowed else a).read(n))
with ZipFile(base) as a, ZipFile(out) as b:
 assert not b.testzip()
 assert {n for n in b.namelist() if a.read(n)!=b.read(n)}==allowed
 assert set(b.namelist())=={n for n in a.namelist() if not signature(n)}
 for n in b.namelist():print(sha256(b.read(n)).hexdigest()+'  '+n)
