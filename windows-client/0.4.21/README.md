# 潼Chat Windows 0.4.21
基于官方 Windows 0.4.20 ZIP 的增量覆盖层。基础包 SHA-256：4dea5607242885626a0bcac8b49751c924452494427a69ff9a67886fb365b206。
解包至 win-image，把 overlay 内 Python 文件复制到 win-image/app，进入 win-image 执行 patch -p1 < ../travel-photo.patch，再将 app/version.txt 改为 0.4.21。用 pack-win.py 生成更新 ZIP。安装器基于 NSIS：先生成品牌启动器，再构建安装包；安装数据位置、聊天位置与自启动选项沿用。官方 ZIP SHA-256：09ef01178dbe9512200e2bd3a6bd1bc865da33b48300dd4226c3d3e40e6cf837；EXE SHA-256：aab3d14ee0cc9fb6716f7e300fc70c9cd731d353d48846aba9fd1b954eb566d1。
[Windows 0.4.21](https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-windows-v0.4.21)。

完整增量源码与构建说明在同目录的 `source-overlay.tgz` 中。
