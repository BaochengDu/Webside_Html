# 潼Chat Android 2.0.18 源码增量层

这是 Android 2.0.18（versionCode 32，包名 `com.dubaocheng.toolkit`）发布包对应的源码增量，不是完整 Android Studio 或 Gradle 工程。原始 2.0.17 工程未找回，需使用下方指定的官方 2.0.17 APK 作为构建底包。不要把 `stubs/` 下的占位接口打进安装包。

| 校验项 | SHA-256 |
| --- | --- |
| 官方 2.0.17 底包 | `048372e63c8d94b5d62662277fb2d6b8d5ab884651748364a88145c2bd42b117` |
| 官方 2.0.18 发布包 | `eb8ad1418f297528da3317b70c63ca909bd200dd81c5298e364a0b7f34e83d83` |
| 现有 Android 发布证书指纹 | `cc3b493d53efd79ba376bfd425449a2a827ad35efd636c45927b35d2a9d9d9ae` |

### 构建说明
1. 将校验通过的 2.0.17 底包放为本目录 `base.apk`，用 Apktool 2.12.1 执行 `apktool d -f -r base.apk -o decoded`，再执行 `python3 hook.py`。
2. 用 Android API 35 的 `android.jar` 和 Eclipse ECJ 3.40.0 以 Java 8 目标编译 `stubs/*.java`（供编译解析底包接口），再以其产物为类路径编译 `src/*.java`；只将 `src/` 的编译产物交给 D8（`--min-api 24`），输出到 `addon/classes.dex`。
3. 执行 `apktool b patched`、`python3 pack.py`，对 `unsigned.apk` 做 16 KiB ZIP 对齐，再用原发行签名证书对应的私钥签名。仓库不提供签名私钥、密码、访问令牌或 APK 底包。其他签名无法覆盖安装官方版本，请勿为测试先卸载旧版。
4. 后端变更参考 `backend/`，它们不是客户端安装包的一部分。功能说明和出包检查见 [CANDIDATE.md](CANDIDATE.md)。

2.0.18 的包结构、签名和对齐已做静态验证；没有 Android 真机启动验收记录。新构建或发布前应补测覆盖安装、启动、收发图片、注册及云端服务。
