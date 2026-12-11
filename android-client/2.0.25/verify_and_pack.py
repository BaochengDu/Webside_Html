from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
import sys
base,build,checks,out=map(Path,sys.argv[1:])
expected={n:h for h,n in (row.split('  ',1) for row in checks.read_text().splitlines())}
replacements={'AndroidManifest.xml','classes.dex'}
with ZipFile(base) as original, ZipFile(build) as revised:
    entries=[info for info in original.infolist() if not info.filename.startswith('META-INF/')]
    assert set(expected)=={info.filename for info in entries}, 'Entry set differs'
    with ZipFile(out,'w') as packed:
        for info in entries:
            n=info.filename
            actual=(revised if n in replacements else original).read(n)
            assert sha256(actual).hexdigest()==expected[n], f'Entry differs: {n}'
            packed.writestr(info, actual)
print(f'All {len(expected)} unsigned APK entries match the signed 2.0.25 release.')
