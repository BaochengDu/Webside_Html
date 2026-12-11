"""Only the project's HTTPS JSON and media endpoints, never web pages."""
import base64, ctypes, http.cookiejar, json, os, threading, urllib.error, urllib.parse, urllib.request
from ctypes import wintypes
from pathlib import Path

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

class Service:
    def __init__(self):
        self.lock = threading.RLock()
        state = Path(os.environ.get('LOCALAPPDATA', str(Path.home()))) / 'TongChatNative'
        self.state = state
        self.session_file = state / 'session.dat'
        self.jar = http.cookiejar.CookieJar()
        self.opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.jar), FixedOrigin())
        if os.name == 'nt':
            try:
                for item in json.loads(protect(self.session_file.read_bytes(), True)):
                    self.jar.set_cookie(http.cookiejar.Cookie(**item))
            except (OSError, ValueError, TypeError, KeyError):
                pass

    def persist(self):
        if os.name != 'nt':
            return
        try:
            self.state.mkdir(parents=True, exist_ok=True)
            path = self.session_file.with_suffix('.new')
            path.write_bytes(protect(json.dumps([vars(c) for c in self.jar if not c.is_expired()]).encode()))
            path.replace(self.session_file)
        except OSError:
            pass

    def call(self, path, query=None, body=None, method=None, raw=False, extra_headers=None, timeout=25):
        dest = urllib.parse.urlsplit(path)
        if dest.scheme or dest.netloc or dest.query or dest.fragment or not path.startswith('/api/'):
            raise ValueError('Invalid API path')
        url = ORIGIN + path + (('?' + urllib.parse.urlencode(query)) if query else '')
        data = body if isinstance(body, bytes) else json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(url, data=data, method=method, headers={
            'Origin': ORIGIN, 'Accept': 'image/*' if raw else 'application/json',
            'Content-Type': 'application/octet-stream' if isinstance(body, bytes) else 'application/json',
            'User-Agent': 'TongChat-Windows/0.2.0', 'Cache-Control': 'no-store', **(extra_headers or {})})
        with self.lock:
            try:
                with self.opener.open(req, timeout=timeout) as res:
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
            finally:
                self.persist()

    def rpc(self, action, **args):
        return self.call(CLOUD, body={'action': action, 'args': args}, method='PUT')

    def login(self, username, password):
        self.call('/api/account-login', body={'username':username, 'password':password})
        return self.account()

    def logout(self):
        try:
            self.call(CLOUD, method='DELETE')
        finally:
            with self.lock:
                self.jar.clear()
                self.persist()

    def account(self):
        data = self.rpc('bowen_account')
        data = data[0] if isinstance(data, list) and data else data
        if not isinstance(data, dict) or not data.get('username'):
            raise ServiceError('登录后还没有账号 ID。', 401)
        return data

    def photo(self, action, **args):
        d = self.call(DM, {'photo_relay':2}, {'action':action, 'args':args})
        if d.get('status') != 'ok':
            raise ServiceError('无法处理照片。')
        return d

    def cache_path(self, owner, key):
        import hashlib
        pocket=lambda x:hashlib.sha256(x.encode()).hexdigest()
        return self.state / 'offline' / pocket(owner) / (pocket(key)+'.bin')

    def save_private(self, owner, key, raw):
        if os.name != 'nt' or len(raw)>8*1024*1024:return
        try:
            dest=self.cache_path(owner,key);dest.parent.mkdir(parents=True,exist_ok=True)
            with self.lock:
                pending=dest.with_suffix('.new')
                pending.write_bytes(protect(raw));pending.replace(dest)
        except OSError:pass

    def get_private(self, owner, key):
        if os.name != 'nt':return None
        try:
            p=self.cache_path(owner,key)
            return protect(p.read_bytes(),True) if p.stat().st_size<=9*1024*1024 else None
        except OSError:return None
