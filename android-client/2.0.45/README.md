# 潼Chat Android 2.0.45（59）
基于官方 2.0.44 APK 的增量覆盖层，不是完整 Android Studio 工程。依赖的 APK SHA-256：cf565a6047e7267d0020318ea385d25aa3cae6035c8bd02c7e50ad96247933fd。
使用 Apktool、ECJ、D8、Android 35 SDK。顺序：解包，应用 travel-photo 的 smali 补丁和 complaint 图标补丁，更新版本号，运行 integrate.py 与 add-chat-hook.py，打包并附加 Calendar helper 和 TravelPhoto helper，再运行 widget/stage-widget.sh 添加组件，最后对齐和发布签名。不包含任何签名材料。
官方 2.0.45 APK 校验：5a87037ae4ac6df118e4b7926b6abb27784cd36a0074611bf2e20c1083bf3bfe。具体文件： [安卓 2.0.45](https://github.com/BaochengDu/Webside_Html/releases/tag/toolkit-v2.0.45)。

完整增量源码与构建说明在同目录的 `source-overlay.tgz` 中。
