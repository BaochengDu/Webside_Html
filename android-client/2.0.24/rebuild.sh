#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
  echo "Usage: APKTOOL_JAR=/path/to/apktool-2.12.1.jar $0 official-2.0.19.apk output-unsigned.apk [official-2.0.24.apk]" >&2
  exit 2
fi
base=$(realpath -- "$1")
out=$(realpath -m -- "$2")
: "${APKTOOL_JAR:?APKTOOL_JAR must refer to Apktool 2.12.1}"
[[ $base != "$out" ]] || { echo "Use a different output file" >&2; exit 2; }
expected=12cec0f57d39d0a038475bc08a77ee4cd74cbb3fd314f3cfe8c8b431b29e3779
echo "$expected  $base" | sha256sum -c -
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
java -jar "$APKTOOL_JAR" d -o "$work/decoded" "$base"
for p in assets-and-manifest framework photo chat; do
  patch --directory "$work/decoded" --batch --forward -p1 --fuzz=0 < "$here/$p.patch"
done
java -jar "$APKTOOL_JAR" b "$work/decoded" -o "$work/rebuilt.apk"
if [ "$#" -eq 3 ]; then
  official=$(realpath -- "$3")
  [[ "$official" != "$out" ]] || { echo "Do not overwrite the release APK" >&2; exit 2; }
  release_digest=34eaa465b349982c8c72f094f1efd93bd13857c6d049f3962ced004850b65085
  echo "$release_digest  $official" | sha256sum -c -
  java -jar "$APKTOOL_JAR" d --no-res -o "$work/official-smali" "$official"
  java -jar "$APKTOOL_JAR" d --no-res -o "$work/rebuilt-smali" "$work/rebuilt.apk"
  for dex in smali_classes3 smali_classes6; do
    diff -qr "$work/official-smali/$dex" "$work/rebuilt-smali/$dex"
  done
  echo "The two variable-layout secondary DEX files match the signed release as disassembled Smali."
fi
python3 "$here/verify_and_pack.py" "$base" "$work/rebuilt.apk" "$here/expected-unsigned-entries.sha256" "$out"
