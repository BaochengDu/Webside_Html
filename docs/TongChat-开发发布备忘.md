# 潼Chat 开发与发布备忘

最后更新：2026-12-23（北京时间）。每次发布先更新本文件中的版本、源码和验收结果；不能把“构建成功”当成“已发布”。

## 项目与规范
- 正式站点：https://duyuetong.com 和 https://dubaocheng.com；共用现有数据库和 API。GitHub：BaochengDu/Webside_Html，main 为生产分支，提交说明一律中文。
- Windows 必须是原生 Python/PySide6；iOS 为 SwiftUI 原生；安卓保持现有 APK 与签名连续性；网页使用原仓库，不做另一个网站。
- 四端功能尽量一致、紫黄主题、全中文；聊天和朋友圈先显示按账号隔离的缓存，再后台刷新。AI Bowen 分身与助手位于消息列表；本地语音模型可离线识别，录音开始/停止后直接填入输入框。
- 聊天页：消息列表与聊天详情区分，详情隐藏底部标签栏。移动端加号展开底部相册、拍摄、转潼币三个功能。没有永久独立“重试发图”选项；可靠发送仍重用同一附件 UUID，不能造成重复消息。iOS 键盘发送。
- 六款联机游戏：五子棋、井字棋、四子棋、黑白棋、记忆翻牌、斗地主；服务器规则为 20 秒掉线显示并 AI 托管，120 秒未重连判负；明确返回需确认判负；斗地主支持触摸/鼠标滑选、循环合法提示和飞机/春天/炸弹/王炸特效。不得改动已有 Rank 防刷及计分规则。

## 当前版本与来源
| 平台 | 已上线/已安装 | 源码或构建入口 |
| --- | --- | --- |
| Web | 2026-12-23 共享规则与牌桌升级，两个官网已核验 | `android-feature-trials/online-games.{html,mjs,css}`、`lib/online-landlord*.mjs`、`lib/online-resilience.mjs`、`api/_private/online-games.mjs` |
| Windows | 0.4.31，正式 Release 和原 RSA OTA 签名都通过；未在 Windows 真机安装 | [Release 与完整源码](https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-windows-v0.4.31)，`windows-release/latest-v3.json`、`installer.json` |
| iOS | 0.13.1 Build 15 已签名并无线覆盖安装；保留 0.13.0 聊天和转账修复 | MacBook：`~/Documents/TongChat-iOS/TongChat.xcodeproj`；GitHub `ios-source/` |
| Android | 正式 2.0.59；2.0.60 候选已构建并校验，待原签名，**未上线** | GitHub `android-source/2.0.60/` 中精确覆盖资源及复现脚本；原 APK 为 2.0.59，不降级 |

## 发布与签名（不要把密码、私钥、令牌写入 GitHub 或本文件）
- Android：包名 `com.dubaocheng.toolkit`，2.0.60 预定 versionCode 74。原 APK 证书 SHA-256 指纹 `cc3b493d53efd79ba376bfd425449a2a827ad35efd636c45927b35d2a9d9d9ae`，CN=Baocheng Avatar Distribution。当前尚未找回原签名保管位置；仓库 Actions 没有 Android 签名秘密。云端临时工作区可在重连时重置，严禁把唯一签名材料或唯一源码留在临时环境；本候选仅可由该证书对应的原密钥签名。恢复后，应使用安全保管处（加密备份/受控签名器）并记录保管位置、恢复责任与检验方法，不记录实际密码；用 apksigner 验签证书一致，再执行旧版→新版覆盖安装测试。历史 Android Actions 发布工作流只上传预签名 APK，不能代替签名。
- Windows：用官方 `.github/workflows/windows-release-sign.yml` 生成新 ZIP 的 RSA 更新清单，独立使用客户端公钥验签，更新 `latest-v3.json` 与安装器 SHA/尺寸。NSIS EXE 没有 Authenticode 商业签名；不能把 OTA RSA 签名误称为 EXE 商业签名。
- iOS：Xcode 26.6，iOS 26.5 SDK。使用 MacBook 的 Xcode 个人签名，最低 iOS 17；先在工程设置 Signing & Capabilities 选择自己的账户，免费签名有 7 天期限。Mac 与已配对 iPhone 可连接后无线覆盖安装。源码备份移除个人 DEVELOPMENT_TEAM，不含证书、钥匙串、构建结果。
- iOS 离线 ASR：使用 `bash OfflineASR/setup.sh` 重建 Sherpa-ONNX 与 ONNX Runtime 依赖和精确 Zipformer 模型；模型 SHA-256 `68c9c943840f7d9cf3e8a4970ba50f404feb5277f611fa82b7e72267786fa84a`，词表 SHA-256 `6fed8c6c248516f38e7faa19404b57413e8ce259f1cbc1fa4aebc86eac32fdfd`。不要把巨大二进制和密钥混入源码。

## 发布验收清单
1. 阅读最新备忘与现有平台实现，不能凭记忆重造界面或回滚功能。
2. 先构建/测试。联机规则用隔离测试数据；不读取用户私聊、不真实扣潼币、不修改生产用户积分做测试。
3. 保留源码（可重建）、版本号、官方包的 SHA-256 与签名验证，更新中文 changelog。
4. GitHub 提交前确定当前 HEAD；只改目标文件，防止覆盖其它端。
5. 生产发布后核对 Vercel、两个官网更新入口、正式下载资产的版本和 SHA；区别真机、模拟器、无界面测试、候选包与成功上线。
6. 产生新签名、签名迁移、账号或部署结构变化时，立即补记保管方式和恢复流程，且不存储任何实际密码或私钥。

### Android 2.0.60 候选记录
原生聊天菜单三项保留，相册、拍摄、转潼币；移除独立重试发图入口。保留原会话和附件 UUID 的幂等处理。最后一次候选构建校验记录 SHA-256：`04ca66200749d152627186cf0ffe6e6ce50e7750a776a0167431807da7d16ade`，尚未签名或真机验证。临时环境后来重置，已从官方 2.0.59 APK 和精确补丁重新构建未对齐且未签名的候选，五项变更、其他内容完全一致，SHA-256 `4ed5d3ea8f08b8abfe58a2040dd6efd1e95bb44a9613f2c166c268f41ddcb25f`；恢复原签名时仍需使用官方工具对齐、签名和真机验收。禁止把未签名包作为正式下载。