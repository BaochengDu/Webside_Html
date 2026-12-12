"""Only the project's HTTPS JSON and media endpoints, never web pages."""
import base64, copy, ctypes, hashlib, hmac, http.cookiejar, json, os, tempfile, threading, urllib.error, urllib.parse, urllib.request
from ctypes import wintypes
from pathlib import Path
from chat_data import account_cache_file, state_dir
from resource_cache import ResourceCache, policy

ORIGIN = "https://duyuetong.com"
DM = "/api/direct-messages"
SOCIAL = "/api/social-profile"
CLOUD = "/api/cloud-session"
MOMENTS = "/api/friends"

class ServiceError(Exception):
    def __init__(self, message, status=0):
        super().__init__(message)
        self.status = status

class FixedOrigin(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def protect(data, decrypt=False):
    if os.name != 'nt':
        raise OSError('Windows DPAPI required for disk session storage')
    class Blob(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('data', ctypes.POINTER(ctypes.c_ubyte))]
    src = (ctypes.c_ubyte * len(data)).from_buffer_copy(data)
    incoming, out = Blob(len(data), src), Blob()
    c = ctypes.WinDLL('crypt32', use_last_error=True)
    method = c.CryptUnprotectData if decrypt else c.CryptProtectData
    method.argtypes = [ctypes.POINTER(Blob), ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p,
                       ctypes.c_void_p, wintypes.DWORD, ctypes.POINTER(Blob)]
    method.restype = wintypes.BOOL
    if not method(ctypes.byref(incoming), None, None, None, None, 1, ctypes.byref(out)):
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        return ctypes.string_at(out.data, out.size)
    finally:
        free = ctypes.WinDLL('kernel32').LocalFree
        free.argtypes = [ctypes.c_void_p]
        free.restype = ctypes.c_void_p
        free(out.data)

class CopyableCookieJar(http.cookiejar.CookieJar):
    def snapshot(self):
        # CPython's CookieJar already takes this lock when sending/extracting
        # cookies. Hold it only while copying; never during transport I/O.
        with self._cookies_lock:
            return [copy.copy(cookie) for cookie in self if not cookie.is_expired()]


class Service:
    def __init__(self):
        self.lock = threading.RLock()
        self.disk_lock = threading.RLock()
        self.wire_lock = threading.RLock()
        state = state_dir()
        self.state = state
        self.session_file = state / 'session.dat'
        self.previews = ResourceCache(state/'resource-previews-v1',protect)
        self.jar = CopyableCookieJar()
        self.opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.jar), FixedOrigin())
        if os.name == 'nt':
            try:stored=json.loads(protect(self.session_file.read_bytes(),True))
            except (OSError,ValueError,TypeError):stored=[]
            if isinstance(stored,list):
                for item in stored:
                    if not isinstance(item,dict):continue
                    data=dict(item)
                    # Legacy Windows builds stored Cookie.__dict__ verbatim.
                    # Cookie's constructor calls this field "rest", not "_rest".
                    legacy_rest=data.pop('_rest',{})
                    data.setdefault('rest',legacy_rest)
                    try:
                        cookie=http.cookiejar.Cookie(**data)
                        if not cookie.is_expired():self.jar.set_cookie(cookie)
                    except (ValueError,TypeError,KeyError,AttributeError):
                        continue

    @staticmethod
    def _stored_cookie(cookie):
        data=vars(cookie).copy()
        data['rest']=data.pop('_rest',{})
        return data

    def persist(self):
        if os.name != 'nt':
            return
        try:
            self.state.mkdir(parents=True, exist_ok=True)
            path = self.session_file.with_suffix('.new')
            path.write_bytes(protect(json.dumps([self._stored_cookie(c) for c in self.jar.snapshot()]).encode()))
            path.replace(self.session_file)
        except OSError:
            pass

    @staticmethod
    def _make_request(path, query, body, method=None, raw=False, extra_headers=None):
        dest = urllib.parse.urlsplit(path)
        if dest.scheme or dest.netloc or dest.query or dest.fragment or not path.startswith('/api/'):
            raise ValueError('Invalid API path')
        url = ORIGIN + path + (('?' + urllib.parse.urlencode(query)) if query else '')
        data = body if isinstance(body, bytes) else json.dumps(body).encode() if body is not None else None
        return urllib.request.Request(url, data=data, method=method, headers={
            'Origin': ORIGIN, 'Accept': 'image/*' if raw else 'application/json',
            'Content-Type': 'application/octet-stream' if isinstance(body, bytes) else 'application/json',
            'User-Agent': 'TongChat-Windows/0.4.6', 'Cache-Control': 'no-store', **(extra_headers or {})})

    @staticmethod
    def _exchange(opener, req, raw, timeout):
        try:
            with opener.open(req, timeout=timeout) as res:
                content = res.read(8 * 1024 * 1024 + 1)
            if len(content) > 8 * 1024 * 1024:
                raise ServiceError('服务器响应过大。')
            return content if raw else json.loads(content) if content else {}
        except urllib.error.HTTPError as e:
            try:
                msg = json.loads(e.read(65536)).get('error')
            except (ValueError, TypeError, AttributeError):
                msg = None
            raise ServiceError(msg or ('请登录潼Chat。' if e.code == 401 else f'服务暂不可用（{e.code}）。'), e.code) from None
        except (urllib.error.URLError, TimeoutError, OSError, ValueError):
            raise ServiceError('暂时无法连接潼Chat服务器。') from None

    def call(self, path, query=None, body=None, method=None, raw=False, extra_headers=None, timeout=25):
        req=self._make_request(path,query,body,method,raw,extra_headers)
        with self.wire_lock:
            before=self._cookie_state()
            try:
                return self._exchange(self.opener,req,raw,timeout)
            finally:
                if before!=self._cookie_state():
                    with self.lock:self.persist()

    def ai_call(self, path, body, timeout=38):
        """Model replies don't wait for unrelated requests or change login cookies."""
        if path not in ('/api/site-help','/api/deepseek-avatar'):
            raise ValueError('Invalid AI route')
        return self._exchange(self._snapshot_opener(),self._make_request(path,None,body),False,timeout)

    def chat_read(self,path,query=None,timeout=9):
        """Avoid the shared write/auth lock for normal reads, never duplicate token refresh."""
        if path!=DM:raise ValueError('Invalid chat route')
        for cookie in self.jar.snapshot():
            if cookie.name=='__Host-bowen-cloud':
                req=self._make_request(path,query,None,extra_headers={'Cookie':cookie.name+'='+cookie.value})
                try:
                    return self._exchange(urllib.request.build_opener(FixedOrigin()),req,False,timeout)
                except ServiceError as e:
                    if e.status!=401:raise
                break
        return self.call(path,query,timeout=timeout)

    def avatar_voice(self, kind, pick):
        if kind not in ('egg','requested') or type(pick) is not int or not 0 <= pick < 2**31:
            raise ValueError('Invalid avatar voice selection')
        req=self._make_request('/api/avatar-voice',{'kind':kind,'pick':pick})
        return self._exchange(self._snapshot_opener(),req,False,18)

    def _snapshot_opener(self):
        jar=http.cookiejar.CookieJar()
        for cookie in self.jar.snapshot():
            jar.set_cookie(cookie)
        return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar),FixedOrigin())

    def record_ai_history(self,peer,rows):
        if peer not in ('help','avatar'):
            raise ValueError('Invalid AI peer')
        # Both sequential writes must use the same login, even if the signed-in
        # account changes during the first request.
        opener=self._snapshot_opener()
        for row in rows:
            if row.get('_local_only') or row.get('recalled_at'):continue
            body={'peer':peer,**{k:row[k] for k in ('id','body','mine')}}
            if row.get('reply_to_id'):body['reply_to_id']=row['reply_to_id']
            req=self._make_request(DM,{'ai_sessions':1},body)
            self._exchange(opener,req,False,15)

    def _cookie_state(self):
        return tuple(sorted((c.domain,c.path,c.name,c.value or '',c.expires or 0,c.secure,c.discard)
                            for c in self.jar.snapshot()))

    def rpc(self, action, **args):
        return self.call(CLOUD, body={'action': action, 'args': args}, method='PUT')

    def login(self, username, password):
        self.call('/api/account-login', body={'username':username, 'password':password})
        return self.account()

    def logout(self):
        try:
            self.call(CLOUD, method='DELETE')
        finally:
            with self.wire_lock, self.lock:
                self.jar.clear()
                self.persist()
                (self.state/'last-account.dat').unlink(missing_ok=True)

    def account(self):
        data = self.rpc('bowen_account')
        data = data[0] if isinstance(data, list) and data else data
        if not isinstance(data, dict) or not data.get('username'):
            raise ServiceError('登录后还没有账号 ID。', 401)
        self.remember_account(data)
        return data

    def session_marker(self):
        with self.lock:
            pairs=sorted((c.name,c.value) for c in self.jar.snapshot() if c.name=='__Host-bowen-cloud')
        return hashlib.sha256(repr(pairs).encode()).hexdigest() if pairs else ''

    def remember_account(self,data):
        if os.name!='nt':return
        marker=self.session_marker()
        if not marker:return
        # Store identity only; wallet prices and permissions are always validated online.
        view={k:data[k] for k in ('username','nickname','id') if k in data}
        with self.lock:
            try:
                self.state.mkdir(parents=True,exist_ok=True)
                next_file=self.state/'last-account.new'
                next_file.write_bytes(protect(json.dumps([marker,view],ensure_ascii=False).encode()))
                next_file.replace(self.state/'last-account.dat')
            except OSError:pass

    def last_account(self):
        if os.name!='nt':return None
        marker=self.session_marker()
        if not marker:return None
        try:
            previous,view=json.loads(protect((self.state/'last-account.dat').read_bytes(),True))
            return view if hmac.compare_digest(marker,previous) else None
        except (OSError,TypeError,ValueError):return None

    def photo(self, action, **args):
        d = self.call(DM, {'photo_relay':2}, {'action':action, 'args':args})
        if d.get('status') != 'ok':
            raise ServiceError('无法处理照片。')
        return d

    def cache_path(self, owner, key):
        pocket=lambda x:hashlib.sha256(x.encode()).hexdigest()
        return account_cache_file(self.state, pocket(owner), pocket(key))

    def save_private(self, owner, key, raw):
        if os.name != 'nt' or len(raw)>8*1024*1024:return
        mode=policy(key)
        if mode=='never':
            self.forget_private(owner,key);return
        if mode=='temporary':
            with self.disk_lock:
                if self.previews.save(owner,key,raw):self._remove_legacy_preview(owner,key)
            return
        try:
            dest=self.cache_path(owner,key);dest.parent.mkdir(parents=True,exist_ok=True)
            with self.disk_lock:
                fd, pending = tempfile.mkstemp(prefix='.cache-', dir=dest.parent)
                try:
                    with os.fdopen(fd, 'wb') as out:
                        out.write(protect(raw))
                    os.replace(pending, dest)
                finally:
                    Path(pending).unlink(missing_ok=True)
        except (OSError, ValueError, RuntimeError):pass

    def _remove_legacy_preview(self,owner,key):
        try:self.cache_path(owner,key).unlink(missing_ok=True)
        except (OSError, ValueError, RuntimeError):pass

    def forget_private(self, owner, key):
        if os.name != 'nt':return
        with self.disk_lock:
            self.previews.forget(owner,key)
            self._remove_legacy_preview(owner,key)

    def purge_previews(self):
        if os.name!='nt':return
        with self.disk_lock:self.previews.purge()

    def get_private(self, owner, key):
        if os.name != 'nt':return None
        mode=policy(key)
        if mode=='never':
            self.forget_private(owner,key);return None
        try:
            if mode=='temporary':
                with self.disk_lock:
                    fresh=self.previews.read(owner,key)
                    if fresh is not None:return fresh
                    legacy=self.cache_path(owner,key);old=legacy.stat()
                    if not self.previews.valid(old.st_mtime) or old.st_size>9*1024*1024:
                        self._remove_legacy_preview(owner,key);return None
                    raw=protect(legacy.read_bytes(),True)
                    if self.previews.save(owner,key,raw,old.st_mtime):self._remove_legacy_preview(owner,key)
                    return raw
            p=self.cache_path(owner,key)
            return protect(p.read_bytes(),True) if p.stat().st_size<=9*1024*1024 else None
        except (OSError, ValueError, RuntimeError):return None
