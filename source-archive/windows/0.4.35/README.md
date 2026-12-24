# 潼Chat 0.4.35 圆角窗体补丁
基于官方 0.4.34 源码包（SHA256 b7a249ed04692bffad956c933be03aacdc0b5b0105f38cee917d00ef08b1f08a）。
在源码根目录应用 rounded-window.patch，替换根目录 TongChat.ico 和 app/tongchat-brand.png。
窗口使用 Qt 的真实圆角区域，最大化、全屏撤销裁切，恢复/调整窗口时重新计算；保留系统拖拽、窗口缩放和捕获键盘焦点。
图标透明角为原图的圆角遮罩，不改猫耳潼字；快捷方式指向 ICO，系统可能有图标缓存。
离线 Qt 测试通过三宽度、深浅主题、键盘、分隔拖动、窗口掩膜几何及最大化还原；Linux offscreen 不呈现操作系统裁切，Windows 真机仍需确认。

在源码目录生成多尺寸透明 ICO：`python -c "from PIL import Image; Image.open('app/tongchat-brand.png').save('TongChat.ico', sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])"`。
