#!/usr/bin/env python3
"""Apply to a *copy* of an exact 2.0.42 Apktool -r decoded directory."""
from pathlib import Path
import sys
root=Path(sys.argv[1])
p=root/'smali/com/dubaocheng/toolkit/Moments.smali'
s=p.read_text()
S='Lcom/dubaocheng/toolkit/Moments$Screen;'
M='Lcom/dubaocheng/toolkit/Moments;'
H='Lcom/dubaocheng/toolkit/MomentsProgress;'
def once(text,old,new):
    assert text.count(old)==1,old
    return text.replace(old,new)
a=s.index(f'.method private paintRows({S})V')
z=s.index('.end method',a)
method=s[a:z]
method=once(method,f'    iget-object v0, p1, {S}->items:Lorg/json/JSONArray;',f'    invoke-static {{p0, p1}}, {H}->visible({M}{S})Lorg/json/JSONArray;\n\n    move-result-object v0')
s=s[:a]+method+s[z:]
s=once(s,'    invoke-virtual {p2, p3, p1}, Landroid/widget/ScrollView;->scrollTo(II)V',f'    invoke-static {{p2, p3, p1}}, {H}->restore(Landroid/widget/ScrollView;II)V')
a=s.index('.line 94\n    iget-object v0, p0, '+M+'->screen:')
z=s.index('.end method',a)
method=s[a:z]
method=once(method,f'    const/4 v1, 0x1\n\n    invoke-direct {{p0, v0, v1}}, {M}->feed({S}Z)V',f'    invoke-static {{p0, v0}}, {H}->more({M}{S})V')
s=s[:a]+method+s[z:]
# The release class's private inner class has package-access DEX class flags already;
# the InnerClass metadata merely supplied Java source's private modifier.
s+=f'''
.method final progressActive({S})Z
    .locals 1
    invoke-direct {{p0, p1}}, {M}->active({S})Z
    move-result v0
    return v0
.end method

.method final progressPaint({S})V
    .locals 0
    invoke-direct {{p0, p1}}, {M}->paintRows({S})V
    return-void
.end method

.method final progressOlder({S})V
    .locals 1
    const/4 v0, 0x1
    invoke-direct {{p0, p1, v0}}, {M}->feed({S}Z)V
    return-void
.end method
'''
p.write_text(s)
s=p.read_text()
CURSOR='Lcom/dubaocheng/toolkit/MomentCache$Cursor;'
C='Lcom/dubaocheng/toolkit/MomentCache;'
J='Lorg/json/JSONArray;'
a=s.index(f'.method private feed({S}Z)V')
z=s.index('.end method',a)
method=s[a:z]
method=once(method,'    :goto_4\n',f'''    :goto_4
    invoke-static {{p1, v0}}, {H}->query({S}Ljava/lang/String;)Ljava/lang/String;
    move-result-object v0
''')
s=s[:a]+method+s[z:]
a=s.index(f'.method synthetic lambda$16$com-dubaocheng-toolkit-Moments({S}')
z=s.index('.end method',a)
method=s[a:z]
method=once(method,'    .locals 3','    .locals 5')
method=once(method,'    :cond_3\n','    :cond_3\n    move-object v3, p5\n    move-object v4, v1\n')
method=once(method,f'    invoke-direct {{p0, p1}}, {M}->paintRows({S})V',f'''    invoke-static {{p0, p1, v3, v4}}, {H}->accepted({M}{S}{CURSOR}{J})V
    invoke-direct {{p0, p1}}, {M}->paintRows({S})V''')
s=s[:a]+method+s[z:]
a=s.index(f'.method private save({S})V')
z=s.index('.end method',a)
method=s[a:z]
mark=f'    iget-object v1, p1, {S}->items:{J}'
method=once(method,mark,mark+f'''
    invoke-static {{p1, v1}}, {H}->persisted({S}{J}){J}
    move-result-object v1
''')
s=s[:a]+method+s[z:]
a=s.index(f'.method synthetic lambda$5$com-dubaocheng-toolkit-Moments({C}{S})V')
z=s.index('.end method',a)
method=s[a:z]
method=once(method,'    move-result-object p1\n',f'''    move-result-object v0
    invoke-static {{p2, p1, v0}}, {H}->validateCache({S}{C}{J}){J}
    move-result-object p1
''')
s=s[:a]+method+s[z:]
a=s.index(f'.method synthetic lambda$6$com-dubaocheng-toolkit-Moments({S}{J})V')
z=s.index('.end method',a)
method=s[a:z]
mark=f'    iput-object p2, p1, {S}->items:{J}'
method=once(method,mark,f'''    invoke-static {{p0, p1, p2}}, {H}->cacheReady({M}{S}{J}){J}
    move-result-object p2
'''+mark)
s=s[:a]+method+s[z:]
s+=f'''
.method final progressStore({S})V
    .locals 0
    invoke-direct {{p0, p1}}, {M}->save({S})V
    return-void
.end method
'''
p.write_text(s)
p=root/'smali/com/dubaocheng/toolkit/MomentCache.smali'
s=p.read_text()
s+=f'''
.method final progressStamp(Ljava/lang/String;)J
    .locals 2
    invoke-direct {{p0, p1}}, {C}->file(Ljava/lang/String;)Ljava/io/File;
    move-result-object v0
    if-eqz v0, :no_stamp
    invoke-virtual {{v0}}, Ljava/io/File;->lastModified()J
    move-result-wide v0
    return-wide v0
    :no_stamp
    const-wide/16 v0, 0x0
    return-wide v0
.end method
'''
p.write_text(s)
p=root/'smali/com/dubaocheng/toolkit/Moments.smali'
s=p.read_text()
a=s.index(f'.method static synthetic lambda$26({C}')
z=s.index('.end method',a)
method=s[a:z]
mark=f'    invoke-static {{v1, p1}}, {C}->replace({J}Lorg/json/JSONObject;){J}'
method=once(method,mark,f'''    invoke-static {{v2, p1}}, {H}->carryStamp(Lorg/json/JSONObject;Lorg/json/JSONObject;)Lorg/json/JSONObject;
    move-result-object p1
'''+mark)
p.write_text(s[:a]+method+s[z:])
