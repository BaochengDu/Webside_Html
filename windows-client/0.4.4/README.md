# 潼Chat Windows 0.4.4

「我」的昵称旁新增细边框会员标记。仅当前登录用户自己的主页显示，状态以服务器为准。永久会员显示「永久」，有真实到期日时按设备时区显示日期，普通账号不显示。未知到期日不会被伪造。切换账号时不会沿用之前的状态。
同一主页快速刷新时不再尝试更新已销毁的余额组件。

延续 Windows 0.4.2 的 v3 更新签名、公钥、登录和聊天数据目录。若从 0.4.2 更新，可使用「设置 → 更新与关闭 → 检查更新」，或保持打开自动更新后重新启动。若仍停留在 v1/v2 旧版，需要先同目录覆盖到 v3 安装器；不要退出潼Chat账号，不要卸载，不要更改数据目录。

## 重建
1. 从 [Windows 0.4.2 官网发布](https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-windows-v0.4.2) 获取基础 ZIP。SHA-256：`ebed990ba9d5311ce767f419154ede8d3a198efa09c7fca70426f97d3e933069`。
2. 解压至 `installer/payload`，再用这里的 `app/*.py` 和 `app/version.txt` 覆盖；保留原运行时、模型和第三方声明。复制 `installer/payload/TongChat.ico` 到 `installer/`。
3. 在 `installer/` 运行 `python make_header.py`，随后用 NSIS 3.11 Unicode 编译 `launcher.nsi`、`setup-r2.nsi`。
4. 在源码根目录执行 `PYTHONPATH=app python installer/pack_update.py installer/payload TongChat-Windows-x64-0.4.4.zip` 生成更新 ZIP。ZIP 不含外部启动器。
5. 由受控签名端签发 `latest-v3.json`，不要覆盖旧 v1/v2 公告，不要把私钥放到源码、安装包或网站。可用 `installer/sign_manifest.py --prepare-payload` 和 `--attach-signature` 只传规范载荷和签名，不传私钥。

测试：`PYTHONPATH=app python -m unittest discover -s tests -v`。Qt GUI 测试为 `tests/smoke_membership_badge.py` 等 `tests/smoke_*.py`；离屏测试不替代 Windows 真机。
