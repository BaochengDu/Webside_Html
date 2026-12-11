#!/usr/bin/env python3
"""Apply conservative Android Bowen voice overlays to a 2.0.29 apktool tree."""
from pathlib import Path
import re
import shutil
import sys

root = Path(sys.argv[1])
helpers = Path(sys.argv[2])
package = Path("com/dubaocheng/toolkit")
target = root/"smali"/package
if not all((target/x).is_file() for x in ("Api.smali","ChatUi.smali")):
    raise SystemExit("Expected Android 2.0.29 main DEX")
helper = "Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;"
chat = "Lcom/dubaocheng/toolkit/ChatUi;"
string = "Ljava/lang/String;"
json = "Lorg/json/JSONObject;"
obj = "Landroid/view/View;"
api_path=target/"Api.smali"
ui_path=target/"ChatUi.smali"

def one(old,needle,replacement):
    if old.count(needle)!=1:
        raise SystemExit(f"Can't patch expected anchor {needle!r} ({old.count(needle)})")
    return old.replace(needle,replacement)

def in_method(src, signature, fn):
    pattern = r"(?ms)^\.method [^\n]*?"+re.escape(signature)+r"[^\n]*\n.*?^\.end method"
    matches=list(re.finditer(pattern,src))
    assert len(matches)==1,(signature,len(matches))
    m=matches[0]
    return src[:m.start()]+fn(m.group())+src[m.end():]

def insert_first_instruction(src, method):
    return in_method(src, method,lambda b: re.sub(r"(\.locals \d+\n)",lambda m:m[1]+"\n    invoke-static {}, "+helper+"->stop()V\n",b,count=1))

a=api_path.read_text()
a=in_method(a, "needsAuth(", lambda m:one(m,'    const-string v0, "/api/cloud-session"',f'''    const-string v0, "/api/avatar-voice?"

    invoke-virtual {{p0, v0}}, {string}->startsWith({string})Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "/api/cloud-session"'''))

u=ui_path.read_text()
for signature in ("activePeer:", "detailMode:", "sending:", "disk:"):
    u,n=re.subn(r"(?m)^\.field private ([^\n]*?"+re.escape(signature)+r")",r".field \1",u)
    assert n==1,signature
for signature in ("card(", "ink(", "muted(", "localMessage(", "reloadHistory("):
    u,n=re.subn(r"(?m)^\.method private ([^\n]*?"+re.escape(signature)+r")",r".method \1",u)
    assert n==1,signature
# Changing a private instance method to package-visible makes it virtual in DEX.
# All existing call sites, including /range forms, must change opcode together.
u,n=re.subn(r"(?m)^([ \t]+)invoke-direct((?:/range)? \{[^}\n]+\}, Lcom/dubaocheng/toolkit/ChatUi;->(?:card|ink|muted|reloadHistory)\()",r"\1invoke-virtual\2",u)
assert n==34,n
for method in ("beginDetail(", "pause(", "signedOutRetainingHistory("):
    u=insert_first_instruction(u,method)

def submit(m):
    m=one(m,"    move-result-object v7\n\n    .line 830",f'''    move-result-object v7

    invoke-static {{v9, v5, v2, v8, v7}}, {helper}->submitted({chat}{string}{string}{string}{json})V

    .line 830''')
    m=one(m,"    move-result-object v15\n\n    if-eqz v6, :cond_5",f'''    move-result-object v15

    invoke-static {{v15}}, {helper}->localAudio({string})Z

    move-result v0

    if-eqz v0, :tc_voice_context_done

    move-object/from16 v16, v2

    goto :goto_6

    :tc_voice_context_done
    if-eqz v6, :cond_5''')
    return m

def reply(m):
    return one(m,"    :cond_4\n    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J",f'''    :cond_4
    invoke-static {{v0, v6, v3, v1, v4}}, {helper}->pace({chat}{string}{string}{json}{string}){string}

    move-result-object v4

    invoke-static {{}}, Ljava/lang/System;->currentTimeMillis()J''')

def render(m):
    anchor="    const-string v7, \"body\"\n\n    invoke-virtual {v11, v7}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;"
    return one(m,anchor,f'''    invoke-static {{v0, v11}}, {helper}->bubble({chat}{json}){obj}

    move-result-object v7

    if-eqz v7, :tc_voice_render_text

    invoke-virtual {{v2, v6}}, Landroid/widget/LinearLayout;->addView({obj})V

    new-instance v3, Landroid/widget/LinearLayout$LayoutParams;

    invoke-direct {{v3, v4, v4}}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    const/4 v10, 0x7

    invoke-virtual {{v0, v10}}, {chat}->dp(I)I

    move-result v6

    iput v6, v3, Landroid/widget/LinearLayout$LayoutParams;->leftMargin:I

    invoke-virtual {{v2, v7, v3}}, Landroid/widget/LinearLayout;->addView({obj}Landroid/view/ViewGroup$LayoutParams;)V

    goto/16 :goto_6

    :tc_voice_render_text
{anchor}''')

def list_preview(m):
    return one(m,"    :cond_16\n    invoke-virtual {v0, v15}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;\n\n    move-result-object v0",f'''    :cond_16
    invoke-virtual {{v0, v15}}, Lorg/json/JSONObject;->optString({string}){string}

    move-result-object v0

    invoke-static {{v0}}, {helper}->preview({string}){string}

    move-result-object v0''')

u=in_method(u,"renderList(",list_preview)
u=in_method(u,"submitAi(",submit)
u=in_method(u,"lambda$48$com-dubaocheng-toolkit-ChatUi(",reply)
u=in_method(u,"renderMessages(",render)
files=[*helpers.glob("AvatarVoiceAndroid*.smali"),*helpers.glob("VoicePolicy*.smali")]
assert len(files)>=3,files
assert all(not (target/f.name).exists() for f in files)
ui_path.write_text(u)
api_path.write_text(a)
for f in files:
    shutil.copy2(f,target/f.name)

