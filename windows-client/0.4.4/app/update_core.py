"""TongChat's fixed-origin, signed Windows update protocol (standard library only)."""
from __future__ import annotations
import base64, hashlib, hmac, json, os, re, stat, tempfile, urllib.error
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
from zipfile import ZipFile

MANIFEST_URL='https://duyuetong.com/windows-release/latest-v3.json'
OFFICIAL_SITE='https://duyuetong.com'
GITHUB='https://github.com/BaochengDu/Webside_Html/releases/download/'
MAX_MANIFEST=32*1024
MAX_PACKAGE=350*1024*1024
MAX_EXPANDED=1024*1024*1024
ROOTS=('app','runtime','ThirdParty','TongChat.cmd','TongChat-Debug.cmd','使用说明.md','TongChat.ico')
MINIMUM=('app/launch.py','app/main.py','app/version.txt','app/update_client.py','app/update_worker.py','app/update_core.py','app/update_key.py','runtime/pythonw.exe','runtime/python313.dll','runtime/python313.zip','TongChat.cmd')
VERSION=re.compile(r'(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\Z')
HEX=re.compile(r'[0-9a-f]{64}\Z')
WINDOWS_DEVICE=re.compile(r'(?i)^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\.|$)')
DIGEST_INFO=bytes.fromhex('3031300d060960864801650304020105000420')

class UpdateError(Exception): pass

def version_tuple(v):
    if not isinstance(v,str) or not VERSION.fullmatch(v):raise UpdateError('版本号无效。')
    return tuple(map(int,v.split('.')))

def b64_decode(v):
    if not isinstance(v,str) or not re.fullmatch(r'[A-Za-z0-9_-]+',v):raise UpdateError('更新信息格式无效。')
    try:return base64.b64decode(v+'='*(-len(v)%4),altchars=b'-_',validate=True)
    except ValueError:raise UpdateError('更新信息格式无效。') from None

def rsa_verify(message, signature, modulus, exponent=65537):
    if not isinstance(modulus,int) or modulus.bit_length()<2048 or exponent!=65537:return False
    length=(modulus.bit_length()+7)//8
    if len(signature)!=length:return False
    number=int.from_bytes(signature,'big')
    if number>=modulus:return False
    clear=pow(number,exponent,modulus).to_bytes(length,'big')
    t=DIGEST_INFO+hashlib.sha256(message).digest()
    expected=b'\0\1'+b'\xff'*(length-len(t)-3)+b'\0'+t
    return hmac.compare_digest(clear,expected)

def json_object(data):
    def pairs(xs):
        d={}
        for k,v in xs:
            if k in d:raise ValueError('duplicate')
            d[k]=v
        return d
    try:
        obj=json.loads(data.decode('utf-8'),object_pairs_hook=pairs)
        if isinstance(obj,dict):return obj
    except (TypeError,ValueError):pass
    raise UpdateError('更新信息格式无效。')

@dataclass(frozen=True)
class Update:
    version: str
    package: str
    size: int
    sha256: str

def urls_for(version):
    version_tuple(version)
    filename=f'TongChat-Windows-x64-{version}.zip'
    return (f'{OFFICIAL_SITE}/windows-release/{filename}',
            f'{GITHUB}tongchat-windows-v{version}/{filename}')

def parse_manifest(raw, modulus, current=None):
    if len(raw)>MAX_MANIFEST:raise UpdateError('更新信息太大。')
    env=json_object(raw)
    if set(env)!= {'payload','signature'}:raise UpdateError('更新信息格式无效。')
    payload=b64_decode(env['payload']);signature=b64_decode(env['signature'])
    if not rsa_verify(payload,signature,modulus):raise UpdateError('无法验证更新签名，已停止。')
    data=json_object(payload)
    if set(data)!= {'version','package','size','sha256','product'} or data['product']!='TongChat Windows x64':
        raise UpdateError('下载包与潼Chat Windows 不匹配。')
    version=version_tuple(data['version'])
    if data['package'] not in urls_for(data['version']):raise UpdateError('更新下载地址不受信任。')
    if type(data['size']) is not int or not 0<data['size']<=MAX_PACKAGE:
        raise UpdateError('更新包大小无效。')
    if not isinstance(data['sha256'],str) or not HEX.fullmatch(data['sha256']):
        raise UpdateError('更新包校验码无效。')
    if current is not None and version<=version_tuple(current):return None
    return Update(data['version'],data['package'],data['size'],data['sha256'])

def valid_cdn(url):
    parts=urlsplit(url)
    return parts.scheme=='https' and parts.netloc in ('release-assets.githubusercontent.com','objects.githubusercontent.com') and parts.path.startswith('/') and not parts.fragment

class UpdateRedirects(HTTPRedirectHandler):
    def __init__(self,github_url=None):
        super().__init__();self.github_url=github_url
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if self.github_url and req.full_url==self.github_url and valid_cdn(newurl):
            return Request(newurl, headers={'User-Agent':'TongChat-Updater/1'})
        raise UpdateError('更新服务器返回了不受信任的跳转。')

def open_url(url, *, github_url=None, opener=None):
    try:return (opener or build_opener(UpdateRedirects(github_url))).open(
        Request(url,headers={'Accept-Encoding':'identity','User-Agent':'TongChat-Updater/1'}),timeout=20)
    except (OSError,urllib.error.HTTPError):raise UpdateError('暂时无法连接更新服务。') from None

def load_update(modulus,current,opener=None):
    if not modulus:return None  # No public key: never trust an unsigned manifest.
    with open_url(MANIFEST_URL,opener=opener) as f:
        if f.geturl()!=MANIFEST_URL:raise UpdateError('更新服务器地址改变。')
        return parse_manifest(f.read(MAX_MANIFEST+1),modulus,current)

def download(update,target,opener=None):
    q=hashlib.sha256();seen=0;target=Path(target);created=False
    github_url=update.package if update.package.startswith(GITHUB) else None
    try:
        with open_url(update.package,github_url=github_url,opener=opener) as response,target.open('xb') as f:
            created=True
            official_url=response.geturl()
            if official_url!=update.package and not (github_url and valid_cdn(official_url)):
                raise UpdateError('更新下载来源改变。')
            if response.headers.get('Content-Encoding','identity') not in ('','identity'):
                raise UpdateError('更新传输格式无效。')
            if response.headers.get('Content-Length') not in (None,str(update.size)):
                raise UpdateError('更新包不完整。')
            while True:
                data=response.read(1024*1024)
                if not data:break
                seen+=len(data)
                if seen>update.size:raise UpdateError('更新包大小不符。')
                f.write(data);q.update(data)
        if seen!=update.size or not hmac.compare_digest(q.hexdigest(),update.sha256):
            raise UpdateError('更新包校验未通过，已停止。')
    except Exception:
        if created:target.unlink(missing_ok=True)
        raise

def zip_parts(name):
    if not isinstance(name,str) or len(name)>220 or '\\' in name or name.startswith('/'):
        raise UpdateError('更新包的文件路径无效。')
    parts=tuple(name.rstrip('/').split('/'))
    if not parts or parts[0] not in ROOTS or any(not re.fullmatch(r'[^<>:"|?*\\/\x00-\x1f\x7f]+',x) or x in ('.','..') or x.endswith((' ','.')) or WINDOWS_DEVICE.match(x) for x in parts):
        raise UpdateError('更新包的文件路径无效。')
    if parts[0] not in ('app','runtime','ThirdParty') and len(parts)!=1:
        raise UpdateError('更新包的文件路径无效。')
    return parts

def extract_update(archive,stage,expected_version):
    stage=Path(stage);stage.mkdir(exist_ok=False)
    with ZipFile(archive) as z:
        names=set();paths={}; files=set();total=0
        if not 1<=len(z.infolist())<=12000:raise UpdateError('更新包文件数量无效。')
        for entry in z.infolist():
            if entry.orig_filename!=entry.filename:raise UpdateError('更新包的文件路径无效。')
            parts=zip_parts(entry.filename)
            key='/'.join(parts).casefold()
            mode=entry.external_attr>>16
            if key in names or stat.S_IFMT(mode) not in (0,stat.S_IFREG,stat.S_IFDIR) or entry.external_attr&0x400:
                raise UpdateError('更新包中存在重复或不安全的文件。')
            for i in range(1,len(parts)+1):
                spelling='/'.join(parts[:i]);other=paths.setdefault(spelling.casefold(),spelling)
                if spelling!=other:raise UpdateError('更新包有大小写冲突。')
            total+=entry.file_size
            if total>MAX_EXPANDED or entry.file_size>MAX_PACKAGE or entry.flag_bits&1:
                raise UpdateError('解压大小超出限制或包含加密文件。')
            names.add(key)
            if not entry.is_dir():files.add('/'.join(parts))
        if not set(MINIMUM)<=files:raise UpdateError('更新包缺少运行文件。')
        if z.read('app/version.txt')!= (expected_version+'\n').encode('ascii'):
            raise UpdateError('更新包版本与公告不符。')
        for entry in z.infolist():
            target=stage.joinpath(*zip_parts(entry.filename))
            if entry.is_dir():target.mkdir(parents=True,exist_ok=True);continue
            target.parent.mkdir(parents=True,exist_ok=True)
            with z.open(entry) as source,target.open('xb') as f:
                while True:
                    data=source.read(1024*1024)
                    if not data:break
                    f.write(data)
    return stage

def portable_root(app_file,current):
    root=Path(app_file).resolve().parent.parent
    try:
        if (root/'app/version.txt').read_text('ascii')!=current+'\n':return None
        if not all((root/f).is_file() for f in MINIMUM):return None
        return root
    except OSError:return None
