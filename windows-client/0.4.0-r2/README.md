# 潼Chat Windows 0.4.0 安装器修订版 r2

使用同一 0.4.0 客户端版本与官方内置更新公钥。r2 只更换安装器和聊天路径配置，不触发 0.4.0 的内置升级。

## 重新打包

1. 从 [官方 0.4.0 Release](https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-windows-v0.4.0) 下载 `TongChat-Windows-x64-0.4.0.zip`。核对 SHA-256 `62ecbced2a9cca91a99efadaeea460f44e707bb58d979466209c17a700a1bfd6`。
2. 解压到 `installer/payload`。把本目录 `app/*.py` 覆盖到 `installer/payload/app/`，将 `installer/payload/TongChat.ico` 复制到 `installer/`，保留原运行时、模型与第三方声明。
3. 用 NSIS 3.11 的 Unicode 构建器，在 `installer/` 先运行 `python make_header.py`，再编译 `launcher.nsi`，再编译 `setup-r2.nsi`。顺序不反；安装器会把实际的 `潼Chat.exe` 带进去。
4. 运行 `PYTHONPATH=app python -m unittest discover -s tests -v`（Linux/macOS 上）。Windows 上请设置等效的 `PYTHONPATH`。应另行在 Windows 设备测试为何选择、普通用户升级和快捷方式。

两目录不允许重叠或选用链接文件夹；聊天缓存只在完整复制后切换，保留原副本。登录凭据仍在原用户本地数据目录。后续内置更新的签名 ZIP 需要保留该路径配置逻辑。无代码签名密钥或个人数据。
