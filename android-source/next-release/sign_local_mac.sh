#!/bin/bash
# Local-only signing on the owner's Mac. Never print or upload signing passwords.
set -euo pipefail
umask 077
set +x
[ "$#" -eq 2 ] || { echo "Usage: $0 aligned-unsigned.apk signed.apk"; exit 2; }
BASE="$HOME/Documents/TongChat-Android-Release/tools"
KS="$HOME/Documents/TongChat-Android-Signing/tongchat-v2-release.p12"
J=$(find "$BASE/jre" -type f -name java -print -quit)
SDK="$BASE/sdk/android-16"
CERT='75459136f1caa4d7045d3d3a2b8d47f6fc901262aee08ceed944a0447bc62145'
test -x "$J" && test -f "$KS" && test -f "$SDK/lib/apksigner.jar"
"$SDK/zipalign" -c -P 16 4 "$1"
badging=$("$SDK/aapt2" dump badging "$1")
grep -Fq "package: name='com.duyuetong.tongchat'" <<<"$badging"
export TONGCHAT_SIGNING_PASSWORD=$(/usr/bin/security find-generic-password -s 'TongChat Android Release Signing v2' -a 'com.duyuetong.tongchat' -w)
test -n "$TONGCHAT_SIGNING_PASSWORD"
trap 'unset TONGCHAT_SIGNING_PASSWORD' EXIT
"$J" -jar "$SDK/lib/apksigner.jar" sign --ks "$KS" --ks-type PKCS12 --ks-key-alias tongchat-v2 --ks-pass env:TONGCHAT_SIGNING_PASSWORD --key-pass env:TONGCHAT_SIGNING_PASSWORD --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false --out "$2" "$1"
unset TONGCHAT_SIGNING_PASSWORD
verification=$("$J" -jar "$SDK/lib/apksigner.jar" verify --verbose --print-certs "$2")
printf '%s\n' "$verification"
printf '%s\n' "$verification" | grep -Fqi "certificate SHA-256 digest: $CERT"
"$SDK/zipalign" -c -P 16 4 "$2"
badging=$("$SDK/aapt2" dump badging "$2")
grep -Fq "package: name='com.duyuetong.tongchat'" <<<"$badging"
shasum -a 256 "$2"
