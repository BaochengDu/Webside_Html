from pathlib import Path
import sys
from hashlib import sha256
from zipfile import ZipFile
a,b=map(Path,sys.argv[1:3])
def signature(n):return n.startswith('META-INF/') and n.endswith(('.SF','.RSA','.DSA','.EC','MANIFEST.MF'))
with ZipFile(a) as x,ZipFile(b) as y:
 expected={'AndroidManifest.xml',*sys.argv[3:]}
 xx={n for n in x.namelist() if not signature(n)}
 yy={n for n in y.namelist() if not signature(n)}
 assert xx==yy
 assert expected=={n for n in xx if sha256(x.read(n)).digest()!=sha256(y.read(n)).digest()}
 assert y.testzip() is None
 print("Preserved all unmodified ZIP entries:",len(yy)-len(expected),"; intended changes:",sorted(expected))
