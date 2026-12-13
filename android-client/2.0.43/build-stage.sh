#!/usr/bin/env bash
# Writes stage files only. Never signs or publishes.
set -euo pipefail
S=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$S/../.." && pwd)
BASE=$1
W=$2
APKTOOL="$ROOT/android205-integration/tooling/apktool.jar"
BT="$ROOT/apk-build/tooling/android-15"
SDK="$ROOT/apk-build/tooling/android-35/android.jar"
ECJ="$ROOT/apk-build/tooling/ecj.jar"
[ -f "$BASE" ] && [ ! -e "$W" ]
echo "52f024d23b202be7654b20c8b16a9b4aec3c28d8864363e8f844e577aeea2dd8  $BASE" | sha256sum -c -
mkdir -p "$W"/{classes,addon}
java -jar "$APKTOOL" d -r -f "$BASE" -o "$W/decoded"
python "$S/apply.py" "$W/decoded"
java -jar "$ECJ" -8 -warn:none -cp "$SDK" -d "$W/classes" $(find "$S/src" "$S/stub" -name '*.java')
"$BT/d8" --min-api 24 --lib "$SDK" --output "$W/addon" "$W"/classes/com/dubaocheng/toolkit/MomentsProgress*.class
java -jar "$APKTOOL" b "$W/decoded" -o "$W/reassembled-test-only.apk"
unzip -p "$W/reassembled-test-only.apk" classes.dex > "$W/classes.dex"
"$BT/dexdump" -d "$W/addon/classes.dex" > "$W/addon-dexdump.txt"
# Handoff inputs: replace original classes.dex; install addon/classes.dex as classes9.dex.
sha256sum "$W/classes.dex" "$W/addon/classes.dex"
