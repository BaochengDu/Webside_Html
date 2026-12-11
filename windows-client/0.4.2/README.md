# 潼Chat Windows 0.4.2 源码（v3 迁移安装包）
- 设置 → 更新与关闭 → 检查更新。即使自动更新关闭也能手动检查；只有通过固定公钥验证的新版才会提示，需同意下载和重启。签名仅接受 v3 通道，旧客户端保持原来的签名通道。
- 在 AI 客服和 Bowen 分身发送后立即显示本机消息，回复完成后先显示答案，历史同步在后台运行；失败可点消息旁的红色感叹号重试。
- 设置 → 关于潼Chat → 投诉结果，只查询当前登录账号。
- 我的个人主页可点击粉丝数；先显示本机缓存的准确人数，网络返回后刷新，粉丝列表支持分页。其他人的主页计数不可点击。

## 覆盖安装
正式发布后从官网下载 0.4.2 EXE，先彻底退出潼Chat（包括托盘进程），选择原程序及原聊天数据目录。不卸载原版本，不删除聊天记录。在公开渠道发布前需先验证后端投诉和粉丝接口。新版固定走 v3 签名通道，旧 v1/v2 公告保持不变。本源码已经固定正式 v3 公钥，SPKI SHA-256 为 `91b64827443ea72102d094c56d0b1af9918605bd44750802ac85fb9875bdcab2`。详见[迁移说明](WINDOWS-V3-MIGRATION.md)。

## 从本归档重建（保留原 v3 公钥）
1. 下载[正式 0.4.1 更新包](https://github.com/BaochengDu/Webside_Html/releases/download/tongchat-windows-v0.4.1/TongChat-Windows-x64-0.4.1.zip)，SHA-256 `28ed09bfbbd58df6627a0a95d740add489cacd1b1c75f897e9fa081a951933b0`。
2. 解压到 `installer/payload`，复制本目录 `app/*.py` 和 `app/version.txt` 覆盖对应文件，保留正式运行时、模型和第三方声明。
3. 将 `installer/payload/TongChat.ico` 复制到 `installer/`。进入该目录，执行 `python make_header.py`，用 NSIS 3.11 Unicode 依次编译 `launcher.nsi` 和 `setup-r2.nsi`。
4. 运行 `PYTHONPATH=app python -m unittest discover -s tests -v`；带 Qt 运行 `tests/smoke_account_ai.py`、`tests/smoke_scroll.py`、`tests/smoke_startup.py`、`tests/smoke_manual_updates.py`。离屏用例不替代 Windows 真机和已登录的线上测试。
