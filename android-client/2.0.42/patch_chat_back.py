from pathlib import Path
import sys
p=Path(sys.argv[1])/'smali/com/dubaocheng/toolkit/ChatUi.smali'
s=p.read_text()
old='invoke-static {v7, v8, v11}, Lcom/dubaocheng/toolkit/TravelNative;->chatCard(Landroid/widget/TextView;Lcom/dubaocheng/toolkit/MainActivity;Lorg/json/JSONObject;)Landroid/view/View;'
assert s.count(old)==1
p.write_text(s.replace(old,'invoke-static {v7, v8, v11, v0}, Lcom/dubaocheng/toolkit/TravelNative;->chatCard(Landroid/widget/TextView;Lcom/dubaocheng/toolkit/MainActivity;Lorg/json/JSONObject;Lcom/dubaocheng/toolkit/ChatUi;)Landroid/view/View;'))
