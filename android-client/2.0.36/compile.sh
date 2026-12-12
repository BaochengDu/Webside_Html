#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tools="${TOOLROOT:-/workspace/scratch/0b817fb410ff}"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/classes" "$stage/dex" helper-smali
rm -f helper-smali/MessageRowActions*.smali helper-smali/SocialUiFix*.smali
java -jar "$tools/apk-build/tooling/ecj.jar" -source 8 -target 8 -encoding UTF-8 -warn:none -cp "$tools/apk-build/tooling/android-35/android.jar" -d "$stage/classes" src/*.java stubs/*.java
"$tools/apk-build/tooling/android-15/d8" --min-api 24 --lib "$tools/apk-build/tooling/android-35/android.jar" --output "$stage/dex" "$stage"/classes/com/dubaocheng/toolkit/MessageRowActions*.class "$stage"/classes/com/dubaocheng/toolkit/SocialUiFix*.class
python - "$stage" <<'PY'
import pathlib,sys,zipfile
p=pathlib.Path(sys.argv[1])
with zipfile.ZipFile(p/'helper.apk','w') as z:z.write(p/'dex'/'classes.dex','classes.dex')
PY
java -jar "$tools/android205-integration/tooling/apktool.jar" d --no-res -o "$stage/decoded" "$stage/helper.apk"
cp "$stage"/decoded/smali/com/dubaocheng/toolkit/MessageRowActions*.smali helper-smali/
cp "$stage"/decoded/smali/com/dubaocheng/toolkit/SocialUiFix*.smali helper-smali/
