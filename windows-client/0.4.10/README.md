# 潼Chat Windows 0.4.10
设置中新增与「通用」并列的「关于潼Chat」，沿用客户端线条图标风格。版本信息、检查更新与自动更新开关集中在该页；「通用」不再含版本选项，外观、通知、关闭方式与账号入口不变。帮助区的「询问客服」直接打开客户端「网站客服」聊天，不访问外部浏览器，也不会代发消息。投诉结果入口保留。

这是官方 0.4.9 ZIP 的增量源码，仅替换 app/main.py、app/assets.py 和 app/version.txt。构建用 `python pack.py /path/to/TongChat-Windows-x64-0.4.9.zip`。安装器构建：将新 ZIP 解压到 installer/payload，从 ZIP 取 TongChat.ico 放入 installer，运行 make_header.py 后用 NSIS 3.11 编译 setup-r2.nsi。静默更新清单继续由现有 GitHub 保护流程签发。

Qt 离屏回归验证了实际按钮、版本分区、自动更新偏好、检查更新入口、原生 AI 客服跳转和不代发消息。未在用户的 Windows 实机测试。

- ZIP SHA-256：fcdb5ae46330871994b1105fdfb2ad639e20fed50f5b32ce7d7b9535abe6923c
- EXE SHA-256：92fadb3ebe5005de7c4d3cddb9a5fae292b3cb4a6179d96592a74224829f125c
