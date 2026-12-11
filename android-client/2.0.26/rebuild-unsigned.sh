#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
: "${APKTOOL_JAR:?Apktool 2.12.1 is required}"
: "${ECJ_JAR:?Eclipse Java compiler jar is required}"
: "${ANDROID_JAR:?Android SDK platform 35 android.jar is required}"
: "${D8:?Set D8 to Android build-tools d8 path}"
[[ $# = 2 ]] || { echo "Usage: $0 official-2.0.25.apk output-unsigned.apk" >&2; exit 2; }
base=$(realpath -- "$1")
out=$(realpath -m -- "$2")
[[ "$base" != "$out" ]] || { echo "Use different output path" >&2; exit 2; }
echo "81d80999105b164f02d75febff4d3e6525582cdc449168ce1a245df9fce803d4  $base" | sha256sum -c -
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
mkdir -p add-classes add-dex raw
java -jar "$APKTOOL_JAR" d -p "$tmp/framework" -o decoded "$base"
java -jar "$ECJ_JAR" -proc:none -encoding UTF-8 -source 8 -target 8 -cp "$ANDROID_JAR" -d add-classes "$root"/stubs/*.java "$root"/java/*.java
"$D8" --min-api 24 --lib "$ANDROID_JAR" --classpath add-classes --output add-dex add-classes/com/dubaocheng/toolkit/NextAccountUi*.class
cp add-dex/classes.dex raw/
(cd raw && zip -q ../new-delta.apk classes.dex)
java -jar "$APKTOOL_JAR" d --no-res -p "$tmp/framework" -o delta-code new-delta.apk
cp delta-code/smali/com/dubaocheng/toolkit/NextAccountUi*.smali decoded/smali/com/dubaocheng/toolkit/
python3 "$root/hook.py" decoded
java -jar "$APKTOOL_JAR" b -p "$tmp/framework" decoded -o rebuilt.apk
python3 "$root/pack.py" "$base" rebuilt.apk "$out"
python3 - "$root/expected-unsigned-entries.sha256" "$out" <<'PY'
from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
import sys
check=Path(sys.argv[1]).read_text().splitlines()
with ZipFile(sys.argv[2]) as z:
    for line in check:
        expected,name=line.split('  ',1)
        assert sha256(z.read(name)).hexdigest()==expected,name
print(f'{len(check)} unsigned release entry digests match.')
PY
