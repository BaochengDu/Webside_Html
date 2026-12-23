# 潼Chat Android 2.0.60 候选（未签名，不可安装）

版本：2.0.60 / versionCode 74；原包名 com.dubaocheng.toolkit，minSDK 24 / targetSDK 34 不变。原正式 APK SHA256 fd3bb5ac70b9c3e67c9c6df4c10dc3903ca94416722bffdf6f6570f4cd510a66。仅三份联机游戏前端资产、binary AndroidManifest 的版本值和 classes3.dex 精确聊天菜单补丁有变化，另外 275 个原始文件解压内容完全相同；旧签名元数据删除，未生成新签名。候选 APK 已通过官方 Android SDK Build Tools 36 的 aapt2 清单检查、zipalign 16KiB 对齐检查和 zip CRC 校验。

最后一次已核验的 unsigned APK SHA256（未签名；临时环境重置后可按本说明重建）: 04ca66200749d152627186cf0ffe6e6ce50e7750a776a0167431807da7d16ade。

原 APK v2/v3 签名通过，SHA256 证书指纹：
cc3b493d53efd79ba376bfd425449a2a827ad35efd636c45927b35d2a9d9d9ae
(CN=Baocheng Avatar Distribution)

复现：
1. 从[原官方 release](https://github.com/BaochengDu/Webside_Html/releases/tag/toolkit-v2.0.59)下载固定版本 APK（名称 official-2.0.59.apk，SHA256 必须相符）。
2. 将覆盖包解压到 merged/，运行 prepare_unsigned_android_candidate.py，生成未对齐候选。
3. 用官方 Build Tools 36 zipalign -P 16 -f 4 对齐未签名 APK，并用 zipalign -c -P 16 4 检查。
4. 在原签名保管环境用原私钥签名，不需要任何新密钥。签名后用官方 apksigner verify --verbose --print-certs 检查 v2/v3 和指纹完全相同，用 aapt2 dump badging 检查包名及 2.0.60/74。不要上传签名私钥、凭据、密码。
5. 真机覆盖安装及各项功能回归通过后才录入正式 release 元数据，未验证前不要让用户卸载旧版本或下载候选。

现状：旧 GitHub Android 发布 workflow 只上传预签名 APK，无法代替原出包签名器。没有原始 2.0.59 Gradle 工程本身不是此次资源覆盖的障碍，但未找到并使用原官方签名保管环境前不能正式发布。

源文件：`merged/assets/preview-hub/online-games.{html,mjs,css}`。与现有 Android 2.0.59 WebView 的内置游戏页面结构和相对 API 吻合，保留自动入房/失效邀请路由和最后一手结算。仅适用于官方基准 APK。

移动浏览器模拟测试（非 Android 真机）：安装 Python Playwright、Chromium，运行：
```sh
mkdir -p qa-site/android-feature-trials
unzip -j official-2.0.59.apk 'assets/preview-hub/*' -d qa-site/android-feature-trials
cp merged/assets/preview-hub/* qa-site/android-feature-trials/
CHROMIUM_BIN="$(command -v chromium)" python3 test_android_overlay.py
```
验证断线提示、恢复、真实 touch 滑选、循环提示、系统返回历史拦截、取消/确认判负、排行榜、邀请自动加入、失效邀请重定向。请求全部模拟，不真实操作生产房间。

## 原生聊天功能菜单

在官方 2.0.59 的 classes3.dex 上仅删除第四个独立「重试发图」按钮，保留相册、拍摄、转潼币。重进同会话发现原待发送文件时走原有同账号、同会话、固定 UUID 的幂等重试流程。不改变原图片缓存和记录。`patch_chat_retry_tile.py` 针对固定基准 DEX SHA-256 `30344261e68accbf1d7a31cd5d21a060add0456096b0465fec734865b66f6ea8`，修改后必须为 `82b239e648cedc8d45bafd57b8f32688d3a24055478f4443407485ab8ad264a2`。`python3 test_chat_retry_patch.py official-2.0.59.apk` 静态验证；真机仍需原签名后验收。
