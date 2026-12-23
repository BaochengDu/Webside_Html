# 潼Chat Android 2.0.61 · 粉紫蓝主题升级（未签名）

以用户已批准并指定的新包 com.duyuetong.tongchat / 2.0.60 / versionCode 74 精确内容为基准；2.0.61 / 75 是独立的下一版本，签名证书需沿用新包的专用签名器。原旧包 com.dubaocheng.toolkit 不覆盖。
本目录无需签名密钥，不包含任何用户数据，不能直接安装未签名 APK。

视觉：浅粉 #FFF5FC、浅紫 #F2EAFE、淡蓝 #E2ECFF，强调 #A35CE0 / #7550B8，文字深梅色 #30213E，软粉按钮 #FFD8EF。保留可切换深色主题；原生对话框、聊天头和气泡、发现、账号、朋友圈、钱包、轻应用、会议/离线工具以及联机大厅控制颜色已更新。游戏胜负/棋盘/花色、媒体实际画面/字幕、红绿错误和状态提示不做全局替换。

### 精确变更
原 2.0.60 未对齐候选 SHA-256: 66838fd55cd909590132e2a8b3ff94f27b724dd7adb9b702b370bfcb153d5f54。
构建脚本同时接受与基准精确内容相同的已签名 2.0.60；不会复制旧签名条目。

- theme_native_plan.json：审核过的方法及精确 DEX 偏移、预期旧字节和新字节，含 170 个非重叠位置（8 个应用 DEX 与 Theme.Bowen ARSC），每个原条目 SHA 校验。没有通用二进制颜色替换、没有网络/交易/数据逻辑变更。原深色映射 21 个键重新排序且保留原跳转，黄色 UI 旧主题在深色中转梅紫。
- theme_css_suffixes.json：4 个已有 CSS 条目的限定主题控制覆层；不改 HTML、JS、联机机制、媒体数据。
- 版本名/号：2.0.61/75，原包名及原新包 OTA 路径、Logo/模型全部不变。
- 对齐前候选 SHA 256: c606573fa1a29927895cb56c7004f946686bc33384f26e12519b65b5d509cd9e。
- 已对齐未签名 APK SHA-256: 9429da09f11e66676c3bfcaf4a9ec1dc8fdd6322f978ca1940ef0da2d719befb。

### 构建
将精确 2.0.60 APK 放在目录中（可为相应已签名正式包），使用 Android Build Tools 36：
```sh
export ANDROID_BUILD_TOOLS=/path/to/build-tools/36
python3 build_pastel_android_2_0_61.py --base TongChatNext-2.0.60-UNSIGNED-UNALIGNED.apk
"$ANDROID_BUILD_TOOLS/zipalign" -P 16 -f 4 TongChatNext-2.0.61-UNSIGNED-UNALIGNED.apk TongChatNext-2.0.61-UNSIGNED.apk
python3 test_pastel_android_2_0_61.py
```

验证：14 个精确变更条目、266 个其余条目逐项原样。Android 官方 aapt2 检查包名/版本号/主 Activity/系统 theme，DEX checksum 与 dexdump、ZIP CRC 和 16KiB 对齐检查通过。原聊天图片重试函数/UUID 日志的关键指令逐字节相同、原联机功能 JS 相同、原签名/OTA 新包体系与定版 Logo 不改动。
未签名也未实际 Android 真机 ART 运行；须原定新包密钥签名之后做首次安装/覆盖安装、主界面、深浅主题、原生弹窗、消息、相册、钱包及联机功能的实机验收，再考虑正式发布。
