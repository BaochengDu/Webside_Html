from pathlib import Path
from zipfile import ZipFile
from copy import copy
import hashlib, sys

root=Path(__file__).resolve().parent
src=Path(sys.argv[1]) if len(sys.argv)>1 else Path('TongChat-Windows-x64-0.4.9.zip')
dst=Path('TongChat-Windows-x64-0.4.10.zip')
changes={f'app/{x}' for x in ('main.py','assets.py','version.txt')}
with src.open('rb') as f:
    assert hashlib.file_digest(f,'sha256').hexdigest()=='37880a913c0db93582fb95e85a26b5dff0303c258bc65b39dade9a39e35848fd'
assert (root/'app/version.txt').read_text().strip()=='0.4.10'
with ZipFile(src) as old,src.open('rb') as raw,ZipFile(dst,'w') as new:
    entries=sorted(old.infolist(),key=lambda x:x.header_offset)
    for i,ent in enumerate(entries):
        if ent.filename in changes:
            new.writestr(copy(ent),(root/ent.filename).read_bytes())
            continue
        end=entries[i+1].header_offset if i+1<len(entries) else old.start_dir
        raw.seek(ent.header_offset);record=raw.read(end-ent.header_offset)
        assert record.startswith(b'PK\x03\x04')
        c=copy(ent);c.header_offset=new.fp.tell();new.fp.write(record)
        new.filelist.append(c);new.NameToInfo[c.filename]=c;new.start_dir=new.fp.tell()
with ZipFile(src) as old,ZipFile(dst) as new:
    assert old.namelist()==new.namelist() and new.testzip() is None
    assert {n for n in old.namelist() if old.read(n)!=new.read(n)}==changes
    assert all(new.read(n)==(root/n).read_bytes() for n in changes)
with dst.open('rb') as f: print(dst.name,dst.stat().st_size,hashlib.file_digest(f,'sha256').hexdigest())
