# 潼Chat Android 2.0.60（新包身份）可复现源码覆盖

用户批准的正式图标：Logo 大图标版，源文件 SHA-256：052d57c042eeefd13dbbd087c0bf91587226676859ca6e1bd7e84c7de5a54b3d。
新安装身份：com.duyuetong.tongchat，2.0.60 / versionCode 74，更新通道 /android-release/tongnew.json，官网 APK 路径前缀 /android-release/TongChatNext-。
该包与旧 com.dubaocheng.toolkit 独立安装，旧应用及其本机数据不会被这个包覆盖；原生 Java 类命名仍保留原包以兼容各组件。本项目仍共用原服务端用户账号。

以官方旧版 2.0.59 APK（SHA-256 fd3bb5ac70b9c3e67c9c6df4c10dc3903ca94416722bffdf6f6570f4cd510a66，71966935 bytes）为基准，严格按以下步骤复现。不包含旧 APK、签名材料、用户数据或者本机数据库。原 Android 完整 Gradle 工程未找回，使用项目既有的精准增量覆盖方式。

## 构建（未签名）
在 Android SDK Build Tools 36 和 Python Pillow 环境中：
```sh
curl -fL 'https://github.com/BaochengDu/Webside_Html/releases/download/toolkit-v2.0.59/BowenToolkit-2.0.59.apk' -o official-2.0.59.apk
python3 test_chat_retry_patch.py official-2.0.59.apk
python3 prepare_unsigned_android_candidate.py
# branding_assets.json 是已校验的定版图标像素；如有批准的原图，可重建：
# python3 prepare_branding_assets.py logo-source.png
python3 build_new_android_app.py
"$ANDROID_BUILD_TOOLS/zipalign" -P 16 -f 4 TongChatNext-2.0.60-UNSIGNED-UNALIGNED.apk TongChatNext-2.0.60-UNSIGNED.apk
python3 test_new_android_candidate.py
```

已验证候选：
- 对齐未签名 APK：SHA-256 5b911438c595c3142347c8ec9d8d9ada4b201f3c65277a096231e1524ebd3a2c。
- 精确原生聊天菜单 DEX：82b239e648cedc8d45bafd57b8f32688d3a24055478f4443407485ab8ad264a2。
- 已定版图标 JSON：231862b93d0615878def9650d06228c018d510f5c931056e85c05cce49502562。

原生相册/拍摄/转潼币保留，单独重试发图入口移除；同一会话当前上传日志存在时沿用已有固定 UUID 的安全重试，原重试函数、JOURNAL、账号/会话安全检验保持不变。六款联机游戏资源沿用已验证升级版本。原始 DEX 类文件及 APK 其他未变资源尽量原样保留。

已确认 aapt2 可识别新包名、版本、原生 MainActivity、两个新 provider authorities、日历 action、三份实际 PNG drawable；六份 DEX 文件的 checksum 与官方反汇编检查通过，ZIP CRC 与 16K 对齐通过，游戏 JS 语法通过。Adaptive 圆形图标的核心猫耳/聊天/联系人完整，角落装饰星视系统裁切形状可能隐藏；旧样式图标使用完整批准原图。未签名 APK 不可安装；须由原定的新包密钥在保管环境签名，签名后更新渠道、校验 SHA 并真机安装/登录/联机游戏/相册/转潼币/离线网络恢复测试。不得覆盖旧包发布渠道。
