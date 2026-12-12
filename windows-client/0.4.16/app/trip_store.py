"""Isolated offline PC preview. The two sample identities are not real accounts."""
from contextlib import contextmanager
from datetime import date, time
from pathlib import Path
from secrets import randbelow
from urllib.parse import urlsplit
from uuid import uuid4
import re
import sqlite3
import time as clock

IDENTITIES = {"bowen_demo": "潼潼（演示）", "friend_demo": "旅行搭子（演示）"}
HOSTS = {
    '高德地图': ('amap.com', 'gaode.com'),
    '百度地图': ('map.baidu.com', 'j.map.baidu.com', 'lbsyun.baidu.com', 'maps.baidu.com'),
    '腾讯地图': ('map.qq.com', 'mapapi.qq.com'),
    'Apple 地图': ('maps.apple.com',),
    'Google 地图': ('maps.google.com', 'maps.app.goo.gl', 'www.google.com', 'google.com'),
}

class TripError(ValueError):
    pass

def map_url(text):
    text = text.strip()
    if not text:
        return '', ''
    if len(text) > 2048 or any(c.isspace() or ord(c) < 32 or c == '\\' for c in text):
        raise TripError('请粘贴完整的 HTTPS 地图分享链接。')
    try:
        link = urlsplit(text)
        host = link.hostname or ''
        if link.scheme != 'https' or not host or link.username is not None or link.password is not None or link.port not in (None, 443):
            raise ValueError
        label = next((name for name, domains in HOSTS.items() if any(
            host == domain or host.endswith('.' + domain) for domain in domains
        )), '')
        if label == 'Google 地图' and host in ('google.com', 'www.google.com') and not (link.path == '/maps' or link.path.startswith('/maps/')):
            label = ''
        if not label:
            raise ValueError
    except ValueError:
        raise TripError('请使用高德、百度、腾讯、Apple 或 Google 地图的 HTTPS 分享链接。') from None
    return text, label

def clean(value, limit, label, optional=False):
    if not isinstance(value, str):
        raise TripError(label + '格式不正确。')
    value = value.strip()
    if (not optional and not value) or len(value) > limit:
        raise TripError(f'{label}{"最多" if optional else "须为 1 至"} {limit} 个字。')
    return value

class Store:
    def __init__(self, path):
        self.path = Path(path)
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with self.db() as c:
            c.executescript("""
                CREATE TABLE IF NOT EXISTS trips(id TEXT PRIMARY KEY, owner TEXT NOT NULL, title TEXT NOT NULL, start TEXT NOT NULL, end TEXT NOT NULL);
                CREATE TABLE IF NOT EXISTS members(trip TEXT NOT NULL REFERENCES trips(id) ON DELETE CASCADE, person TEXT NOT NULL, role TEXT NOT NULL CHECK(role IN ('viewer','editor')), PRIMARY KEY(trip,person));
                CREATE TABLE IF NOT EXISTS events(id TEXT PRIMARY KEY, trip TEXT NOT NULL REFERENCES trips(id) ON DELETE CASCADE, day TEXT NOT NULL, at TEXT NOT NULL, place TEXT NOT NULL, map TEXT NOT NULL, note TEXT NOT NULL, rev INTEGER NOT NULL DEFAULT 1);
                CREATE TABLE IF NOT EXISTS invites(code TEXT PRIMARY KEY, trip TEXT NOT NULL REFERENCES trips(id) ON DELETE CASCADE, expires INTEGER NOT NULL);
                CREATE TABLE IF NOT EXISTS cards(trip TEXT NOT NULL REFERENCES trips(id) ON DELETE CASCADE, sender TEXT NOT NULL, recipient TEXT NOT NULL, PRIMARY KEY(trip,recipient));
                CREATE INDEX IF NOT EXISTS events_order ON events(trip,day,at,id);
            """)
    @contextmanager
    def db(self, write=False):
        c = sqlite3.connect(self.path, timeout=4)
        c.row_factory = sqlite3.Row
        try:
            c.execute('PRAGMA foreign_keys=ON')
            if write:
                c.execute('BEGIN IMMEDIATE')
            yield c
            c.commit()
        except Exception:
            c.rollback()
            raise
        finally:
            c.close()
    @staticmethod
    def person(who):
        if who not in IDENTITIES:
            raise TripError('演示身份不存在。')
    @classmethod
    def access(cls, c, who, ident, allowed=('owner','editor','viewer')):
        cls.person(who)
        row = c.execute("""SELECT t.*, CASE WHEN t.owner=? THEN 'owner' ELSE m.role END AS role
            FROM trips t LEFT JOIN members m ON m.trip=t.id AND m.person=? WHERE t.id=?""", (who,who,ident)).fetchone()
        if row is None or row['role'] not in allowed:
            raise TripError('此行程不存在，或当前身份没有权限。')
        return dict(row)
    def list(self, who):
        self.person(who)
        with self.db() as c:
            return [dict(x) for x in c.execute("""SELECT t.*, CASE WHEN t.owner=? THEN 'owner' ELSE m.role END AS role
                FROM trips t LEFT JOIN members m ON m.trip=t.id AND m.person=? WHERE t.owner=? OR m.person IS NOT NULL
                ORDER BY t.start DESC,t.id DESC""", (who,who,who))]
    def create(self, who, title, start, end):
        self.person(who)
        title = clean(title, 60, '行程名称')
        a, b = date.fromisoformat(start), date.fromisoformat(end)
        if b < a or (b-a).days > 89:
            raise TripError('结束日期不能早于开始日期，每个行程最多 90 天。')
        ident = uuid4().hex
        with self.db(True) as c:
            c.execute('INSERT INTO trips VALUES(?,?,?,?,?)', (ident,who,title,a.isoformat(),b.isoformat()))
        return ident
    def get(self, who, ident):
        with self.db() as c:
            out = self.access(c,who,ident)
            out['events'] = [dict(x) for x in c.execute('SELECT * FROM events WHERE trip=? ORDER BY day,at,id',(ident,))]
            out['members'] = {x['person']:x['role'] for x in c.execute('SELECT person,role FROM members WHERE trip=?',(ident,))} if out['role']=='owner' else {}
            return out
    def save(self, who, ident, day, at, place, link, note, event=None, rev=None):
        day, at = date.fromisoformat(day).isoformat(), time.fromisoformat(at).isoformat(timespec='minutes')
        place, note = clean(place,100,'目的地名称'), clean(note,500,'备注',True)
        link = map_url(link)[0]
        if len(at)!=5 or not re.fullmatch(r'[0-9]{2}:[0-9]{2}',at):
            raise TripError('时间格式不正确。')
        with self.db(True) as c:
            trip = self.access(c,who,ident,('owner','editor'))
            if not trip['start']<=day<=trip['end']:
                raise TripError('请选择行程日期范围内的一天。')
            if event:
                n=c.execute('UPDATE events SET day=?,at=?,place=?,map=?,note=?,rev=rev+1 WHERE trip=? AND id=? AND rev=?',
                            (day,at,place,link,note,ident,event,rev)).rowcount
                if n!=1:
                    raise TripError('这条安排已被修改或删除，请刷新后再编辑。')
                return event
            if c.execute('SELECT count(*) FROM events WHERE trip=?',(ident,)).fetchone()[0]>=300:
                raise TripError('每个行程最多 300 条安排。')
            event = uuid4().hex
            c.execute('INSERT INTO events(id,trip,day,at,place,map,note) VALUES(?,?,?,?,?,?,?)', (event,ident,day,at,place,link,note))
            return event
    def delete(self,who,ident,event,rev):
        with self.db(True) as c:
            self.access(c,who,ident,('owner','editor'))
            if c.execute('DELETE FROM events WHERE trip=? AND id=? AND rev=?',(ident,event,rev)).rowcount != 1:
                raise TripError('这条安排已更新，请刷新。')
    def share(self,who,ident,recipient):
        self.person(recipient)
        if who==recipient:
            raise TripError('请选择另一位好友。')
        with self.db(True) as c:
            self.access(c,who,ident,('owner',))
            c.execute("INSERT OR IGNORE INTO members VALUES(?,?,'viewer')",(ident,recipient))
            c.execute('INSERT OR IGNORE INTO cards VALUES(?,?,?)',(ident,who,recipient))
    def chats(self,who):
        self.person(who)
        with self.db() as c:
            return [dict(x) for x in c.execute('SELECT t.id,t.title,t.start,t.end,c.sender FROM cards c JOIN trips t ON t.id=c.trip JOIN members m ON m.trip=t.id AND m.person=c.recipient WHERE c.recipient=?',(who,))]
    def role(self,who,ident,recipient,role):
        self.person(recipient)
        if who==recipient or role not in ('viewer','editor'):
            raise TripError('此权限操作无效。')
        with self.db(True) as c:
            self.access(c,who,ident,('owner',))
            if c.execute('UPDATE members SET role=? WHERE trip=? AND person=?',(role,ident,recipient)).rowcount != 1:
                raise TripError('好友须先收到行程卡片，或通过邀请码加入。')
    def code(self,who,ident):
        with self.db(True) as c:
            self.access(c,who,ident,('owner',))
            now=int(clock.time())
            previous={row['code'] for row in c.execute('SELECT code FROM invites WHERE trip=?',(ident,))}
            c.execute('DELETE FROM invites WHERE expires<=? OR trip=?',(now,ident))
            for _ in range(24):
                code = f'{randbelow(1000000):06d}'
                if code not in previous and c.execute('INSERT OR IGNORE INTO invites VALUES(?,?,?)',(code,ident,now+86400)).rowcount:
                    return code
        raise TripError('暂时无法生成邀请码。')
    def join(self,who,code):
        self.person(who)
        if not re.fullmatch(r'[0-9]{6}',code):
            raise TripError('请输入 6 位数字邀请码。')
        with self.db(True) as c:
            row=c.execute('SELECT i.trip,t.owner FROM invites i JOIN trips t ON t.id=i.trip WHERE i.code=? AND i.expires>?',(code,int(clock.time()))).fetchone()
            if row is None:
                raise TripError('邀请码无效或已过期。')
            if row['owner']!=who:
                c.execute("INSERT OR IGNORE INTO members VALUES(?,?,'viewer')",(row['trip'],who))
            return row['trip']
