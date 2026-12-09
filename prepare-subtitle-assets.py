#!/usr/bin/env python3
"""Stage pinned upstream assets without putting large binaries into Git."""
from pathlib import Path
import tempfile
import shutil
import subprocess
import sys
import tarfile
import hashlib

ROOT = Path(__file__).resolve().parent
URL = 'https://registry.npmjs.org/mediabunny/-/mediabunny-1.66.5.tgz'
SHA256 = '5ff58a9c422550422e75def409bf69e6f722eb49b4135b3d8a352d073547c198'
subprocess.run([sys.executable, str(ROOT / 'prepare-subtitle-asr.py')], check=True)

with tempfile.TemporaryDirectory() as td:
    path = Path(td) / 'mediabunny.tgz'
    subprocess.run(['curl', '-fsSL', '--retry', '3', '--connect-timeout', '12',
                    '--max-time', '100', URL, '-o', str(path)], check=True)
    if hashlib.sha256(path.read_bytes()).hexdigest() != SHA256:
        raise RuntimeError('Unexpected Mediabunny archive checksum')
    target = ROOT / 'vendor' / 'subtitle-media'
    target.mkdir(parents=True, exist_ok=True)
    with tarfile.open(path) as archive:
        for name, result in {'package/LICENSE': 'LICENSE',
          'package/dist/bundles/mediabunny.min.mjs': 'mediabunny.min.mjs'}.items():
            e = archive.getmember(name)
            if not e.isfile():
                raise RuntimeError('Unexpected non-file archive entry')
            with archive.extractfile(e) as src, (target / result).open('wb') as dst:
                shutil.copyfileobj(src, dst)
