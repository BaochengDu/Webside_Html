#!/usr/bin/env python3
"""Small validated 2.0.35 hooks; no hand-edited register bumps in ChatUi."""
import re
import sys
from pathlib import Path

decoded, helpers = map(Path, sys.argv[1:])
base = decoded/'smali/com/dubaocheng/toolkit'
F = 'Lcom/dubaocheng/toolkit/'
UI = F+'ChatUi;'
API = F+'Api;'
ACT = F+'MainActivity;'
FIX = F+'SocialUiFix;'
M = F+'Moments;'
MS = F+'Moments$Screen;'

def edit(path, method, replace):
    raw=path.read_text()
    parts = re.split(r'(?m)(^\.method [^\n]*\n.*?^\.end method$)',raw,flags=re.S|re.M)
    wanted=[i for i in range(1,len(parts),2) if method in parts[i].splitlines()[0]]
    assert len(wanted)==1, (path,method,wanted)
    i=wanted[0]
    result=replace(parts[i])
    assert result != parts[i], (path,method)
    parts[i]=result
    path.write_text(''.join(parts))

def once(s,a,b):
    assert s.count(a)==1,repr(a)
    return s.replace(a,b)

def append(path,s):
    path.write_text(path.read_text()+'\n'+s+'\n')

chat=base/'ChatUi.smali'
edit(chat,'renderMessages(Z)',lambda s:once(s,
    '    if-nez v9, :cond_f\n\n    .line 935\n',
    '    .line 935\n'))  # Reuse exactly the same profile listener for both sides.
edit(chat,'showConversation(Ljava/lang/String;',lambda s:once(s,
    '    iput-object v0, v6, '+UI+'->thread:Lorg/json/JSONObject;',
    '    iput-object v0, v6, '+UI+'->thread:Lorg/json/JSONObject;\n\n'
    '    invoke-static {v6}, '+FIX+'->refreshSelfOnChat('+UI+')V'))
edit(chat,'lambda$55$com-dubaocheng-toolkit-ChatUi(',lambda s:once(s,
    '    invoke-static {v0, v8, p6}, '+F+'PeerProfileCache;->saveProfile('+ACT+'Ljava/lang/String;Lorg/json/JSONObject;)V',
    '    invoke-static {v0, v8, p6}, '+F+'PeerProfileCache;->saveProfile('+ACT+'Ljava/lang/String;Lorg/json/JSONObject;)V\n\n'
    '    iget-object v1, v0, '+ACT+'->api:'+API+'\n'
    '    invoke-virtual {v1, v8}, '+API+'->refreshAvatar(Ljava/lang/String;)V'))
edit(chat,'lambda$49$com-dubaocheng-toolkit-ChatUi(',lambda s:once(s,
    '    iput-object v1, v0, '+UI+'->activeName:Ljava/lang/String;\n\n    iget-object v3, v0, '+UI+'->toolbarTitle:Landroid/widget/TextView;\n\n    invoke-virtual {v3, v1}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V',
    '    iput-object v1, v0, '+UI+'->activeName:Ljava/lang/String;\n\n    iget-object v3, v0, '+UI+'->toolbarTitle:Landroid/widget/TextView;\n\n'
    '    iget-object v5, v0, '+UI+'->activePeer:Ljava/lang/String;\n'
    '    invoke-static {v0, v5, v1}, '+F+'ChatNext;->display('+UI+'Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;\n'
    '    move-result-object v5\n'
    '    invoke-virtual {v3, v5}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V'))
append(chat,f'''
.method final actionsJumpHistory(Lorg/json/JSONArray;I)V
    .locals 1
    iput-object p1, p0, {UI}->history:Lorg/json/JSONArray;
    iput p2, p0, {UI}->visibleStart:I
    invoke-direct {{p0}}, {UI}->hasOlderLocal()Z
    move-result v0
    iput-boolean v0, p0, {UI}->hasOlder:Z
    const/4 v0, 0x0
    invoke-direct {{p0, v0}}, {UI}->renderMessages(Z)V
    return-void
.end method
'''.strip())
next_paths=list(decoded.glob('smali_classes*/com/dubaocheng/toolkit/ChatNext.smali'))
assert len(next_paths)==1
edit(next_paths[0],' display(',lambda s:once(s,
    '    invoke-static {p0, p1}, '+F+'ChatNext;->alias('+UI+'Ljava/lang/String;)Ljava/lang/String;',
    '    invoke-static {p0, p1, p2}, '+FIX+'->cachedName('+UI+'Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;\n'
    '    move-result-object p2\n'
    '    invoke-static {p0, p1}, '+F+'ChatNext;->alias('+UI+'Ljava/lang/String;)Ljava/lang/String;'))

api=base/'Api.smali'
edit(api,' avatar(Landroid/widget/ImageView;',lambda s:once(s,
    '    invoke-interface {v8, v9}, Ljava/util/concurrent/ExecutorService;->execute(Ljava/lang/Runnable;)V',
    '    invoke-static {v9}, '+FIX+'->submitPortrait(Ljava/lang/Runnable;)V'))
edit(api,' refreshAvatar(',lambda s:once(s,
    '    .locals 0\n\n    .line 417\n    invoke-virtual {p0, p1}, '+API+'->invalidateAvatar(Ljava/lang/String;)V',
    '    .locals 3\n'
    '    iget-object v0, p0, '+API+'->avatarRoot:Ljava/io/File;\n'
    '    iget-object v1, p0, '+API+'->tried:Ljava/util/Map;\n'
    '    iget-object v2, p0, '+API+'->bindings:Ljava/util/Map;\n'
    '    invoke-static {p0, p1, v0, v1, v2}, '+FIX+'->refresh('+API+'Ljava/lang/String;Ljava/io/File;Ljava/util/Map;Ljava/util/Map;)V'))
def portrait(s):
    s=once(s,'    .line 403\n    invoke-direct/range {v1 .. v6}, '+API+'->applyPortrait(Landroid/widget/ImageView;Ljava/lang/String;Landroid/graphics/Bitmap;J)V',
        '    .line 403\n    invoke-direct/range {v1 .. v6}, '+API+'->applyFreshPortrait(Landroid/widget/ImageView;Ljava/lang/String;Landroid/graphics/Bitmap;J)V')
    return once(s,
        '    invoke-virtual {v0, v9}, Landroid/util/LruCache;->remove(Ljava/lang/Object;)Ljava/lang/Object;\n\n    return-void',
        '    invoke-virtual {v0, v9}, Landroid/util/LruCache;->remove(Ljava/lang/Object;)Ljava/lang/Object;\n\n'
        '    move-object v1, p0\n    move-object/from16 v2, p6\n    move-object v3, v9\n    const/4 v4, 0x0\n    move-wide v5, p1\n'
        '    invoke-direct/range {v1 .. v6}, '+API+'->applyFreshPortrait(Landroid/widget/ImageView;Ljava/lang/String;Landroid/graphics/Bitmap;J)V\n\n    return-void')
edit(api,' lambda$10$com-dubaocheng-toolkit-Api(',portrait)
append(api,f'''
.method private applyFreshPortrait(Landroid/widget/ImageView;Ljava/lang/String;Landroid/graphics/Bitmap;J)V
    .locals 1
    iget-object p1, p0, {API}->bindings:Ljava/util/Map;
    invoke-static/range {{p0 .. p5}}, {FIX}->publishPortrait({API}Ljava/util/Map;Ljava/lang/String;Landroid/graphics/Bitmap;J)V
    return-void
.end method
'''.strip())

mom=base/'Moments.smali'
edit(mom,' show(Lorg/json/JSONObject;',lambda s:once(s,
    '    iput-object v1, v12, '+MS+'->notices:Landroid/widget/TextView;',
    '    iput-object v1, v12, '+MS+'->notices:Landroid/widget/TextView;\n\n'
    '    iget v2, v0, '+M+'->unreadNotices:I\n'
    '    invoke-static {v1, v2}, '+FIX+'->bell(Landroid/widget/TextView;I)V'))
edit(mom,' setNoticeCount(I)',lambda s:once(s,
    '    invoke-direct {p0}, '+M+'->noticeLabel()Ljava/lang/String;\n\n    move-result-object v0\n\n    invoke-virtual {p1, v0}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V',
    '    iget v0, p0, '+M+'->unreadNotices:I\n'
    '    invoke-static {p1, v0}, '+FIX+'->bell(Landroid/widget/TextView;I)V'))
edit(mom,' lambda$14$com-dubaocheng-toolkit-Moments(',lambda s:once(s,
    '    invoke-virtual {p0, p2}, '+M+'->setNoticeCount(I)V\n\n    iget-object p4, p0, '+M+'->a:'+ACT+'\n\n    invoke-virtual {p4}, '+ACT+'->momentsNoticesChanged()V',
    '    iget-object p4, p0, '+M+'->a:'+ACT+'\n\n'
    '    invoke-virtual {p4, p2}, '+ACT+'->updateNoticeBadges(I)V\n\n'
    '    invoke-virtual {p4}, '+ACT+'->momentsNoticesChanged()V'))
edit(mom,' lambda$7$com-dubaocheng-toolkit-Moments(',lambda s:once(s,
    '    invoke-virtual {p0, p1}, '+M+'->setNoticeCount(I)V',
    '    if-ltz p1, :cond_0\n'
    '    iget-object p2, p0, '+M+'->a:'+ACT+'\n'
    '    invoke-virtual {p2, p1}, '+ACT+'->updateNoticeBadges(I)V'))
edit(mom,' lambda$9$com-dubaocheng-toolkit-Moments(',lambda s:once(s,
    '    invoke-virtual {p0, v2}, '+M+'->setNoticeCount(I)V',
    '    iget-object p6, p0, '+M+'->a:'+ACT+'\n'
    '    invoke-virtual {p6, v2}, '+ACT+'->updateNoticeBadges(I)V'))
for h in helpers.glob('*.smali'):
    if h.name.startswith(('MessageRowActions','SocialUiFix')):
        (base/h.name).write_bytes(h.read_bytes())
