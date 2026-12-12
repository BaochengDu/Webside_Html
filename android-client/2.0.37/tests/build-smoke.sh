#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"; tools="${TOOLROOT:-/workspace/scratch/0b817fb410ff}"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
mkdir -p "$work/classes" "$work/dex"
api="$tools/apk-build/tooling/android-35/android.jar"
java -jar "$tools/apk-build/tooling/ecj.jar" -source 8 -target 8 -encoding UTF-8 -warn:none -cp "$api" -d "$work/classes" ../src/*.java ../stubs/*.java WindowSmoke.java
"$tools/apk-build/tooling/android-15/d8" --min-api 24 --lib "$api" --output "$work/dex" "$work"/classes/com/dubaocheng/toolkit/WindowSmoke*.class
cp "$work/dex/classes.dex" WindowSmoke.dex
