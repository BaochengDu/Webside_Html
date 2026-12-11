# 潼Chat Windows 原生版 0.2.0 · 打包说明

源码：Python + PySide6 Qt Widgets。预览版不是安装器，不需要系统已装 Python，也没有内嵌 HTML、Chromium 或 Qt WebEngine。

当时的流程：用官方 CPython 3.13.11 Windows x64 便携运行时和 PySide6 6.11.3，收集 Qt Widgets 和 Windows 平台插件及所需 DLL，把 Python 源文件与运行库一起做成 ZIP。点击 `TongChat.cmd` 调用包内的 `pythonw.exe`；`TongChat-Debug.cmd` 则用带控制台的 `python.exe` 显示启动报错。原预览安装包的 SHA-256 为 `efd380f2774ffc318bd580b7c02bcb52e0ad2c19b24252110cd7fc666dd48a2a`。

## 用官方下载件重新打包

当前源码保持和 0.2.0 一致。补充的 `build_from_official.py` 不需要 190 MB 的旧版压缩包。
先下载官方 CPython 3.13.11 Windows x64 embeddable ZIP，文件名 `python-3.13.11-embed-amd64.zip`，放进 `deps`。然后运行：

```text
python -m pip download --no-deps --only-binary=:all: --platform win_amd64 --python-version 3.13 PySide6-Essentials==6.11.3 shiboken6==6.11.3 -d deps
python -m pip install pefile==2024.8.26
python -m pip install --target vendor pypdf==7.3.1
python build_from_official.py deps vendor TongChat-Native-Windows-x64-0.2.0.zip
```

重打包 ZIP 的哈希不要求与原 ZIP 相同，打包顺序和归档时间可能不同。`build_windows.py` 是原预览构建脚本，留档用。源码归档不含任何密码、登录记录、会话 Cookie 或网站服务器密钥。
