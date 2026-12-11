"""Verify package entries outside secondary DEX layouts and pack unsigned APK."""
import hashlib
from pathlib import Path
from sys import argv
from zipfile import ZipFile

base, rebuilt, expected, out = map(Path, argv[1:])
def ignored(name):
    return name.startswith('META-INF/') and name.endswith(('.SF', '.RSA', '.DSA', '.EC', 'MANIFEST.MF'))

replace = {
    'AndroidManifest.xml',
    'classes.dex',
    'classes3.dex',
    'classes6.dex',
    'assets/offline/games.html',
    'assets/offline/video-subtitles.html',
}
reference = {}
for line in expected.read_text().splitlines():
    digest, path = line.split('  ', 1)
    reference[path] = digest

with ZipFile(base) as original, ZipFile(rebuilt) as build:
    entries = [info for info in original.infolist() if not ignored(info.filename)]
    if {x.filename for x in entries} != set(reference):
        raise SystemExit('Base APK entry list does not match release reference')
    mismatches = []
    for info in entries:
        name = info.filename
        archive = build if name in replace else original
        if hashlib.sha256(archive.read(name)).hexdigest() != reference[name]:
            mismatches.append(name)
    allowed_layouts = {'classes3.dex', 'classes6.dex'}
    unexpected = set(mismatches) - allowed_layouts
    if unexpected:
        raise SystemExit('Unexpected APK entries differ from release: '+', '.join(sorted(unexpected)))
    if mismatches:
        print('Reassembled secondary DEX layout differs:', ', '.join(mismatches))
    with ZipFile(out, 'w') as packed:
        for info in entries:
            name = info.filename
            packed.writestr(info, (build if name in replace else original).read(name))
print(f'{len(entries) - len(mismatches)}/{len(entries)} non-signature entries match official bytes; wrote {out}')
