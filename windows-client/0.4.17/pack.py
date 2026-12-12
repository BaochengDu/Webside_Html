"""Build a 0.4.17 archive from the exact official 0.4.16 ZIP and finalized app overlay."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from copy import copy
import hashlib,sys

def main(base,overlay,output):
    with base.open('rb') as f:
        assert hashlib.file_digest(f,'sha256').hexdigest()=='b3f7f4abaad85bf9563232333fe55f5207e3eb80d50c87163b5868fc52bf212f'
    files={p.relative_to(overlay).as_posix():p for p in (overlay/'app').rglob('*') if p.is_file() and (p.suffix in {'.py','.svg'} or p.name=='version.txt')}
    assert files['app/version.txt'].read_text().strip()=='0.4.17'
    with ZipFile(base) as old,base.open('rb') as raw,ZipFile(output,'w') as new:
        names=set(old.namelist())
        changed={n for n,p in files.items() if n not in names or old.read(n)!=p.read_bytes()}
        for i,info in enumerate(entries:=sorted(old.infolist(),key=lambda x:x.header_offset)):
            if info.filename in changed:
                new.writestr(copy(info),files[info.filename].read_bytes())
                continue
            end=entries[i+1].header_offset if i+1<len(entries) else old.start_dir
            raw.seek(info.header_offset); block=raw.read(end-info.header_offset)
            assert block.startswith(b'PK\x03\x04')
            dest=copy(info);dest.header_offset=new.fp.tell()
            new.fp.write(block);new.filelist.append(dest);new.NameToInfo[info.filename]=dest;new.start_dir=new.fp.tell()
        for n in sorted(changed-names):new.write(files[n],n,compress_type=ZIP_DEFLATED)
    with ZipFile(base) as a,ZipFile(output) as b:
        assert len(set(b.namelist()))==len(b.namelist())
        assert len(a.namelist())+len(changed-names)==len(b.namelist())
        assert b.testzip() is None
        assert set(a.namelist()) <= set(b.namelist())
        assert {n for n in b.namelist() if n not in names or a.read(n)!=b.read(n)}==changed
    with output.open('rb') as file: print(output.name,output.stat().st_size,hashlib.file_digest(file,'sha256').hexdigest())
    print('Changed:',*sorted(changed),sep='\n  ')

if __name__=='__main__':
    base=Path(sys.argv[1])
    overlay=Path(__file__).resolve().parent
    output=Path(sys.argv[2] if len(sys.argv)>2 else 'TongChat-Windows-x64-0.4.17.zip')
    main(base,overlay,output)
