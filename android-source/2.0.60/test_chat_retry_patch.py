#!/usr/bin/env python3
"""Static regression for the precise chat menu patch, using the official 2.0.59 APK."""
import hashlib, struct, zlib, zipfile, sys
from pathlib import Path
from patch_chat_retry_tile import patch
BASE_APK='fd3bb5ac70b9c3e67c9c6df4c10dc3903ca94416722bffdf6f6570f4cd510a66'
PATCHED_DEX='82b239e648cedc8d45bafd57b8f32688d3a24055478f4443407485ab8ad264a2'
path=Path(sys.argv[1] if len(sys.argv)>1 else 'official-2.0.59.apk')
assert hashlib.sha256(path.read_bytes()).hexdigest()==BASE_APK
with zipfile.ZipFile(path) as apk:
    original=apk.read('classes3.dex')
updated=patch(original)
assert hashlib.sha256(updated).hexdigest()==PATCHED_DEX
assert len(updated)==len(original)
assert updated[12:32]==hashlib.sha1(updated[32:]).digest()
assert struct.unpack_from('<I',updated,8)[0]==zlib.adler32(updated[12:])&0xffffffff
# Existing same-conversation request journal / idempotent retry bodies stay byte-identical.
for start,end in [(0x16878,0x16afc),(0x10f70,0x10fd0)]:
    assert updated[start:end]==original[start:end]
assert updated[0x10eb4:0x10edc]==bytes.fromhex('54a28c0054a3930054a498007130aa0232040c026e101b0302000a023802060071307b01a1000000')
# The legacy label remains an unused constant-pool entry; active call-site and prompts are replaced.
assert '可点「＋ → 重试发图」'.encode() not in updated
assert '本机副本可用「重试发图」补取'.encode() not in updated
print('PASS: pinned APK and patched DEX hashes, DEX header checksums, unchanged retry bodies, no active retry tile call')
