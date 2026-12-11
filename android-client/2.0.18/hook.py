"""Apply additive Android 2.0.18 integration to an exactly pinned, decoded 2.0.17 APK."""
from pathlib import Path
import re,sys,shutil
from zipfile import ZipFile
from hashlib import sha256
ROOT=Path(__file__).resolve().parent
def check(s,a,b,count=1):
    assert s.count(a)==count,(a,s.count(a),count)
    return s.replace(a,b)
def method(s, prefix, func):
    pattern=re.compile(r'(^\.method '+re.escape(prefix)+r'[^\n]*\n)(.*?)(^\.end method)',re.M|re.S)
    def edit(m):return m[1]+func(m[2])+m[3]
    s,n=pattern.subn(edit,s);assert n==1,(prefix,n)
    return s
def add_owner(scope, name, invoke):
    p=next(scope.rglob(name+'.smali'));p.write_text(invoke(p.read_text()))
def main():
    apk=ROOT/'base.apk';assert sha256(apk.read_bytes()).hexdigest()=='048372e63c8d94b5d62662277fb2d6b8d5ab884651748364a88145c2bd42b117'
    src=ROOT/'decoded';out=ROOT/'patched'
    shutil.copytree(src,out,dirs_exist_ok=True)
    d='Lcom/dubaocheng/toolkit/'
    # Binding to the precise v2.0.17 methods avoids replacing broader activity and service classes.
    def activity(s):
        s=method(s,'private discover()', lambda b:check(b,'    return-object v0','    invoke-static {p0, v1}, '+d+'MeetingNative;->add('+d+'MainActivity;Landroid/widget/LinearLayout;)V\n\n    return-object v0'))
        s=method(s,'protected onActivityResult(',lambda b:check(b,'    invoke-static {p0, p1, p2, p3}, '+d+'ChatActions;',f'''    invoke-static {{p0, p1, p2, p3}}, {d}MeetingNative;->result({d}MainActivity;IILandroid/content/Intent;)Z
    move-result v0
    if-eqz v0, :meeting_next
    return-void
    :meeting_next
    invoke-static {{p0, p1, p2, p3}}, {d}ChatActions;'''))
        for m in ['closeDetail()','protected onDestroy()']:
            s=method(s,m,lambda b:re.sub(r'(\.locals \d+\n)', r'\1'+'    invoke-static/range {p0 .. p0}, '+d+'MeetingNative;->close('+d+'MainActivity;)V\n    invoke-static/range {p0 .. p0}, '+d+'RegistrationNative;->close('+d+'MainActivity;)V\n',b,count=1))
        return s
    add_owner(out,'MainActivity',activity)
    add_owner(out,'AccountNext',lambda s:method(s,'static synthetic lambda$0(',lambda b:check(b,
        '    invoke-virtual {p0, v0}, '+d+'MainActivity;->openOfficial(Ljava/lang/String;)V',
        '    invoke-static {p0}, '+d+'RegistrationNative;->open('+d+'MainActivity;)V')))
    def chat(s):
        s=method(s,'private submit()',lambda b:re.sub(r'(\.locals \d+\n)', r'\1'+f'''
    invoke-static/range {{p0 .. p0}}, {d}ChatNext;->submit({d}ChatUi;)Z
    move-result v0
    if-eqz v0, :use_legacy_submit
    return-void
    :use_legacy_submit
''',b,count=1))
        s=method(s,'private conversationOptions()',lambda b:f'''    .locals 0
    invoke-static {{p0}}, {d}ChatNext;->options({d}ChatUi;)V
    return-void
''')
        s=method(s,'private renderList(',lambda b:check(b,'    move-object/from16 v8, p2',f'''    move-object/from16 v0, p1
    const/4 v1, 0x0
    invoke-static {{v7, v0, v1}}, {d}ChatNext;->order({d}ChatUi;Lorg/json/JSONArray;Z)Lorg/json/JSONArray;
    move-result-object v0
    move-object/from16 p1, v0
    move-object/from16 v8, p2
    const/4 v1, 0x1
    invoke-static {{v7, v8, v1}}, {d}ChatNext;->order({d}ChatUi;Lorg/json/JSONArray;Z)Lorg/json/JSONArray;
    move-result-object v8
    const-string v0, ""
    move-object/from16 p3, v0
'''))
        s=method(s,'private item(',lambda b:check(b,'    .locals 8',f'''    .locals 8
    invoke-static {{p0, p1, p2}}, {d}ChatNext;->border({d}ChatUi;Landroid/widget/LinearLayout;Ljava/lang/String;)V
    invoke-static {{p0, p2, p3}}, {d}ChatNext;->display({d}ChatUi;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;
    move-result-object p3
'''))
        s=method(s,'private showProfile(', lambda b:check(b,'    move-result-object v15',f'''    move-result-object v15
    invoke-static {{v10, v12, v15}}, {d}ChatNext;->profile({d}ChatUi;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;
    move-result-object v15
'''))
        s=method(s,'private renderMessages(',lambda b:check(b,'    invoke-static {v2, v11}, '+d+'ChatPhotoRender;->tagText(Landroid/view/View;Lorg/json/JSONObject;)V',
            '    invoke-static {v2, v11}, '+d+'ChatPhotoRender;->tagText(Landroid/view/View;Lorg/json/JSONObject;)V\n    invoke-static {v2, v11}, '+d+'ChatNext;->tag(Landroid/view/View;Lorg/json/JSONObject;)V'))
        needle='    invoke-static/range {p0 .. p0}, '+d+'ChatPhotoRender;->rendered('+d+'ChatUi;)V'
        s=check(s,needle,needle+'\n    invoke-static/range {p0 .. p0}, '+d+'ChatNext;->afterRender('+d+'ChatUi;)V',3)
        s=method(s,'private tab(',lambda b:check(b,f'''    invoke-direct {{v0, v3, v6, v7}}, {d}ChatUi;->portrait(Ljava/lang/String;Ljava/lang/String;I)Landroid/widget/FrameLayout;

    move-result-object v6

    invoke-virtual {{v1, v6}}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V''','    # New follows row has no avatar/icon.'))
        s=method(s,'private loadFollowers(',lambda b:check(b,
            '    invoke-virtual {v0, v3, v1}, '+d+'Api;->get(Ljava/lang/String;'+d+'Api$Reply;)V',
            '    iget-object v2, p0, '+d+'ChatUi;->a:'+d+'MainActivity;\n'
            +'    invoke-static {v0, v3, v1, v2}, '+d+'CachedReads;->get('+d+'Api;Ljava/lang/String;'+d+'Api$Reply;Landroid/content/Context;)V'))
        return s
    add_owner(out,'ChatUi',chat)
    add_owner(out,'Moments',lambda s:method(s,'private loadNotices(', lambda b:check(b,
        '    invoke-virtual {v1, v0, v2}, '+d+'Api;->get(Ljava/lang/String;'+d+'Api$Reply;)V',
        '    iget-object v3, p0, '+d+'Moments;->a:'+d+'MainActivity;\n'
        +'    invoke-static {v1, v0, v2, v3}, '+d+'CachedReads;->get('+d+'Api;Ljava/lang/String;'+d+'Api$Reply;Landroid/content/Context;)V')))
    def badge(s):
        return method(s,'static decorateTrailing(',lambda b: re.sub(r'(\.locals \d+\n)',r'\1'+f'''    invoke-static {{p0,p1}}, {d}ChatNext;->badge(Landroid/widget/TextView;Ljava/lang/String;)Z
    move-result v0
    if-eqz v0, :existing_badge
    return-void
    :existing_badge
''',b,count=1))
    add_owner(out,'UnreadBadge',badge)
    def updates(s):
        a='"\\u4ece\\u5b98\\u7f51\\u5728\\u6f7cChat\\u5185\\u4e0b\\u8f7d\\u66f4\\u65b0\\u3002'
        m=re.findall(re.escape(a)+r'[^"\n]*"',s);assert len(m)==1
        b="即将开始更新。更新如遇到问题，请咨询 AI 客服。"
        j='"'+''.join(("\\u%04x"%ord(c)) if ord(c)>127 else c for c in b)+'"'
        return check(s,m[0],j)
    add_owner(out,'AppUpdates',updates)
    def notices(s):
        return method(s,'static synthetic lambda$4(',lambda b:check(b,'    invoke-virtual {v15, v7, v9}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;Z)Z\n\n    move-result v22',
        '''    invoke-virtual {v15, v7, v9}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;Z)Z
    move-result v22
    if-eqz v22, :mute_checked
    move-object/from16 v7, p0
    invoke-static {v12, v7, v15}, Lcom/dubaocheng/toolkit/ChatNext;->noticeMuted(Landroid/content/Context;Ljava/lang/String;Lorg/json/JSONObject;)Z
    move-result v7
    if-eqz v7, :mute_checked
    const/16 v22, 0x0
    :mute_checked'''))
    add_owner(out,'AppNotices',notices)
    add_owner(out,'ChatPhotoLocal',lambda s:s+"""
.method static v3LocalBytes(Landroid/app/Activity;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Z)[B
    .locals 2
    invoke-static {p0}, Lcom/dubaocheng/toolkit/ChatPhotoLocal;->root(Landroid/app/Activity;)Ljava/io/File;
    move-result-object v0
    invoke-static {v0,p1,p2,p3,p4}, Lcom/dubaocheng/toolkit/ChatPhotoLocal;->canonicalPhoto(Ljava/io/File;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Z)Ljava/io/File;
    move-result-object v0
    if-nez v0, :read_v3_photo
    const/4 v0, 0x0
    return-object v0
    :read_v3_photo
    const v1, 0x100000
    invoke-static {v0,v1}, Lcom/dubaocheng/toolkit/ChatPhotoLocal;->fileBytes(Ljava/io/File;I)[B
    move-result-object v0
    return-object v0
.end method
""")
    photo=[p for p in out.rglob('ChatPhotoRender*.smali') if p.name.startswith(('ChatPhotoRender.','ChatPhotoRender$'))]
    assert len(photo)>2
    for p in photo:p.unlink()
if __name__=='__main__':main()
