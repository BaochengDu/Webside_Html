# Windows 0.4.7 变更源码

本目录是以 [0.4.6 的完整应用源码](../0.4.6/) 为底的增量。用本目录同名文件覆盖 0.4.6 后构建。此次仅调整转写按钮大小与颜色，保留原生对话和静默更新。

# 潼Chat Windows 0.4.7

Bowen 分身文字按句分发（相隔 2～5 秒）；登录后每 30 条用户消息可出现一条语音彩蛋，明确请求时文字先答、语音随后。语音带「AI 合成」标注，可点与气泡同色的小圆「转」按钮。语音失败不影响文字聊天。
登录后打开本人或他人主页，可查看服务器确认的会员状态和有效期。永久会员显示「永久」，有限期显示实际到期日；普通账号和已过期账号不显示。查看 @bowen 主页时，服务器确认的站长标志独立于会员标志。
延续 Windows 0.4.2 的 v3 更新签名、公钥、登录和聊天数据目录。若从 0.4.2 更新，可使用「设置 → 更新与关闭 → 检查更新」，或保持打开自动更新后重新启动。若仍停留在 v1/v2 旧版，需要先同目录覆盖到 v3 安装器；不要退出潼Chat账号，不要卸载，不要更改数据目录。

## 重建
1. 从 [Windows 0.4.2 官网发布](https://github.com/BaochengDu/Webside_Html/releases/tag/tongchat-windows-v0.4.2) 获取基础 ZIP。SHA-256：`ebed990ba9d5311ce767f419154ede8d3a198efa09c7fca70426f97d3e933069`。
2. 解压至 `installer/payload`，再用这里的 `app/*.py` 和 `app/version.txt` 覆盖；保留原运行时、模型和第三方声明。复制 `installer/payload/TongChat.ico` 到 `installer/`。
3. 在 `installer/` 运行 `python make_header.py`，随后用 NSIS 3.11 Unicode 编译 `launcher.nsi`、`setup-r2.nsi`。
4. 在源码根目录执行 `PYTHONPATH=app python installer/pack_update.py installer/payload TongChat-Windows-x64-0.4.7.zip` 生成更新 ZIP。ZIP 不含外部启动器。
5. 由受控签名端签发 `latest-v3.json`，不要覆盖旧 v1/v2 公告，不要把私钥放到源码、安装包或网站。可用 `installer/sign_manifest.py --prepare-payload` 和 `--attach-signature` 只传规范载荷和签名，不传私钥。

测试：`PYTHONPATH=app python -m unittest discover -s tests -v`。Qt GUI 测试为 `tests/smoke_membership_badge.py` 等 `tests/smoke_*.py`；离屏测试不替代 Windows 真机。
