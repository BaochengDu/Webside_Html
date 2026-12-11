#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
: "${APKTOOL_JAR:?Apktool 2.12.1 is required}"
: "${ECJ_JAR:?Eclipse Java compiler jar is required}"
: "${ANDROID_JAR:?Android SDK platform 35 android.jar is required}"
: "${D8:?Set D8 to Android build-tools d8 path}"
[[ $# = 2 ]] || { echo "Usage: $0 official-2.0.26.apk output-unsigned.apk" >&2; exit 2; }
base=$(realpath -- "$1"); out=$(realpath -m -- "$2")
[[ "$base" != "$out" ]] || { echo "Use different output path" >&2; exit 2; }
echo "01807473ae3fd4a747610924ff68e166328d3032c0250d8e7dbd1a8d1dfdab21  $base" | sha256sum -c -
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
mkdir -p jc d8 raw
java -jar "$APKTOOL_JAR" d -p "$tmp/framework" -o decoded "$base"
java -jar "$ECJ_JAR" -proc:none -encoding UTF-8 -source 8 -target 8 -cp "$ANDROID_JAR" -d jc "$root"/stubs/*.java "$root"/java/*.java
"$D8" --min-api 24 --lib "$ANDROID_JAR" --classpath jc --output d8 jc/com/dubaocheng/toolkit/OwnMembership*.class
cp d8/classes.dex raw/classes.dex
(cd raw && zip -q ../delta.apk classes.dex)
java -jar "$APKTOOL_JAR" d --no-res -p "$tmp/framework" -o delta delta.apk
cp delta/smali/com/dubaocheng/toolkit/OwnMembership*.smali decoded/smali_classes4/com/dubaocheng/toolkit/
python3 "$root/hook.py" decoded
java -jar "$APKTOOL_JAR" b -p "$tmp/framework" decoded -o rebuilt.apk
python3 "$root/pack.py" "$base" rebuilt.apk "$out"
python3 - "$root/expected-unsigned-entries.sha256" "$out" <<'PY'
from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
import sys
expected=dict(line.split('  ',1)[::-1] for line in Path(sys.argv[1]).read_text().splitlines())
with ZipFile(sys.argv[2]) as z:
    assert set(expected)==set(z.namelist())
    for name,digest in expected.items():
        assert sha256(z.read(name)).hexdigest()==digest,name
print(f'{len(expected)} unsigned release entry digests match.')
PY
