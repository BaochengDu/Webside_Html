"""Encrypted session-scoped snapshots. Reads and failed refreshes never renew TTL."""
import hashlib
import os
import stat
import tempfile
from pathlib import Path
from time import time

TTL=48*60*60
MAX=8*1024*1024

def policy(key):
    if key=='read:wallet':return 'never'
    if key.startswith(('read:','avatar:','thumb:','remote-photo:','arcade-rank:','preview:')) or key in (
        'inbox','thread-briefs','own-follower-count','own-followers:first'):
        return 'temporary'
    return 'durable'

def hashed(value):return hashlib.sha256(value.encode()).hexdigest()

class ResourceCache:
    def __init__(self,path,codec,now=time):
        self.path=Path(path);self.codec=codec;self.now=now
    @staticmethod
    def regular(path):
        s=path.lstat()
        if not stat.S_ISREG(s.st_mode) or s.st_nlink!=1 or getattr(s,'st_file_attributes',0)&0x400:
            raise OSError('Invalid snapshot file')
        return s
    @staticmethod
    def bucket(path):
        info=path.lstat()
        if not stat.S_ISDIR(info.st_mode) or getattr(info,'st_file_attributes',0)&0x400:
            raise OSError('Invalid snapshot directory')
        return path
    def slot(self,account,key):
        if self.path.exists():self.bucket(self.path)
        path=self.path/hashed(account)
        if path.exists():self.bucket(path)
        return path/(hashed(key)+'.snap')
    @staticmethod
    def scope(account,key):
        return (hashed(account)+hashed(key)+'\n').encode('ascii')
    def valid(self,mtime):return 0<=self.now()-mtime<TTL
    def read(self,account,key):
        try:
            dest=self.slot(account,key);st=self.regular(dest)
            if not self.valid(st.st_mtime):
                dest.unlink(missing_ok=True);return None
            if st.st_size>9*1024*1024:return None
            raw=self.codec(dest.read_bytes(),True);prefix=self.scope(account,key)
            return raw[len(prefix):] if raw.startswith(prefix) else None
        except (ValueError,OSError):return None
    def save(self,account,key,raw,updated=None):
        when=self.now() if updated is None else updated
        if len(raw)>MAX or not self.valid(when):return False
        try:
            dest=self.slot(account,key);dest.parent.mkdir(parents=True,exist_ok=True);self.bucket(dest.parent)
            if dest.exists():self.regular(dest)
            fd,pending=tempfile.mkstemp(prefix='.pending-',dir=dest.parent)
            try:
                with os.fdopen(fd,'wb') as out:out.write(self.codec(self.scope(account,key)+raw))
                os.utime(pending,(when,when))
                os.replace(pending,dest)
            finally:Path(pending).unlink(missing_ok=True)
            return True
        except (ValueError,OSError):return False
    def forget(self,account,key):
        try:
            dest=self.slot(account,key);self.regular(dest);dest.unlink(missing_ok=True)
        except (ValueError,OSError):pass
    def purge(self):
        try:
            self.bucket(self.path)
            for sub in self.path.iterdir():
                try:self.bucket(sub)
                except OSError:continue
                for dest in sub.glob('*.snap'):
                    try:
                        if not self.valid(self.regular(dest).st_mtime):dest.unlink(missing_ok=True)
                    except OSError:pass
        except OSError:pass
