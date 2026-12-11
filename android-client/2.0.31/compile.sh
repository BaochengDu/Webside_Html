#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
dest="${1:-$root/android231-recovery/helper-smali}"
jar="$root/apk-build/tooling/android-35/android.jar"
mkdir -p "$work/classes" "$work/dex" "$dest"
java -jar apk-build/tooling/ecj.jar -source 8 -target 8 -encoding UTF-8 -warn:none -cp "$jar" -d "$work/classes" android231-recovery/src/*.java android231-recovery/stubs/*.java
apk-build/tooling/android-15/d8 --min-api 24 --lib "$jar" --output "$work/dex" "$work"/classes/com/dubaocheng/toolkit/{AvatarVoiceAndroid*,VoicePolicy*}.class
python3 - "$work" <<'PY'
from pathlib import Path
from zipfile import ZipFile
import sys
p=Path(sys.argv[1])
with ZipFile(p/'helper.apk','w') as out:out.write(p/'dex'/'classes.dex','classes.dex')
PY
java -jar android205-integration/tooling/apktool.jar d --no-res -o "$work/decoded" "$work/helper.apk"
cp "$work"/decoded/smali/com/dubaocheng/toolkit/*.smali "$dest/"

