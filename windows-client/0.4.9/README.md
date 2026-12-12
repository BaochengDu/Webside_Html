# Windows 潼Chat 0.4.9

从官方 0.4.8 更新包做增量覆盖，仅替换 `app/main.py`、`app/chat_actions.py` 和 `app/version.txt`。保留原有 Qt/Python 运行时、更新公钥、账户凭据及聊天和头像等用户数据。安装器及静默更新包由原有受保护的签名流程另行构建与签发。

- 朋友圈铃铛、发现入口与朋友圈列表使用同一未读状态。查看互动时只标记当前从服务端读到的那一页，服务端返回的剩余未读数直接刷新标志。旧缓存或过期的并发轮询不会误清或恢复红点。
- 右键自己和对方的消息气泡可引用回复；编辑、撤回仍限自己已发送的文字。点击引用可跳回原消息并短暂高亮；需要时往前读取同一会话的记录，过期或已缺失的原消息会提示找不到。引用预览和小字「已编辑」均渲染在气泡里，撤回提示保留。
- 已用 0.4.8 正式 ZIP 的其余运行模块，在 Qt 离屏环境通过真实聊天和朋友圈页面回归。没有在真实 Windows 桌面或登录账号中验证；Linux 离屏验证不替代 Windows 实机。

构建方法：使用 `python pack.py /path/to/TongChat-Windows-x64-0.4.8.zip`，生成 0.4.9 更新 ZIP。安装器使用 `installer/setup-r2.nsi`，将新版 ZIP 解压到其 `payload` 目录，从 ZIP 取 `TongChat.ico`，运行 `python make_header.py`，用 NSIS 3.11 编译。仅原有的 GitHub 保护流程可签正式更新清单。

- 正式 EXE SHA-256：`7afcbee39e0f03bab4df3740c85662863f76cd7653a01855f7f0594310c56565`
- 正式 ZIP SHA-256：`37880a913c0db93582fb95e85a26b5dff0303c258bc65b39dade9a39e35848fd`
