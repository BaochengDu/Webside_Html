#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
: "${APKTOOL_JAR:?Set APKTOOL_JAR to Apktool 2.12.1}"
[ "$#" = 2 ] || { echo "Usage: $0 official-2.0.24.apk output-unsigned.apk" >&2; exit 2; }
base=$(realpath "$1")
out=$(realpath -m "$2")
[[ "$base" != "$out" ]] || { echo 'Use a separate output path' >&2; exit 2; }
echo "34eaa465b349982c8c72f094f1efd93bd13857c6d049f3962ced004850b65085  $base" | sha256sum -c -
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
java -jar "$APKTOOL_JAR" d -p "$work/framework" -o "$work/decoded" "$base"
patch -d "$work/decoded" --batch --forward -p1 --fuzz=0 < "$here/startup.patch"
sed -i 's/versionCode: 38/versionCode: 39/; s/versionName: 2.0.24/versionName: 2.0.25/' "$work/decoded/apktool.yml"
java -jar "$APKTOOL_JAR" b -p "$work/framework" "$work/decoded" -o "$work/build.apk"
python3 "$here/verify_and_pack.py" "$base" "$work/build.apk" "$here/expected-unsigned-entries.sha256" "$out"
