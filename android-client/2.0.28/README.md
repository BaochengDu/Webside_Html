# 潼Chat Android 2.0.28（versionCode 42）

基于签名 Android 2.0.27 测试 APK 的增量源码。包名与签名未改。不是完整 Gradle 工程；不包含签名材料、账号或用户数据。

- 2.0.27 基线 SHA-256：`87ea96acd0adc725e7f5f94e8f78062b3d8f6c2b6e3e65b74c1fdbf6f0490aed`
- 2.0.28 签名构建 SHA-256：`466a3c7212dc4b40e3256bc19695ec101b139d76719ab76b241d96bee75fedb4`
- @bowen 本人页与访客视图在昵称区显示亮红底白字「站长」。经现有会话请求 `GET /api/social-profile?user=bowen`，须同时收到匹配的账号与布尔型 `is_site_owner:true`，不依据昵称推测。
- 保留本人的会员标签逻辑。APK 只改 `AndroidManifest.xml` 和 `classes4.dex`；启动代码、资源及第一 DEX 均未改。
- `tests` 对最终 APK 的第四 DEX 做转换后的 JVM 测试，28 项断言通过，涵盖同账号已确认会员缓存的离线回退。此检查并非真机。

## 重建未签名 APK

所需工具：Java、Python 3、zip、Apktool 2.12.1、ECJ、Android SDK 35 和 D8。指定这些工具的绝对路径：

```sh
APKTOOL_JAR=/path/to/apktool.jar ECJ_JAR=/path/to/ecj.jar ANDROID_JAR=/path/to/android.jar D8=/path/to/d8 \
  bash rebuild-unsigned.sh tongchat-2.0.27-signed.apk tongchat-2.0.28-unsigned.apk
```

脚本核对全部未签名 APK 条目摘要。未签名文件不能直接覆盖官方应用。
