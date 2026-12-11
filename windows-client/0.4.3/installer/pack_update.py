"""Package an NSIS payload as a portable in-app update from the same files."""
import argparse
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED

from update_core import ROOTS, zip_parts

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('payload',type=Path)
    p.add_argument('out',type=Path)
    args=p.parse_args()
    with ZipFile(args.out,'x',ZIP_DEFLATED, compresslevel=4) as z:
        for item in sorted(args.payload.rglob('*')):
            if not item.is_file():continue
            rel=item.relative_to(args.payload)
            if rel.parts[0] not in ROOTS or '__pycache__' in rel.parts or item.suffix in ('.pyc','.pyo'):continue
            name=rel.as_posix()
            zip_parts(name)
            z.write(item,name)
if __name__=='__main__':
    main()
