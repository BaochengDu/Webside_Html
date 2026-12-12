#!/usr/bin/env python3
"""Verify hook counts, ABI, no unintended widget paths, and WCAG text contrast."""
from pathlib import Path
from collections import Counter
import re,sys
root=Path(sys.argv[1])
pkg='com/dubaocheng/toolkit'
prefix='L'+pkg+'/'
polish=prefix+'WindowPolish'
classes={}
for f in root.glob('smali*/'+pkg+'/*.smali'):
    s=f.read_text()
    cls=re.search(r'^\.class .*?(L[^;]+;)$',s,re.M)
    assert cls,f
    assert cls[1] not in classes,(cls[1],f)
    classes[cls[1]]=s
methods={c:{spec.split()[-1]:spec.split()[:-1] for spec in re.findall(r'^\.method (.*)$',s,re.M)} for c,s in classes.items()}
counts=Counter()
calls=re.compile(r'^ *invoke-([\w/]+) (\{[^}\n]*\}), (Lcom/dubaocheng/toolkit/[^;]+;)->(\S+)',re.M)
for cls,s in classes.items():
    for mode,regs,target,name in calls.findall(s):
        if not (target.startswith(polish) or cls.startswith(polish)): continue
        if not target.startswith(polish):
            assert (target,name)==(prefix+'Appearance;','dark(Landroid/content/Context;)Z')
        declared=methods[target].get(name)
        assert declared,(cls,mode,target,name)
        assert ('static' in declared)==mode.startswith('static'),(cls,mode,target,name)
        assert ('private' not in declared or cls==target),(cls,target,name)
        assert not mode.startswith('direct') or ('private' in declared or name.startswith('<init>'))
        if not cls.startswith(polish):
            counts[name]+=1
            assert regs.count(' .. ')<=1
assert counts==Counter({
    'show(Landroid/app/AlertDialog$Builder;)Landroid/app/AlertDialog;':26,
    'show(Landroid/app/AlertDialog;)V':11,
    'scroll(Landroid/view/View;)V':8,
    'showMenu(Landroid/widget/PopupWindow;Landroid/view/View;III)V':1,
}),counts
assert all('Landroid/app/AlertDialog$Builder;->show()Landroid/app/AlertDialog;' not in s for s in classes.values())
assert all('Landroid/app/AlertDialog;->show()V' not in s for c,s in classes.items() if not c.startswith(polish))
assert sum(s.count('Landroid/app/Dialog;->show()V') for s in classes.values())==2  # full-screen photo viewers
appearance=classes[prefix+'Appearance;']
assert 'setSingleChoiceItems([Ljava/lang/CharSequence;ILandroid/content/DialogInterface$OnClickListener;)' in appearance
assert 'setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)' in appearance
main=classes[prefix+'MainActivity;']
assert 'requestPermissions([Ljava/lang/String;I)' in main or any('requestPermissions([Ljava/lang/String;I)' in s for s in classes.values())
assert '->startActivity(Landroid/content/Intent;)V' in classes[prefix+'AppUpdates;']
# Use the same original known 2.0.35/36 row metadata hot path, touching no registers.
chat=classes[prefix+'ChatUi;']
assert ('invoke-static {v0, v2, v3}, '+prefix+'MessageRowActions;->decorate') in chat
assert '.method final actionsJumpHistory(Lorg/json/JSONArray;I)V' in chat

def whitepoint(hex_color):
    rgb=[int(hex_color[i:i+2],16)/255 for i in (0,2,4)]
    def linear(x): return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
    return sum(linear(v)*k for v,k in zip(rgb,(.2126,.7152,.0722)))
pairs=[('231b36','fcfaff'),('635671','fcfaff'),('633ca3','f0e8fc'),('352746','ffe691'),
       ('f7efff','272137'),('c5b8d4','272137'),('d8beff','403055'),('352746','ffe58c')]
for fg,bg in pairs:
    a,b=sorted((whitepoint(fg),whitepoint(bg)))
    assert (b+.05)/(a+.05)>=4.5,(fg,bg)
print('46 register-preserving ABI hooks; native selection, photo viewer, permissions and install paths intact; all text contrast pairs ≥4.5:1')
