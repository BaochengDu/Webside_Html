"""Per-account, Windows-protected previews. A successful server read starts the 48h TTL."""
from contextlib import contextmanager
import hashlib
import json
import sqlite3
from pathlib import Path
from time import time
from chat_data import state_dir
from service import protect

TTL = 48 * 60 * 60
MAX_BYTES = 8 * 1024 * 1024

def slot(ident):
    return hashlib.sha256(ident.encode('utf-8')).hexdigest() if ident else 'list'

class TravelCache:
    def __init__(self, path=None, now=time, codec=protect):
        self.path=Path(path) if path else state_dir()/'travel-previews-v1.sqlite3'
        self.now=now
        self.codec=codec

    @contextmanager
    def db(self):
        self.path.parent.mkdir(parents=True,exist_ok=True)
        c=sqlite3.connect(self.path,timeout=.15)
        try:
            c.execute('PRAGMA secure_delete=ON')
            c.execute('''CREATE TABLE IF NOT EXISTS previews(
                account TEXT NOT NULL, item TEXT NOT NULL, expires REAL NOT NULL,
                blob BLOB NOT NULL, PRIMARY KEY(account,item))''')
            c.execute('CREATE INDEX IF NOT EXISTS preview_expires ON previews(expires)')
            yield c
            c.commit()
        finally:c.close()

    def purge(self):
        if not self.path.exists():return
        try:
            with self.db() as c:c.execute('DELETE FROM previews WHERE expires<=?',(self.now(),))
        except (sqlite3.Error,OSError):pass

    def get(self,who,ident):
        if not self.path.exists():return None
        a,k=slot(who),slot(ident)
        try:
            with self.db() as c:
                c.execute('DELETE FROM previews WHERE expires<=?',(self.now(),))
                row=c.execute('SELECT expires,blob FROM previews WHERE account=? AND item=?',(a,k)).fetchone()
                if row is None:return None
                try:
                    account,key,data=json.loads(self.codec(row[1],True))
                    if account!=a or key!=k:raise ValueError('wrong cache scope')
                except (OSError,ValueError,TypeError):
                    c.execute('DELETE FROM previews WHERE account=? AND item=?',(a,k))
                    return None
                return (data,row[0])
        except (OSError,sqlite3.Error):return None

    def put(self,who,ident,data,expires=None):
        a,k=slot(who),slot(ident)
        cutoff=self.now()+TTL if expires is None else expires
        if cutoff<=self.now():return
        try:
            raw=json.dumps([a,k,data],ensure_ascii=False,separators=(',',':')).encode()
            if len(raw)>MAX_BYTES:return
            encrypted=self.codec(raw)
            with self.db() as c:
                c.execute('DELETE FROM previews WHERE expires<=?',(self.now(),))
                c.execute('INSERT OR REPLACE INTO previews VALUES(?,?,?,?)',(a,k,cutoff,encrypted))
        except (OSError,ValueError,TypeError,sqlite3.Error):pass

    def forget(self,who,ident,global_remove=False):
        if not self.path.exists():return
        a,k=slot(who),slot(ident)
        try:
            with self.db() as c:
                if not ident:
                    c.execute('DELETE FROM previews WHERE account=?',(a,))
                    return
                if global_remove:
                    c.execute('DELETE FROM previews WHERE item=?',(k,))
                    lists=c.execute("SELECT account,blob FROM previews WHERE item='list'").fetchall()
                else:
                    c.execute('DELETE FROM previews WHERE account=? AND item=?',(a,k))
                    lists=c.execute("SELECT account,blob FROM previews WHERE account=? AND item='list'",(a,)).fetchall()
                for account,blob in lists:
                    try:
                        caller,key,rows=json.loads(self.codec(blob,True))
                        if caller!=account or key!='list' or not isinstance(rows,list):
                            raise ValueError('wrong list scope')
                        kept=[r for r in rows if isinstance(r,dict) and r.get('id')!=ident]
                        if rows!=kept:
                            protected=self.codec(json.dumps([account,'list',kept],ensure_ascii=False,separators=(',',':')).encode())
                            c.execute("UPDATE previews SET blob=? WHERE account=? AND item='list'",(protected,account))
                    except (OSError,ValueError,TypeError):
                        c.execute("DELETE FROM previews WHERE account=? AND item='list'",(account,))
        except (OSError,sqlite3.Error):pass
