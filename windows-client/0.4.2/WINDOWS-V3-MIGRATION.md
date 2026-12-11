# Windows 0.4.2 v3 签名迁移
这份源码已包含 0.4.2 待上线功能与手动「检查更新」。本源码归档已固定公开的 v3 更新公钥。先给用户一次同目录手动覆盖；以后仍走客户端带签名的升级流程。不要覆盖旧的 `windows-release/latest.json` 或 `latest-v2.json`。新客户端只检查固定地址 `https://duyuetong.com/windows-release/latest-v3.json`，只认新公钥，原有的包签名、地址限制、SHA-256 与原子回滚规则保持。

## 1. 只交接公钥和指纹
使用你自己控制、能备份的 RSA 3072/4096 公钥（e=65537，非 RSA-PSS-only）。PEM 以 `-----BEGIN PUBLIC KEY-----` 开头；也支持 `RSA PUBLIC KEY` PEM。把公钥文件发到构建侧并独立确认指纹即可，私钥不上传，也不加入源码、安装包或网站。指纹在签名侧计算：

```sh
openssl pkey -pubin -in update-v3-public.pem -outform DER | openssl dgst -sha256
```

首次分发前由构建侧使用未固定公钥的私有源码模板准备目录，约需 700 MB 临时空间（含输出）。本归档已经固定公钥，重建请按 README 操作；不要重新固定或更换公钥。以下命令记录最初过程：

```sh
python installer/prepare_migration.py --base /path/to/TongChat-Windows-x64-0.4.1.zip \
  --public-pem /path/to/update-v3-public.pem --fingerprint YOUR_CONFIRMED_SHA256 --out /tmp/tongchat-v3-staged
cd /tmp/tongchat-v3-staged/installer
python make_header.py
makensis launcher.nsi
makensis setup-r2.nsi
```

输出 `TongChat-Setup-x64-0.4.2.exe`。它由正式 0.4.1 运行包重建，并要求该运行包 SHA-256 为 `28ed09bfbbd58df6627a0a95d740add489cacd1b1c75f897e9fa081a951933b0`。该流程不会在构建侧生成私钥，且拒绝以同一份旧 v2 公钥充当 v3。尚未固定公钥的模板中 `RELEASE_RSA_N=None` 会拒绝更新，不能用它直接打正式安装包；本归档不是该模板。

## 2. 建立正式通道与之后的签名交接
用同一构建目录的 `installer/pack_update.py` 把安装包的 payload 打成官网规范命名的 ZIP（启动器不放 ZIP），再按以下步骤生成 v3 公告。若未来选择发 0.4.3，包和版本参数也必须同时改为 0.4.3、保持同一 v3 公钥。发布之前需先上传并核对二进制，再发布对应的 v3 签名清单；绝不能用未签名清单或降级到 v1/v2。

```sh
cd /tmp/tongchat-v3-staged
export PYTHONPATH=/tmp/tongchat-v3-staged/app
python installer/pack_update.py /tmp/tongchat-v3-staged/installer/payload TongChat-Windows-x64-0.4.2.zip
python installer/sign_manifest.py 0.4.2 TongChat-Windows-x64-0.4.2.zip manifest.payload --prepare-payload
# 仅签名者在自己的受控环境运行；核对 payload 的版本、ZIP 大小、SHA256 和官方地址。
openssl dgst -sha256 -sign /your/private/key.pem -out manifest.sig manifest.payload
# 构建侧从签名者接收二进制 manifest.sig，验证后组装公告：
python installer/sign_manifest.py 0.4.2 TongChat-Windows-x64-0.4.2.zip latest-v3.json --attach-signature manifest.sig
```

## 3. 保留登录与数据
使用同一个 Windows 用户、在现有程序目录覆盖、安装页保持原聊天记录目录，不要先卸载或退出潼Chat账号。新版兼容旧安装把 Cookie 字段存成 `_rest` 的格式。安装器不修改 %LOCALAPPDATA% 下原有的 `TongChatNative\session.dat`、`last-account.dat`、数据目录配置（除非特意改数据目录）或应用设置组织名；无需导出或迁移任何登录凭据。有效会话会继续用，过期/已失效的会话或原来已损坏/不可读的凭据仍需重新登录。聊天与缓存不会因登录失效删除；Windows DPAPI 不允许简单复制到其他用户后继续登录，这是预期保护。

隔离测试（在未固定公钥的私有源码模板执行）：设 `PYTHONPATH` 包含环境中的 PySide6，并执行 `python tests/migration_v3_integration.py --base /path/to/verified-0.4.1.zip`。测试自己创建一次性测试密钥，验证结束后删除；不会生成正式签名或正式 EXE。Win32 DPAPI 和安装器的真实 Windows 执行仍需在测试 Windows 用户上验证。
