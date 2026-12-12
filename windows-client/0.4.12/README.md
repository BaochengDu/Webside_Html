# 潼Chat Windows 0.4.12

基于已验证 SHA-256 的正式 0.4.11 ZIP，仅替换 Python 聊天界面、消息菜单和版本文件。保持原有数据路径、更新公钥和 Windows 安装选项。

- 打开的真人聊天、网站客服、Bowen 分身收到新消息后自动滚到最后；消息重新排版时继续跟到底。查看引用、主动滚动和搜索仍可定位历史消息，不需要平时手动滚到底才能看到新回复。
- 拖选消息正文后用 Ctrl+C 或右键「复制所选文字」，也可右键「复制消息」复制全文。自动换行不写入多余字符。
- 真人聊天右上角三点菜单沿用消息菜单的悬停和键盘高亮，支持浅色、深色。

构建：`python pack.py /path/to/TongChat-Windows-x64-0.4.11.zip`。解压生成的 ZIP 到 `installer/payload`，把 `payload/TongChat.ico` 复制到 `installer`，运行 `python make_header.py` 后编译 `setup-r2.nsi`。静默更新清单继续由已有的保护工作流签名。

回归：把本目录下的 `tests/test_chat_follow_selection.py` 放在完整 ZIP 解包目录的 `tests/` 下运行。使用 Qt 离屏和模拟 API，验证两种 AI、真人收消息、主动翻历史、点击引用、鼠标选字、部分和全文复制，以及三点菜单悬停。
