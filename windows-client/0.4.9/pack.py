from pathlib import Path
from zipfile import ZipFile
from copy import copy
import hashlib, sys

root = Path(__file__).resolve().parent
base = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('TongChat-Windows-x64-0.4.8.zip')
src = root
out = Path('TongChat-Windows-x64-0.4.9.zip')
expected_base = '1f3c3655e6df771fa4e5a33da6ba365ec6c9d2ea96892086189668429ab7400a'
replacements = {f'app/{x}' for x in ('main.py','chat_actions.py','version.txt')}
with base.open('rb') as file:
    assert hashlib.file_digest(file, 'sha256').hexdigest() == expected_base
assert (src/'app/version.txt').read_text().strip() == '0.4.9'
with ZipFile(base) as archive, base.open('rb') as raw, ZipFile(out, 'w') as result:
    entries = sorted(archive.infolist(), key=lambda x:x.header_offset)
    assert replacements <= set(archive.namelist())
    for i, info in enumerate(entries):
        if info.filename in replacements:
            result.writestr(copy(info), (src/info.filename).read_bytes())
            continue
        end = entries[i+1].header_offset if i+1<len(entries) else archive.start_dir
        raw.seek(info.header_offset)
        record = raw.read(end-info.header_offset)
        assert record.startswith(b'PK\x03\x04')
        entry = copy(info)
        entry.header_offset = result.fp.tell()
        result.fp.write(record)
        result.filelist.append(entry)
        result.NameToInfo[info.filename] = entry
        result.start_dir = result.fp.tell()
with ZipFile(base) as old, ZipFile(out) as new:
    assert old.namelist() == new.namelist()
    assert new.testzip() is None
    assert {n for n in old.namelist() if old.read(n)!=new.read(n)} == replacements
    assert all(new.read(n)==(src/n).read_bytes() for n in replacements)
with out.open('rb') as file:
    print(out.name, out.stat().st_size, hashlib.file_digest(file,'sha256').hexdigest())
