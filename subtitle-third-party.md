# 视频字幕第三方组件

- [sherpa-onnx v2.0.3](https://github.com/k2-fsa/sherpa-onnx/tree/v2.0.3) 和 Zipformer CTC 普通话 int8 模型：见 [授权与修改说明](subtitle-asr-NOTICES.md)。
- [Mediabunny 1.66.5 源代码](https://registry.npmjs.org/mediabunny/-/mediabunny-1.66.5.tgz)，[MPL 2.0 许可](https://github.com/Vanilagy/mediabunny/blob/v1.66.5/LICENSE)。发布包中的库未作修改。
- [Transformers.js](https://github.com/huggingface/transformers.js)（Apache-2.0）。英文自动翻译优先使用浏览器内置功能，备用模型是 [Helsinki-NLP OPUS-MT](https://huggingface.co/Helsinki-NLP/opus-mt-zh-en)（CC BY 4.0），[Xenova](https://huggingface.co/Xenova/opus-mt-zh-en) 转换并量化。按需从 jsDelivr 和 Hugging Face 下载程序／权重；翻译输入不发送到这些站点。
- 本地识别按需下载开源模型和运行组件（Hugging Face、jsDelivr），这些下载不含音频文件。
- 百度选项只在确认后上传 16 kHz 单声道 PCM 音频，服务器转交 [百度文件转写极速版](https://ai.baidu.com/ai-doc/SPEECH/vmwdf1wj7)；服务端不主动持久保存录音。试用计数不包含音频和字幕。
