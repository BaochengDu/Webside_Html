#!/usr/bin/env python3
from pathlib import Path
import sys
d=Path(sys.argv[1])/'smali/com/dubaocheng/toolkit'
p=d/'MainActivity.smali';s=p.read_text()
def once(s, old, new):
    assert s.count(old)==1,old
    return s.replace(old,new)
a=s.index('.method private discover()'); z=s.index('.end method',a); discover=s[a:z]
start=discover.index('    const-string v2, "\\u793e\\u4ea4"')
end=discover.index('    .line 220',start)
def heading(label):
    return ('    const-string v2, "'+label+'"\n\n'
            '    invoke-static {p0, v1, v2}, Lcom/dubaocheng/toolkit/TravelNative;->categorize(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;Ljava/lang/String;)V\n\n')
discover=discover[:start]+heading("社交")+discover[end:]
start=discover.index('    const-string v2, "\\u5de5\\u5177"')
end=discover.index('    .line 221',start)
travel="    invoke-static {p0, v1}, Lcom/dubaocheng/toolkit/TravelNative;->addDiscover(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;)V\n\n"
discover=discover[:start]+travel+heading("处理文件")+discover[end:]
discover=once(discover,'    .line 224\n',heading("音视频")+'    .line 224\n')
discover=once(discover,'    .line 225\n',heading("休闲")+'    .line 225\n')
s=s[:a]+discover+s[z:]
s=once(s,'    invoke-static {p0}, Lcom/dubaocheng/toolkit/Appearance;->initialize(Lcom/dubaocheng/toolkit/MainActivity;)V\n',
'    invoke-static {p0}, Lcom/dubaocheng/toolkit/Appearance;->initialize(Lcom/dubaocheng/toolkit/MainActivity;)V\n\n'
'    invoke-static {p0}, Lcom/dubaocheng/toolkit/TravelNative;->sweep(Landroid/content/Context;)V\n')
p.write_text(s)
p=d/'ChatUi.smali';s=p.read_text()
a=s.index('.method private renderMessages(Z)V');z=s.index('.end method',a); msg=s[a:z]
select='    invoke-virtual {v7, v3}, Landroid/widget/TextView;->setTextIsSelectable(Z)V\n'
msg=once(msg,select,select+'\n    iget-object v8, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;\n\n'
'    invoke-static {v7, v8, v11}, Lcom/dubaocheng/toolkit/TravelNative;->prepareChat(Landroid/widget/TextView;Lcom/dubaocheng/toolkit/MainActivity;Lorg/json/JSONObject;)V\n')
p.write_text(s[:a]+msg+s[z:])
p=d/'Api.smali';s=p.read_text()
assert ' travelNative(' not in s
s+='''
.method final travelNative(Ljava/lang/String;JLorg/json/JSONObject;)Lorg/json/JSONObject;
    .locals 7

    invoke-virtual {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/Api;->subtitleCloudCookie(Ljava/lang/String;J)Ljava/lang/String;

    move-result-object v4

    move-object v0, p0
    const-string v1, "PUT"
    const-string v2, "/api/cloud-session"
    move-object v3, p4
    const/4 v5, 0x0
    const v6, 0x16e360

    invoke-direct/range {v0 .. v6}, Lcom/dubaocheng/toolkit/Api;->site(Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/String;I)Lcom/dubaocheng/toolkit/Api$Response;

    move-result-object v0
    invoke-static {v0}, Lcom/dubaocheng/toolkit/Api;->checked(Lcom/dubaocheng/toolkit/Api$Response;)V
    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/Api$Response;->json()Lorg/json/JSONObject;

    move-result-object v0
    return-object v0
.end method
'''
p.write_text(s)
