#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
: "${APKTOOL_JAR:?Set APKTOOL_JAR to Apktool 2.12.1}"
[[ $# = 2 ]] || { echo "Usage: $0 official-2.0.28.apk output-unsigned.apk" >&2; exit 2; }
base=$(realpath -- "$1")
out=$(realpath -m -- "$2")
[[ "$base" != "$out" && ! -e "$out" ]]
echo "466a3c7212dc4b40e3256bc19695ec101b139d76719ab76b241d96bee75fedb4  $base" | sha256sum -c -
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
java -jar "$APKTOOL_JAR" d -p "$tmp/framework" "$base" -o "$tmp/decoded"
python3 "$root/peer/apply-hooks.py" "$tmp/decoded"
cp "$root"/peer/smali/*.smali "$tmp/decoded/smali_classes4/com/dubaocheng/toolkit/"
cp "$root"/updater/smali/*.smali "$tmp/decoded/smali/com/dubaocheng/toolkit/"
python3 - "$tmp/decoded/apktool.yml" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
assert 'versionCode: 42' in s and 'versionName: 2.0.28' in s
p.write_text(s.replace('versionCode: 42','versionCode: 43').replace('versionName: 2.0.28','versionName: 2.0.29'))
PY
java -jar "$APKTOOL_JAR" b -p "$tmp/framework" "$tmp/decoded" -o "$tmp/rebuilt.apk"
python3 "$root/pack_candidate.py" "$base" "$tmp/rebuilt.apk" "$out" classes.dex classes4.dex > "$tmp/hashes"
cmp "$tmp/hashes" "$root/expected-unsigned-entries.sha256"
