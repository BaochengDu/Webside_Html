# 潼Chat Windows 0.4.1
- 聊天：当前会话收到新消息后自动滑到最新位置，补载旧消息和重复刷新不会跳动。
- 启动检查更新；网络错误或超时仍可打开旧版。
- 主页余额去掉紫色背景，眼睛在左。区域截图确认后同时复制到剪贴板，取消不覆盖。
- 安装器保留 0.4.0 r2 的安装目录与聊天存放配置。0.4.0 → 0.4.1 请先彻底退出潼Chat，然后从官网下载新版 EXE 覆盖安装，不用卸载或清理数据。
- 0.4.1 及其后续版本改用固定公钥的新签名更新通道；现有 0.4.0 的旧通道保持不变。更新签名与 Windows 下载文件的发行商签名是两回事。

## 重建
1. 下载[官网正式 0.4.0 运行包](https://github.com/BaochengDu/Webside_Html/releases/download/tongchat-windows-v0.4.0/TongChat-Windows-x64-0.4.0.zip)并校验 SHA-256：`62ecbced2a9cca91a99efadaeea460f44e707bb58d979466209c17a700a1bfd6`。
2. 解压到 `installer/payload` 并用本目录 `app/` 里的文件覆盖同名文件。保留原运行时、模型与第三方声明。
3. 把 `installer/payload/TongChat.ico` 复制到 `installer/`，在该目录先执行 `python make_header.py`，再用 Unicode NSIS 3.11 编译 `launcher.nsi`，最后编译 `setup-r2.nsi`。
4. 用 `PYTHONPATH=app python installer/pack_update.py installer/payload TongChat-Windows-x64-0.4.1.zip` 生成自动更新 ZIP。此 ZIP 不含 EXE 启动器；升级工作器只替换程序清单里的目录和文件。私钥不在此仓库。可在合适的环境里用 `PYTHONPATH=app python installer/sign_manifest.py <版本> <运行包> latest-v2.json --key <私钥>` 生成签名清单，执行前需用匹配的密钥且不要提交密钥。
5. 安装路径与聊天目录测试：`PYTHONPATH=app python -m unittest discover -s tests -v`。入口仿真：`PYTHONPATH=app QT_QPA_PLATFORM=offscreen python tests/smoke_scroll.py` 与 `tests/smoke_startup.py`。仍需在 Windows 实机核对快捷方式、老版本覆盖和首次启动。
