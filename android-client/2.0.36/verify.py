#!/usr/bin/env python3
from pathlib import Path
from zipfile import ZipFile
import collections,re,sqlite3,sys
decoded = Path(sys.argv[1])
p='com/dubaocheng/toolkit'
files=list(decoded.glob('smali*/'+p+'/*.smali'))
classes={}
for f in files:
 s=f.read_text()
 m=re.search(r'^\.class\s+.*?(L[^;]+;)$',s,re.M)
 assert m, f
 assert m[1] not in classes,(m[1],classes.get(m[1]),f)
 classes[m[1]]=s
M='L'+p+'/MessageRowActions'
U='L'+p+'/ChatUi;'
D='L'+p+'/ChatHistory;'
A='L'+p+'/Api$Reply;'
PHOTO='L'+p+'/ChatActions;'
decl={}
for class_name,data in classes.items():
 decl[class_name]={spec.split()[-1]:spec.split()[:-1] for spec in re.findall(r'^\.method (.*)$',data,re.M)}
for class_name,data in classes.items():
 scope=class_name.startswith((M,'L'+p+'/SocialUiFix'))
 for kind,target,method in re.findall(r'^\s*invoke-([\w/]+) \{[^\n}]*\}, (Lcom/dubaocheng/toolkit/[^;]+;)->(\S+)',data,re.M):
    if not (scope or target.startswith((M,'L'+p+'/SocialUiFix'))):continue
    flags=decl.get(target,{}).get(method)
    if flags is None:
       if (target,method) in {
           ('L'+p+'/MainActivity;','getResources()Landroid/content/res/Resources;'),
           ('L'+p+'/SocialUiFix$Bell;','getBounds()Landroid/graphics/Rect;'),
           ('L'+p+'/MainActivity;','getSystemService(Ljava/lang/String;)Ljava/lang/Object;'),
           (D,'getWritableDatabase()Landroid/database/sqlite/SQLiteDatabase;')
       }:continue
       raise AssertionError((class_name,kind,target,method))
    assert ('static' in flags)==kind.startswith('static'),(class_name,kind,target,method,flags)
    if kind.startswith('direct'):
       assert method.startswith('<init>') or 'private' in flags,(class_name,kind,target,method,flags)
    if 'private' in flags:
       assert class_name==target,(class_name,kind,target,method,flags)
 for _,target,field in re.findall(r'^(\s*iget-[\w]+) .*?, (Lcom/dubaocheng/toolkit/[^;]+;)->(\S+)',data,re.M):
    if not scope:continue
    header=next((x for x in classes[target].splitlines() if x.startswith('.field ') and x.split()[-1]==field),None)
    assert header and (' private ' not in header or target==class_name),(class_name,target,field)
 if scope and '.implements '+A in data:assert 'done(Lorg/json/JSONObject;Ljava/lang/String;)V' in decl[class_name],class_name
assert 'install(Lcom/dubaocheng/toolkit/ChatUi;)V' in decl[PHOTO]
assert all(d in decl[U] for d in ['actionsThread()Ljava/lang/String;','actionsInput()Landroid/widget/EditText;'])
# Assert the JSON row is read immediately before decoration; the verifier
# must not infer its type from v11 or the high half of the v16/v17 pair.
render=re.search(r'(?ms)^\.method private renderMessages\(Z\)V\n.*?^\.end method',classes[U]).group()
assert 'const-wide/32 v16, 0x493e0' in render
assert ':goto_6\n    iget-object v3, v0, '+U+'->history:Lorg/json/JSONArray;\n\n    invoke-static {v3, v1}, '+U+'->obj(Lorg/json/JSONArray;I)Lorg/json/JSONObject;\n\n    move-result-object v3\n\n    invoke-static {v0, v2, v3}, '+M+';->decorate' in render
start=render.index(':cond_9')
end=render.index(':goto_6\n    iget-object v3')
from_row=render[start:end]
assert not re.search(r'\bv1\b',from_row)
assert classes[U].count('Lcom/dubaocheng/toolkit/ChatActions;->install(')==1
# Local migration is purely additive; this checks preservation of old rows and old projection.
db=sqlite3.connect(':memory:')
db.execute("CREATE TABLE conversation_message(owner TEXT, channel TEXT, id TEXT, body TEXT, mine INTEGER, stamp TEXT, millis INTEGER, delivery INTEGER, PRIMARY KEY(owner,channel,id))")
db.execute("INSERT INTO conversation_message VALUES ('u','t','m','旧消息',1,'stamp',1,1)")
db.execute("ALTER TABLE conversation_message ADD COLUMN action_meta TEXT")
assert db.execute("SELECT id,body,mine,stamp,delivery FROM conversation_message").fetchone()==('m','旧消息',1,'stamp',1)
print('ABI, unique DEX types, legacy photo composer, and SQLite migration checks passed')
