# 潼Chat Android 2.0.25 启动热修（versionCode 39）

这是以 [2.0.24](https://github.com/BaochengDu/Webside_Html/releases/tag/toolkit-v2.0.24) APK 为基线的增量源码，不是原始完整 Gradle 工程。不包含签名文件、用户数据、构建中间产物或已签名 APK。

- 2.0.24 APK SHA-256: `34eaa465b349982c8c72f094f1efd93bd13857c6d049f3962ced004850b65085`
- 2.0.25 已签名 APK SHA-256: `81d80999105b164f02d75febff4d3e6525582cdc449168ce1a245df9fce803d4`
- 根因：启动读取后台下载记录时，空记录错误进入会抛出 `IOException` 的版本元数据构造器，旧代码只捕获 `RuntimeException`。补丁先判断是否有下载记录，并兼容无效的历史记录。编译时接口声明同时补齐构造器异常和非编译常量字段，确保后台校验读取真实版本、下载地址、长度和摘要。
- `startup.patch` 是正式包的 Smali 差异；`readable-src/` 附可读 Java 参考，并标明不应打入包中的构建接口声明。只改主 DEX 和带版本号的清单，不更改聊天记录、账号存储或其他资源。
- 2.0.24 和 2.0.25 字节码对照回归：空记录在 2.0.24 确认抛异常；2.0.25 空、无效和有效记录均通过。用户已在自己的手机确认 2.0.25 正常打开。

## 构建未签名安装包

需 Java、Apktool 2.12.1、Bash、GNU patch、Python 3。源补丁与正式包逐项比较，不包含发布私钥，不执行签名。

```sh
APKTOOL_JAR=/path/to/apktool-2.12.1.jar bash rebuild.sh official-2.0.24.apk tongchat-unsigned.apk
```
