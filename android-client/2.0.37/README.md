# 潼Chat Android 2.0.37（版本代码 51）构建说明

将完全一致的 2.0.36 APK 命名为 `baseline.apk`，放在本目录的上一级。以下命令在 APK 所在目录运行，假设源码目录名为 `source`。基线 SHA256 由打包程序核对：

```
apktool d --no-res -o decoded baseline.apk
bash source/compile.sh
python source/patch.py decoded source/helper-smali
python source/verify.py decoded
apktool b decoded -o compiled.apk
python source/pack.py
```

预期变化是六个 DEX 和版本清单；APK 的原有素材、原生库与资源表不变，用户登录与本地资料的存储结构不变。签名必须使用原证书，否则不能覆盖安装；源码不含证书、密钥或用户数据。

本版以一套应用内样式覆盖 37 个 AlertDialog 入口（外观与单选、确认、聊天搜索、通知设置、头像裁剪、发布/评论、下载状态等）、8 个 ScrollView 和聊天位置菜单。保留原标题、文字、焦点、选择状态、原生监听器和按钮。圆角悬浮框、浅紫/深紫背景与金色主要按钮按当前外观切换，滚动条为 4 dp、停止滚动后淡出；API 29 以下使用系统原滚动条皮肤。系统权限和安装说明原生界面未重写；全屏看图保留原样。

补充 Android 行为探针：`bash source/tests/build-smoke.sh` 可生成 `source/tests/WindowSmoke.dex`，模拟器推送 APK 与探针后运行 `CLASSPATH=<apk路径>:<探针DEX路径> app_process /system/bin com.dubaocheng.toolkit.WindowSmoke`。探针使用测试外观弹窗，无需登录。仍应在模拟器或真机走覆盖安装、外观选项、明暗模式、关闭与确认、长内容滚动和聊天位置菜单。
