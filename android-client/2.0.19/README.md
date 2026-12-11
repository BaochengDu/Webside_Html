# 潼Chat Android 2.0.19 启动修复源码

本目录是 2.0.19（versionCode 33）的增量源码，不是完整 Android Studio 工程。它以正式 2.0.18 APK 为底包，保留签名之外的其他功能和资源。修复通知模块把字符串寄存器传给 Context 参数导致的启动验证失败；免打扰检查使用当前账号，不使用通知缓存的散列标识。

- [正式 2.0.18 底包](https://github.com/BaochengDu/Webside_Html/releases/download/toolkit-v2.0.18/BowenToolkit-2.0.18.apk) SHA-256：`eb8ad1418f297528da3317b70c63ca909bd200dd81c5298e364a0b7f34e83d83`
- [正式 2.0.19 APK](https://github.com/BaochengDu/Webside_Html/releases/download/toolkit-v2.0.19/BowenToolkit-2.0.19.apk) SHA-256：`12cec0f57d39d0a038475bc08a77ee4cd74cbb3fd314f3cfe8c8b431b29e3779`
- 发行证书 SHA-256：`cc3b493d53efd79ba376bfd425449a2a827ad35efd636c45927b35d2a9d9d9ae`
- 正式 APK 与站长在小米手机上覆盖安装、启动通过的测试包字节一致。

## 构建

1. 下载并校验底包，放到本目录命名为 `base.apk`；用 Apktool 2.12.1 执行 `apktool d -r base.apk -o decoded`。
2. 执行 `python3 fix_notices.py`、`apktool b decoded -o assembled.apk`，再执行 `unzip -p assembled.apk classes.dex > classes.dex`。
3. 执行 `python3 pack.py`。构建器保留原始资源与其余 DEX，修改 binary manifest 的版本以及主 DEX。用 Android Build Tools 35 对 `unsigned.apk` 进行 16 KiB ZIP 对齐，再用原发布密钥签名并验证。仓库不提供私钥或密码。

以构建脚本复建的全部未签名 APK 文件条目已与正式包逐字节比对通过。
