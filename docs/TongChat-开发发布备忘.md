# 潼Chat 开发与签名备忘（2026-12-23）
    
这是本轮四端新版发布的保管记录。Logo 已于 2026-12-23 19:35（北京时间）确认；四端进一步统一为粉紫蓝少女系主题。 后续每次发布更新本文件，区分已安装、已发布和预备版本。

## 1. 新 Android App 的签名
- 应用名称：潼Chat
- 新包名：com.duyuetong.tongchat
- 旧包名：com.dubaocheng.toolkit
- 正式新版本：2.0.61（versionCode 75）；2.0.60 已签名验收但不作为正式下载。
- 新签名证书名称：TongChat Android Release
- PKCS#12 别名：tongchat-v2
- RSA：3072 位，SHA-256
- 证书 SHA-256 指纹：
  75:45:91:36:F1:CA:A4:D7:04:5D:3D:3A:2B:8D:47:F6:FC:90:12:62:AE:E0:8C:EE:D9:44:A0:44:7B:C6:21:45
- 有效期：2026-12-23 至 2054-05-10（证书 UTC 日期）。
- 签名保管位置：MacBook 的「文稿 → TongChat-Android-Signing」
  - tongchat-v2-release.p12（加密签名密钥库）
  - tongchat-v2-encrypted-private.pem（加密的私钥备份）
  - tongchat-v2-public-cert.pem（公开证书）
- 密码：已生成并安全保存到 Mac 系统登录钥匙串，条目名称 TongChat Android Release Signing v2，账户 com.duyuetong.tongchat。需要恢复时打开 Mac 的「钥匙串访问」搜索此条目，通过系统认证读取。**实际密码不写入备忘、聊天或公开 GitHub。**
- 请在你自己的安全备份介质中另保留加密签名文件，并独立安全保存钥匙串密码；不要把唯一副本放在临时打包电脑。
- 每次签名必须用此证书对应的密钥，核验上面指纹一致。签名和包名同时决定 Android 能否覆盖更新。老版本采用另外一把旧签名，暂未找回；不要将新签名用于假冒旧 App 的更新。

## 2. 四端当前正式版本
| 平台 | 当前状态 |
| --- | --- |
| Windows | 0.4.34，官方 Release、原生 Qt 浅/深色回归、NSIS 安装器、RSA OTA 验签通过；未在 Windows 真机安装。 |
| 网页 | 双域粉紫蓝主题、可见 Logo 与缓存更新已上线，HTML/CSS 响应核对通过。 |
| iOS | 0.13.5 Build 19 真机无线覆盖安装成功；原签名及离线 ASR 模型验证通过。 |
| Android | 新独立 2.0.61 已在 Mac 签名，v2/v3、包名/版本、静态校验与移动游戏页面测试通过；未做 Android 真机验收。旧版 2.0.59 保留。 |

新版安卓可与旧版同时安装。账号、好友和潼币等服务端数据仍使用同一个潼Chat系统；旧版的本地缓存与未同步数据不会自动迁入新 App，确认迁移前请先保留旧版。

## 3. 源码与发布流程
- GitHub：BaochengDu/Webside_Html（main，中文 Commit）
- 正式网址：https://duyuetong.com 及 https://dubaocheng.com
- iOS 本地工程：Mac 文稿 → TongChat-iOS；同仓库 ios-source/
- Android 2.0.60 源码覆盖层：android-source/2.0.60/
- 新 Android 独立包构建、Logo 资产与签名脚本：已在 android-source/next-release/ 备份；粉紫主题增量源码在 android-source/2.0.61/。
- Windows 完整源码随正式版本的 GitHub Release 发布；OTA 清单由官方 RSA 签名工作流生成及独立验签。
- Web/Windows/iOS/Android 均使用用户确认的同套品牌图；不发布未确认的设计。
- 签名环境工具：Mac 文稿 → TongChat-Android-Release/tools 中已经安装并校验 Android SDK Build Tools 36 及 Azul Java 21。
- Android 新 OTA 频道为 /android-release/tongnew.json；旧 Android 频道 /android-release/toolkit.json 保持不变。
- 发布验收：先检查包名、版本、签名、SHA-256、资源和安装；之后发布 GitHub Release、校验两个官网与更新清单。未真机测试的内容必须注明；禁止发布未签名或设计未确认的测试包。

## 4. 重要设计与需求
- 四端原生项目结构保持，中文界面；新的聊天风格 Logo 为潼字化的桌面聊天 UI，淡紫渐变底、猫头顶点、左边三条联系人、右边三个对话气泡与独立横杠。四端浅粉、薰衣草紫、雾蓝、深梅紫文字统一，保留币、花色、错误/胜负的语义色。
- 六款联机共用重连、掉线托管、超时及主动退出判负规则。
- 移动聊天加号展开相册、拍摄、转潼币；不提供永久单独的重试发图入口，发送未确认时仍保留幂等保护。
- 重要的签名、更换包名、部署、版本与源码位置都要在本备忘及时记下；实际密码和私钥绝不写入公开源码。


## 5. 精确版本与校验
- 确认 Logo 原图 SHA-256：`052d57c042eeefd13dbbd087c0bf91587226676859ca6e1bd7e84c7de5a54b3d`。仓库 image/brand/tongchat-logo.png。
- Android 2.0.61：新包名 com.duyuetong.tongchat，versionCode 75；正式 APK `TongChatNext-2.0.61.apk` 72,102,107 bytes，SHA-256 `222ff6612c3d94ba69ca018b0d54881d0f93714ad13af3f1b570a11156e6bfed`；v2/v3 验签，RSA 3072。
- Android 正式下载：https://duyuetong.com/android-release/TongChatNext-2.0.61.apk ，Release：https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-android-next-v2.0.61 。原 2.0.59 旧签名/旧更新频道继续保留。
- 历史 Windows 0.4.33 Release：https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-windows-v0.4.33 。EXE 174,893,762 bytes，SHA-256 `d5937a59432d7b9e761c0d29b61e4991b904aeeef74489f61d574c356169f7b3`；更新 ZIP 175,309,606 bytes，SHA-256 `52155c334d55f25704a112ef528489d7f36984de6fa50fbc80ecc8a8cd63f0e5`。Windows OTA RSA 验签工作流 #30，NSIS 安装 EXE 并非 Authenticode 商业签名。
- iOS Xcode 原生 SwiftUI 0.13.5 Build 19，个人免费签名；真实安装确认，离线模型原 SHA-256 `68c9c943840f7d9cf3e8a4970ba50f404feb5277f611fa82b7e72267786fa84a`。Xcode 项目 TongChat.xcodeproj，免费签名约 7 天需重新签名，不是 App Store 版。
- Android 完整原 Gradle 工程仍未找回，当前是以固定官方原始 APK 为基础的精确可复现原生增量覆盖层；请不要宣称已找回完整源工程。可用 `android-source/2.0.60/` 复建基础版本；再用 `android-source/next-release/` 切换新身份、Logo；最后用 `android-source/2.0.61/` 加主题并更新版本号。签名仅在 Mac 执行。
- 正式网站：https://duyuetong.com/ ，https://dubaocheng.com/；用户端下载页 https://duyuetong.com/software-downloads.html 。若旧头像仍显示，网页刷新或清除旧图标缓存。

## 6. 原始开发要求和验收标准
## 项目与规范
- 正式站点：https://duyuetong.com 和 https://dubaocheng.com；共用现有数据库和 API。GitHub：BaochengDu/Webside_Html，main 为生产分支，提交说明一律中文。
- Windows 必须是原生 Python/PySide6；iOS 为 SwiftUI 原生；安卓保持现有 APK 与签名连续性；网页使用原仓库，不做另一个网站。
- 四端功能尽量一致、紫黄主题、全中文；聊天和朋友圈先显示按账号隔离的缓存，再后台刷新。AI Bowen 分身与助手位于消息列表；本地语音模型可离线识别，录音开始/停止后直接填入输入框。
- 聊天页：消息列表与聊天详情区分，详情隐藏底部标签栏。移动端加号展开底部相册、拍摄、转潼币三个功能。没有永久独立“重试发图”选项；可靠发送仍重用同一附件 UUID，不能造成重复消息。iOS 键盘发送。
- 六款联机游戏：五子棋、井字棋、四子棋、黑白棋、记忆翻牌、斗地主；服务器规则为 20 秒掉线显示并 AI 托管，120 秒未重连判负；明确返回需确认判负；斗地主支持触摸/鼠标滑选、循环合法提示和飞机/春天/炸弹/王炸特效。不得改动已有 Rank 防刷及计分规则。


## 发布验收清单
1. 阅读最新备忘与现有平台实现，不能凭记忆重造界面或回滚功能。
2. 先构建/测试。联机规则用隔离测试数据；不读取用户私聊、未经用户明确授权不真实扣潼币、不修改生产用户积分做测试。
3. 保留源码（可重建）、版本号、官方包的 SHA-256 与签名验证，更新中文 changelog。
4. GitHub 提交前确定当前 HEAD；只改目标文件，防止覆盖其它端。
5. 生产发布后核对 Vercel、两个官网更新入口、正式下载资产的版本和 SHA；区别真机、模拟器、无界面测试、候选包与成功上线。
6. 产生新签名、签名迁移、账号或部署结构变化时，立即补记保管方式和恢复流程，且不存储任何实际密码或私钥。



## 7. iOS 0.13.4 功能修复（2026-12-23 20:31）
- 已实际覆盖安装；联机六款与六款单机街机分类修正，街机离线规则测试通过。
- 增加原生视频字幕（百度确认价格后云识别，DeepSeek 五语翻译，编辑及 SRT 导出；未做 ASS/烧录视频/本机免费视频转写）、AI 行程报价和可编辑草稿、混合 PDF 转 Word 免费预览后确认付费。
- 真实付费功能没有向生产账号扣款测试，声音/原模型校验通过；本机合成音视频、DOCX 文字与图片页/分页/ZIP 结构测试通过。地图和余额均使用已有同源正式接口。
- Android 与 iOS 功能差异审计已独立交付：图片工具、证件扫描、会议纪要、轻应用及更多同步/消息差异仍需继续对齐。不能标为全部功能完成。

## 8. iOS 0.13.5 功能补齐（2026-12-23 20:57）
- Xcode 真机构建、签名验证及无线安装均成功；源码中文提交 529045ce847f329036dd83669c07afa2cf1480a5。离线语音模型 SHA 不变。
- 新增原生图片工具、证件扫描、会议纪要、轻应用目录与原生相册；钱包改为精确余额与流水。组件及合成数据测试通过，未逐项真机操作验收。
- 按用户明确授权，正式 Web/共享后台完成少量合成输入的生产验证，共扣 0.33 潼币（AI 行程 0.10、PDF 0.20、百度 0.01、DeepSeek 0.02）；非 iOS 界面真机测试。Web 修复精确余额显示及云翻译流水，未改账本。
- 仍待补齐 Android 的更多消息、日历同步、旅行管理、视频烧录/ASS 等功能。

## 9. Windows 0.4.34 与网页主题修整（2026-12-23 21:12）
- Windows 0.4.34：原生 PySide6 三栏背景衔接、细分隔线、卡片圆角、焦点样式，Windows 11 DWM 圆角请求；浅色/深色三种宽度及原生游戏回归通过，Windows 实机圆角仍待用户体验。
- 正式 Release：https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-windows-v0.4.34 。EXE 174896907 bytes SHA-256 `b49a26fee7c96a4ea884c0dd2a219e8b62de8cb7aadcfaf8533d67be98de579b`；更新 ZIP 175314152 bytes SHA-256 `ce48f2303b7ebd9f456d306fbaf903e7c0b00a72dbbd6d755bd2c7b0ba64c2c3`；完整源码 ZIP 37083572 bytes SHA-256 `b7a249ed04692bffad956c933be03aacdc0b5b0105f38cee917d00ef08b1f08a`。
- 官方 OTA 签名工作流 #31 https://github.com/BaochengDu/Webside_Html/actions/runs/51340413066 通过；原客户端内置 RSA 公钥验证有效；旧更新频道 v1/v2 保持不变。
- Web 首页角色图卡片旧黄色品牌星标及其他遗留品牌标记换成新版 Logo，首屏粉蓝紫渐变。桌面、390px 手机、深色样张均核对，两个正式域名实际 HTTP 200 且新标记、渐变生效。中文提交 `71a6e8828519b5481b495796d3c471a963531279`。

## 10. 四端圆角视觉更新（2026-12-24）
- Web 两个正式域名已核验新版透明圆角图标。保留原猫耳潼字，圆角半径为图标边长 26%。iOS Home Screen 与 Android 自适应启动器使用系统蒙版。
- Windows 0.4.35：真实窗口区域裁切，最大化取消掩膜；三种窗口尺寸及深浅色 Qt 回归通过；Windows 真机外观仍待用户验收。官方安装器和更新包已上传、核验；签名工作流 #32 及内置公钥校验通过。
- Android 2.0.62 / versionCode 76：原包与签名保持，基于官方 2.0.61，只改版本及传统品牌位图；实际 APK SHA256 94d93386ef1bfbd288a9189e7f2a1aa6dd065747bf710674d6775bc4d4458e32、72184027 bytes。已验签及 ZIP 完整性，未安卓实机验收。Mac 使用原已确认艺术稿通过 CoreGraphics 生成 26% 圆角图标；实际 APK 中可提取该资源。
- iOS 0.13.6 Build 20：应用内透明圆角品牌图，保留系统 AppIcon 原图；干净目录签名验证通过，用户解锁后无线覆盖安装成功，设备反馈版本 0.13.6 / 20。
