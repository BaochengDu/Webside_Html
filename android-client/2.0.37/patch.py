#!/usr/bin/env python3
"""Register-preserving appearance hooks on the exact 2.0.36 disassembly."""
from pathlib import Path
import collections,re,sys
decoded,helpers=map(Path,sys.argv[1:3])
package='com/dubaocheng/toolkit'
target='L'+package+'/WindowPolish;'
a='Landroid/app/AlertDialog;'
b='Landroid/app/AlertDialog$Builder;'
v='Landroid/view/View;'
p='Landroid/widget/PopupWindow;'
prefix=r'(?m)^(\s*)invoke-virtual(?P<mode>/range)? (?P<regs>\{[^}\n]*\}), '
assert (decoded/'smali'/package/'MainActivity.smali').is_file()
hooks=collections.Counter()
files_by_dex=collections.defaultdict(list)

def call(s,klass,signature,replacement):
    return re.subn(prefix+re.escape(klass+'->'+signature)+r'$',lambda m:
        m[1]+'invoke-static'+(m['mode'] or '')+' '+m['regs']+', '+target+'->'+replacement,s)

def scroller(m):
    recv=m[2]
    # Existing constructor, parameter and .locals unchanged. The object is initialized now.
    if re.search(r'^\s*invoke-static/range \{'+recv+r' \.\. '+recv+r'\}, '+target+'->scroll',m[0],re.M):
        raise AssertionError('existing hook')
    return m[0]+'\n    invoke-static/range {'+recv+' .. '+recv+'}, '+target+'->scroll('+v+')V'

sc=re.compile(r'(?m)^(    invoke-direct(?:/range)? \{([vp]\d+)[^}\n]*\}, Landroid/widget/(?:ScrollView|HorizontalScrollView);-><init>\(Landroid/content/Context;\)V)$')
for sub in sorted(decoded.glob('smali*')):
    for f in sorted((sub/package).glob('*.smali')):
        content=f.read_text()
        assert target+'->' not in content,(f,'Already patched?')
        s,n=call(content,b,'show()'+a,'show('+b+')'+a)
        hooks['app_alert_builder']+=n
        s,n=call(s,a,'show()V','show('+a+')V')
        hooks['app_alert_explicit']+=n
        s,n=sc.subn(scroller,s)
        hooks['app_scroll']+=n
        if f.name=='MessageRowActions.smali':
            s,n=call(s,p,'showAsDropDown('+v+'III)V','showMenu('+p+v+'III)V')
            hooks['chat_popup']+=n
        if s!=content:
            f.write_text(s)
            dex='classes'+sub.name.removeprefix('smali').removeprefix('_classes')+'.dex'
            files_by_dex[dex].append(f.name)
assert hooks==collections.Counter({'app_alert_builder':26,'app_alert_explicit':11,'app_scroll':8,'chat_popup':1}),hooks
assert set(files_by_dex)=={'classes.dex','classes2.dex','classes3.dex','classes4.dex','classes5.dex','classes6.dex'},files_by_dex.keys()
for helper in helpers.glob('WindowPolish*.smali'):
    assert not (decoded/'smali'/package/helper.name).exists()
    (decoded/'smali'/package/helper.name).write_bytes(helper.read_bytes())
print(dict(hooks))
for part,files in sorted(files_by_dex.items()): print(part,', '.join(files))
