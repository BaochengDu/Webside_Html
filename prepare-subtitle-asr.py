#!/usr/bin/env python3
"""Stage two pinned open-source upstream distributions as same-origin assets."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile

NPM_URL = 'https://registry.npmjs.org/sherpa-onnx/-/sherpa-onnx-2.0.3.tgz'
NPM_SHA = '9937fb87a9c18f62bc9f1d2916ce652bdc90dfe25bbe9425e1147e88de0b5eb3'
MODEL_ID = 'sherpa-onnx-streaming-zipformer-small-ctc-zh-int8-2025-04-01'
MODEL_URL = f'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/{MODEL_ID}.tar.bz2'
MODEL_ARCHIVE_SHA = 'b3b309f7ce4a737195fcc6963ea19b0653a7d3401580af5ae0d3e284cbb71f0b'
MODEL_SHA = '68c9c943840f7d9cf3e8a4970ba50f404feb5277f611fa82b7e72267786fa84a'
TOKENS_SHA = '6fed8c6c248516f38e7faa19404b57413e8ce259f1cbc1fa4aebc86eac32fdfd'
LICENSE_URL = 'https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/v2.0.3/LICENSE'
LICENSE_SHA = 'cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30'
WASM_ASSETS = ('sherpa-onnx-wasm-nodejs.js', 'sherpa-onnx-wasm-nodejs.wasm', 'sherpa-onnx-asr.js')

# The official distribution already contains a worker branch and MEMFS. Its
# node build nevertheless imports path unconditionally and mounts NODERAWFS.
# In our worker we use only MEMFS, never NODEFS or an OS filesystem.
REPLACEMENTS = (
    ('var nodePath=require("path");',
     'var nodePath=ENVIRONMENT_IS_NODE?require("path"):globalThis.subtitleAsrPath;'),
    ('if(ENVIRONMENT_IS_NODE){NODEFS.staticInit()}if(!ENVIRONMENT_IS_NODE){throw new Error("NODERAWFS is currently only supported on Node.js environment.")}',
     'if(ENVIRONMENT_IS_NODE){NODEFS.staticInit()}'),
    ('for(var _key in NODERAWFS){FS[_key]=_wrapNodeError(NODERAWFS[_key])}',
     'if(ENVIRONMENT_IS_NODE){for(var _key in NODERAWFS){FS[_key]=_wrapNodeError(NODERAWFS[_key])}}')
)

def digest(path):
    hash_ = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            hash_.update(chunk)
    return hash_.hexdigest()

def verify(path, expected):
    if digest(path) != expected:
        raise ValueError(f'Checksum failed: {path.name}')

def obtain(option, temp, name, url, sha):
    path = option or (temp / name)
    if option is None:
        subprocess.run(['curl', '--fail', '--location', '--silent', '--show-error',
                        '--retry', '3', '--max-time', '90', '-o', str(path), url], check=True)
    verify(path, sha)
    return path

def extract(archive, paths, stage):
    with tarfile.open(archive, 'r:*') as tar:
        for name, filename in paths.items():
            entry = tar.getmember(name)
            if not entry.isfile():
                raise ValueError(f'Unexpected nonfile {name}')
            with tar.extractfile(entry) as source, (stage / filename).open('wb') as out:
                shutil.copyfileobj(source, out)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=Path(__file__).parent / 'vendor/subtitle-asr')
    parser.add_argument('--npm-archive', type=Path)
    parser.add_argument('--model-archive', type=Path)
    parser.add_argument('--license', type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        temp = Path(tmp)
        stage = temp / 'assets'
        stage.mkdir()
        npm = obtain(args.npm_archive, temp, 'sherpa.tgz', NPM_URL, NPM_SHA)
        model = obtain(args.model_archive, temp, 'model.tar.bz2', MODEL_URL, MODEL_ARCHIVE_SHA)
        license_ = obtain(args.license, temp, 'LICENSE', LICENSE_URL, LICENSE_SHA)
        extract(npm, {f'package/{a}': a for a in WASM_ASSETS}, stage)
        extract(model, {f'./{MODEL_ID}/{a}': a for a in ('model.int8.onnx', 'tokens.txt')}, stage)
        verify(stage / 'model.int8.onnx', MODEL_SHA)
        verify(stage / 'tokens.txt', TOKENS_SHA)
        runtime = stage / WASM_ASSETS[0]
        script = runtime.read_text()
        for before, after in REPLACEMENTS:
            if script.count(before) != 1:
                raise ValueError('Pinned runtime patch no longer matches')
            script = script.replace(before, after)
        runtime.write_text('/* Browser Worker MEMFS adaptation of sherpa-onnx 2.0.3. */\n' + script)
        shutil.copyfile(license_, stage / 'LICENSE.txt')
        args.output.mkdir(parents=True, exist_ok=True)
        for file in sorted(stage.iterdir()):
            shutil.copyfile(file, args.output / file.name)
            print(f'{file.name}: {file.stat().st_size} bytes, SHA-256 {digest(file)}')

if __name__ == '__main__':
    main()
