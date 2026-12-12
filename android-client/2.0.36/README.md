# 潼Chat Android 2.0.36（50）测试候选

1. 将 2.0.35 正式 APK 放在源码目录上一级，命名为 `BowenToolkit-2.0.35.apk`。以下命令在 APK 所在目录运行，假设源码目录名为 `source`。基线 SHA256 由 `pack.py` 强校验。
2. apktool 2.12.1 解包 `d --no-res -o decoded BowenToolkit-2.0.35.apk`，再执行 `bash source/compile.sh`、`python source/patch.py decoded source/helper-smali`、apktool `b decoded -o compiled.apk`、`python source/verify.py decoded`、`python source/pack.py`。
3. 安装包仅更新版本清单和 `classes.dex`、`classes6.dex`，其余 APK 载荷保持不变；仍需用原正式证书签名才能覆盖安装。源码不含证书或凭据。
4. 可选行为探针：`bash source/tests/build-smoke.sh` 生成测试 DEX，推到模拟器，`CLASSPATH=<apk绝对路径>:<测试dex绝对路径> app_process /system/bin com.dubaocheng.toolkit.SocialSmoke`。探针用内存配置和虚拟账号测试，不读写真实账号资料。还应完成 ART 验证、覆盖安装启动和登录双端实测朋友圈与头像。

只在服务端确认相应社交互动已读后清除铃铛和入口徽章，保留原“在列表里实际看到”的已读判断。资料名使用当前账号的后台主页缓存，不覆盖用户备注；头像保留已有缓存，异步刷新并更新已有聊天里全部匹配的头像视图。消息「已编辑」位于有背景的原气泡内；点引用定位并短暂标黄，支持已展开和最近 240 条更早的本地消息，已过期/未同步或超出窗口时给出提示。聊天历史与登录存储格式没有变更。
