# Mandarin pronunciation recognizer

The video subtitle workbench uses the Apache-2.0 licensed Sherpa-ONNX 2.0.3
WebAssembly package (Xiaomi Corporation, Fangjun Kuang and other contributors)
and the official Mandarin Zipformer Small CTC int8 2025-04-01 model.
The weights are 26,342,340 bytes, exactly the model also used by the Android
version 1.2.0. The WASM runtime is 15,660,851 bytes before transfer compression.

- Recognizer: https://github.com/k2-fsa/sherpa-onnx/tree/v2.0.3
- JavaScript/WASM package: https://www.npmjs.com/package/sherpa-onnx/v/2.0.3
- Model and model licence: https://huggingface.co/csukuangfj/sherpa-onnx-streaming-zipformer-small-ctc-zh-int8-2025-04-01
- The WASM uses ONNX Runtime: https://github.com/microsoft/onnxruntime/blob/main/LICENSE

The original distribution targets Node.js, but also ships an Emscripten web
worker environment. The build helper makes three localized changes to enable
the bundled memory filesystem in the worker. Model binaries are not modified.
The worker fetches only fixed, same-origin public asset paths. Media samples
are received from the page as an in-memory transferred typed array, never
sent in requests.
