from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from copy import copy
import hashlib
base=Path('base.zip');out=Path('TongChat-Windows-x64-0.4.8.zip')
files=['app/'+x for x in ('main.py','ai_chat.py','win_chat.py','service.py','chat_actions.py','version.txt')]
assert hashlib.file_digest(base.open('rb'),'sha256').hexdigest()=='f4fcb022380747261d13bf9537fcc3b61298151ffc3c28cb66d185bc54f86234'
with ZipFile(base) as src,base.open('rb') as raw,ZipFile(out,'w') as dst:
 entries=sorted(src.infolist(),key=lambda e:e.header_offset)
 for i,ent in enumerate(entries):
  if ent.filename in files:
   dst.writestr(copy(ent),Path(ent.filename).read_bytes())
   continue
  end=entries[i+1].header_offset if i+1<len(entries) else src.start_dir
  raw.seek(ent.header_offset)
  local=raw.read(end-ent.header_offset)
  assert local[:4]==b'PK\x03\x04'
  target=copy(ent)
  target.header_offset=dst.fp.tell()
  dst.fp.write(local)
  dst.filelist.append(target)
  dst.NameToInfo[target.filename]=target
  dst.start_dir=dst.fp.tell()
 for name in files:
  if name not in src.namelist(): dst.write(name,name,compress_type=ZIP_DEFLATED)
with ZipFile(base) as src,ZipFile(out) as dst:
 assert dst.testzip() is None
 assert (set(dst.namelist())-set(src.namelist()))=={'app/chat_actions.py'}
 changed={n for n in src.namelist() if src.read(n)!=dst.read(n)}
 assert changed==set(files)-{'app/chat_actions.py'}
print(out, out.stat().st_size,hashlib.file_digest(out.open('rb'),'sha256').hexdigest())
