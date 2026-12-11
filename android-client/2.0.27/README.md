# 潼Chat Android 2.0.27（versionCode 41）

基于 [官方 2.0.26 APK](https://github.com/BaochengDu/Webside_Html/releases/tag/toolkit-v2.0.26) 的增量源码，不是完整 Gradle 工程。不含任何签名材料、用户数据、APK 或访问令牌。

- 2.0.26 基线 SHA-256：`01807473ae3fd4a747610924ff68e166328d3032c0250d8e7dbd1a8d1dfdab21`
- 2.0.27 已签名构建 SHA-256：`87ea96acd0adc725e7f5f94e8f78062b3d8f6c2b6e3e65b74c1fdbf6f0490aed`
- 登录后，仅在自己的“我”页显示会员描边标签。从已有的自有账号缓存读取会员、永久标志，然后经认证的 `membership_status` 获取真实期限。永久会员显示「永久」，有实际期限的会员显示本地日期，缺失或错误的期限不会推测或替换为永久，非会员不显示。
- 原有启动、账号、聊天、通知、更新代码及资源未变；只更改清单版本、第四 DEX 中现有个人页的一个入口和新增助手类。
- `java/` 可读实现，`stubs/` 为编译接口，仅供构建；`tests/` 为实际 APK DEX 转换后逻辑测试的隔离测试夹具。

## 重建未签名 APK

所需工具：Java、Python 3、zip、Apktool 2.12.1、ECJ、Android SDK 35 和 D8。指定工具绝对路径：

```sh
APKTOOL_JAR=/path/to/apktool.jar ECJ_JAR=/path/to/ecj.jar ANDROID_JAR=/path/to/android.jar D8=/path/to/d8 \
  bash rebuild-unsigned.sh official-2.0.26.apk tongchat-unsigned.apk
```

脚本只重建和核验不含签名的文件，不能直接作为相同签名官方应用的覆盖安装包。
