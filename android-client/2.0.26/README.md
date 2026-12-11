# 潼Chat Android 2.0.26（versionCode 40）

基于 [官方 2.0.25 APK](https://github.com/BaochengDu/Webside_Html/releases/tag/toolkit-v2.0.25) 的增量源码，不是原始完整 Gradle 工程。不含安装包、签名文件、访问令牌或用户数据。

- 基线 2.0.25 SHA-256：`81d80999105b164f02d75febff4d3e6525582cdc449168ce1a245df9fce803d4`
- 2.0.26 已签名构建 SHA-256：`01807473ae3fd4a747610924ff68e166328d3032c0250d8e7dbd1a8d1dfdab21`
- 设置 → 关于潼Chat → 投诉结果，只查询当前登录账号的投诉/申诉、状态和回复。
- “我”页的关注、粉丝数字可进入自己的列表；计数按账号保留本地上次值，联网后更新。其他人的主页权限不变。
- “视频字幕”详情内增加黄色潼币提示卡。保持聊天、后台下载/确认安装与既有通知逻辑不变。
- `java/`：可读界面源码；`stubs/` 是编译接口描述，不打入安装包；`hook.py` 接入旧包入口并替换离线资产；`tests/` 是模拟账号/界面/接口夹具。

## 重建

准备 Java、Python 3、zip、Apktool 2.12.1、ECJ、Android SDK 35、D8，传入对应工具的绝对路径：

```sh
APKTOOL_JAR=/path/apktool.jar ECJ_JAR=/path/ecj.jar ANDROID_JAR=/path/android.jar D8=/path/d8 \
  bash rebuild-unsigned.sh official-2.0.25.apk tongchat-unsigned.apk
```

脚本会重建并核验非签名文件的摘要，不会签名或发布。
