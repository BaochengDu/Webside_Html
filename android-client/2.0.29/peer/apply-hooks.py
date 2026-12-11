#!/usr/bin/env python3
"""Apply minimal peer-cache binding to an apktool-decoded Android 2.0.28 tree."""
import sys
from pathlib import Path

root = Path(sys.argv[1])
chat = root / 'smali/com/dubaocheng/toolkit/ChatUi.smali'
pm = root / 'smali_classes4/com/dubaocheng/toolkit/ProfileMoments.smali'

def replace(s, old, new):
    assert s.count(old) == 1, old
    return s.replace(old, new)

def method(s, name, transform):
    start = next(s.index(line) for line in s.splitlines() if line.startswith('.method ') and name+'(' in line)
    end = s.index('.end method',start)
    return s[:start] + transform(s[start:end]) + s[end:]

P = 'Lcom/dubaocheng/toolkit/PeerProfileCache;'
A = 'Lcom/dubaocheng/toolkit/MainActivity;'
ctx = 'Landroid/content/Context;'
STR = 'Ljava/lang/String;'
J = 'Lorg/json/JSONObject;'
C = 'Lcom/dubaocheng/toolkit/ChatUi;'
S = 'Lcom/dubaocheng/toolkit/ProfileMoments$Scope;'

def get(a,user,key,result,field):
    return f'    const-string {key}, "{field}"\n\n    invoke-static {{{a}, {user}, {key}}}, {P}->read({A}{STR}{STR}){J}\n\n    move-result-object {result}\n'

def put(a,user,val,field):
    return f'    invoke-static {{{a}, {user}, {val}}}, {P}->save{field}({A}{STR}{J})V\n'

def profile(m):
    start = m.index('    :try_start_0',m.index('    .line 975'))
    end = m.index('    move-object v0, p0',start)
    m = m[:start] + f'    iget-object v0, v7, {C}->a:{A}\n\n' + get('v0','v6','v9','v8','profile') + '''
    if-nez v8, :peer_initial_cached

    new-instance v8, Lorg/json/JSONObject;

    invoke-direct {v8}, Lorg/json/JSONObject;-><init>()V

    const-string v5, "\\u6b63\\u5728\\u52a0\\u8f7d\\u4e3b\\u9875\\u2026"

    goto :peer_initial_network

    :peer_initial_cached
    const/4 v5, 0x0

    :peer_initial_network
''' + get('v0','v6','v9','v4','network') + '\n' + m[end:]
    return m

def profile_callback(m):
    start = m.index('    if-eqz p6, :cond_2',m.index('    :goto_0'))
    end = m.index('    move-object v0, p0',start)
    m = m[:start] + f'    iget-object v0, v7, {C}->a:{A}\n\n    move-object v8, p4\n\n' + f'    if-eqz p7, :peer_save_profile\n\n    goto :peer_keep_profile\n\n    :peer_save_profile\n' + put('v0','v8','p6','Profile') + '\n    :peer_keep_profile\n' + get('v0','v8','v1','v4','network') + '\n' + m[end:]
    return m

def network_callback(m):
    section = '''
    :cond_1
    const/4 p1, 0x0

    :goto_0
    if-eqz p1, :cond_2

    goto :goto_1

    :cond_2
    const/4 p7, 0x0

    :goto_1
    move-object v4, p7

    if-eqz p1, :cond_3

    goto :goto_2
'''
    return replace(m,section,f'''
    :cond_1
    const/4 p1, 0x0

    :goto_0
    iget-object v0, p0, {C}->a:{A}

    if-eqz p1, :cond_2

    if-nez p8, :cond_2

''' + put('v0','p4','p7','Network') + '''
    move-object v4, p7

    goto :goto_2

    :cond_2
''' + get('v0','p4','v1','v4','network') + '''
    if-eqz v4, :cond_3

    goto :goto_2
''')

def follow_callback(m):
    return replace(m,'    :cond_1\n    move-object v3, p7\n',f'''
    :cond_1
    iget-object v3, v6, {C}->a:{A}

''' + put('v3','v2','v4','Network')+'''
    move-object v3, p7
''')

def resume(m):
    return replace(m,'    .locals 3\n','    .locals 3\n\n'+f'    iget-object v0, p0, {C}->a:{A}\n\n    invoke-static {{v0}}, {P}->onResume({ctx})V\n')

def preview(m):
    return replace(m,'''    :cond_4
    if-eqz p4, :cond_5''','''    :cond_4
    if-eqz p4, :cond_5''') if False else replace(m,'''    if-eqz p4, :cond_4

    if-nez v12, :cond_3''',f'''    if-nez p4, :peer_preview_own

    move-object/from16 v4, p2

    invoke-static {{v0, v4}}, {P}->readPreview({A}{STR})Lorg/json/JSONArray;

    move-result-object v12

    invoke-static {{v12}}, Lcom/dubaocheng/toolkit/ProfileMoments;->first(Lorg/json/JSONArray;){J}

    move-result-object v13

    if-eqz v13, :cond_4

    const-string v2, ""

    goto :goto_1

    :peer_preview_own
    if-nez v12, :cond_3''').replace('    const/4 v6, 0x1\n    move-object v2, v1', '    move/from16 v6, p4\n    move-object v2, v1').replace('    const/4 v6, 0x1\n\n    move-object v2, v1', '    move/from16 v6, p4\n\n    move-object v2, v1')

def preview_callback(m):
    return replace(m,'''    :cond_3
    move-object v4, p0

    :goto_1
    if-nez v5, :cond_4

    if-nez p3, :cond_4

    return-void''',f'''    :cond_3
    move-object v4, p0

    iget-object v2, v4, {S}->a:{A}

    move-object/from16 v3, p5

    invoke-static {{v2, v3, v0}}, {P}->savePreview({A}{STR}Lorg/json/JSONArray;)V

    :goto_1
    if-nez v5, :cond_4

    if-nez p3, :cond_4

    const/16 v2, 0x8

    invoke-virtual {{p1, v2}}, Landroid/widget/LinearLayout;->setVisibility(I)V

    invoke-virtual {{p1}}, Landroid/widget/LinearLayout;->removeAllViews()V

    return-void''')

c = chat.read_text()
for name,f in [('profile',profile),('lambda$55$com-dubaocheng-toolkit-ChatUi',profile_callback),
               ('lambda$56$com-dubaocheng-toolkit-ChatUi',network_callback),
               ('lambda$58$com-dubaocheng-toolkit-ChatUi',follow_callback),('resume',resume)]:
    c = method(c,name,f)
m = method(pm.read_text(),'attachPreview',preview)
m = method(m,'lambda$6',preview_callback)
chat.write_text(c)
pm.write_text(m)
