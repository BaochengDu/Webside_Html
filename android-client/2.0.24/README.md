# 潼Chat Android 2.0.24（versionCode 38）
   
这是能从公开的 2.0.19 APK 重建 2.0.24 的**增量源码**，不是完整的原始 Gradle 工程。合并了 2.0.20–2.0.24 各阶段的累计修改，不需要找到中间测试包。没有源码签名密码、私钥、用户数据或已签名安装包。

| | APK SHA-256 |
|---|---|
| [2.0.19 基线](https://github.com/BaochengDu/Webside_Html/releases/tag/toolkit-v2.0.19) | `12cec0f57d39d0a038475bc08a77ee4cd74cbb3fd314f3cfe8c8b431b29e3779` |
| [2.0.24 发行](https://github.com/BaochengDu/Webside_Html/releases/tag/toolkit-v2.0.24) | `34eaa465b349982c8c72f094f1efd93bd13857c6d049f3962ced004850b65085` |

- `assets-and-manifest.patch`：版本、视频字幕提示、小游戏修复、后台更新声明。
- `framework.patch`：原生界面与会议纪要入口、聊天滚动、后台更新与通知调度等。
- `photo.patch` 和 `chat.patch`：图片发送与聊天更新。
- `readable-src/`：可读 Java 源码，供维护最新消息滚动和后台更新。构建使用上面的 Smali 补丁。
- `expected-unsigned-entries.sha256`：签名条目以外的文件内容参考校验表，来自公开发行版。

## 构建与验证

需要 Java、[Apktool 2.12.1](https://github.com/iBotPeaches/Apktool/releases/tag/v2.12.1)、Bash、GNU patch 和 Python 3。安装包本身需要合法签名才可安装；本脚本不会签名。

```sh
APKTOOL_JAR=/path/to/apktool-2.12.1.jar bash rebuild.sh official-2.0.19.apk tongchat-unsigned.apk
# 若另备 2.0.24 发行 APK，可额外校验二级 DEX 的反汇编内容
APKTOOL_JAR=/path/to/apktool-2.12.1.jar bash rebuild.sh official-2.0.19.apk tongchat-unsigned.apk official-2.0.24.apk
```

与 2.0.24 官方 APK 对照，清单、资源、主 DEX 等 68/70 个非签名条目的字节一致。重新汇编的 `classes3.dex` 与 `classes6.dex` 字节布局不同，但完整反汇编树逐文件对照一致；第三个参数可以重新执行这项检查。未签名输出不能覆盖官方已签名版本，也不是公开 APK 的逐字节副本。
