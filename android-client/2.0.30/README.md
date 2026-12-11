# 潼Chat Android 2.0.30

这是相对正式版 2.0.29 的原生增量源码，不是完整 Gradle 工程。`src/` 是本次语音逻辑，`helper-smali/` 为已编译的对应代码，`patch.py` 接收 apktool 解包目录和 `helper-smali` 路径。应用补丁后将版本设为 2.0.30（44），使用与 2.0.29 兼容的 apktool 重建并使用发行密钥签名。此目录不含发行密钥、账号数据或语音素材。
