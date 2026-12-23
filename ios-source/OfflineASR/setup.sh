#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p Vendor ../TongChat/LocalSpeechModel
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fetch() { curl -fL --retry 2 --connect-timeout 20 "$1" -o "$2"; }
check() { echo "$1  $2" | shasum -a 256 -c -; }
fetch https://github.com/k2-fsa/sherpa-onnx/releases/download/xcframework/sherpa-onnx-v2.0.4-ios-static.xcframework.zip "$work/sherpa.zip"
check 4a4e58ea56acfb240003cb2fcf15c88117b3afbc75e779ab7fa12c7a005c8979 "$work/sherpa.zip"
fetch https://github.com/csukuangfj/onnxruntime-libs/releases/download/v1.28.1/onnxruntime-ios-static-xcframework-1.28.1.xcframework.zip "$work/ort.zip"
check 992d8a0cc6014cccc3a7815c36bbff5e5a06833ea2c4d47dd43ef071f639cf9d "$work/ort.zip"
unzip -q -o "$work/sherpa.zip" -d Vendor
unzip -q -o "$work/ort.zip" -d "$work/ort"
find "$work/ort" -maxdepth 2 -name '*.xcframework' -type d -print0 | while IFS= read -r -d '' framework; do ditto "$framework" Vendor/onnxruntime.xcframework; done
fetch 'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-small-ctc-zh-int8-2025-04-01.tar.bz2' "$work/model.tar.bz2"
tar -xjf "$work/model.tar.bz2" -C "$work"
model="$(find "$work" -name 'model.int8.onnx' -type f -print -quit)"
check 68c9c943840f7d9cf3e8a4970ba50f404feb5277f611fa82b7e72267786fa84a "$model"
cp "$model" ../TongChat/LocalSpeechModel/model.int8.onnx
fetch https://duyuetong.com/vendor/video-subtitles-zh-tokens.txt "$work/tokens.txt"
check 6fed8c6c248516f38e7faa19404b57413e8ce259f1cbc1fa4aebc86eac32fdfd "$work/tokens.txt"
cp "$work/tokens.txt" ../TongChat/LocalSpeechModel/tokens.txt
