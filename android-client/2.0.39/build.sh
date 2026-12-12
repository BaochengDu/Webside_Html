#!/usr/bin/env bash
set -euo pipefail
stage=$(cd "$(dirname "$0")" && pwd)
work=$1
root=$(dirname "$stage")
cd "$root"
apktool="$root/android205-integration/tooling/apktool.jar"
tool="$root/apk-build/tooling/android-15"
android="$root/apk-build/tooling/android-35/android.jar"
ecj="$root/apk-build/tooling/ecj.jar"
printf '49665ea891f97f02c2a0a6defd27fffe1cf56a9f7905d4fedc010e38ced5fde5  %s\n' "$work/base.apk" | sha256sum -c -
java -jar "$apktool" d -r -f "$work/base.apk" -o "$work/decoded"
(cd "$work/decoded"; patch -p1 < "$stage/tongchat-next-android-48h-cache.patch"; patch -p1 < "$stage/tongchat-next-discover-android.patch")
python "$stage/integrate.py" "$work/decoded"
mkdir -p "$work/classes" "$work/addon" "$work/test"
java -jar "$ecj" -8 -warn:none -cp "$android" -d "$work/classes" $(find "$stage/src" "$stage/stub" -name '*.java')
"$tool/d8" --min-api 24 --lib "$android" --output "$work/addon" "$work"/classes/com/dubaocheng/toolkit/{Travel*,CivilDate}.class
java -jar "$ecj" -8 -warn:none -cp "$android:$work/classes" -d "$work/test" "$stage/test/TravelContractTest.java"
java -cp "$android:$work/classes:$work/test" com.dubaocheng.toolkit.TravelContractTest
java -jar "$apktool" b "$work/decoded" -o "$work/reassembled.apk"
python "$stage/pack.py" "$work"
"$tool/zipalign" -P 16 -f 4 "$work/unsigned.apk" "$stage/BowenToolkit-2.0.39-unsigned.apk"
"$tool/zipalign" -P 16 -c 4 "$stage/BowenToolkit-2.0.39-unsigned.apk"
"$tool/aapt" dump badging "$stage/BowenToolkit-2.0.39-unsigned.apk" | sed -n '1,3p'
sha256sum "$stage/BowenToolkit-2.0.39-unsigned.apk"
