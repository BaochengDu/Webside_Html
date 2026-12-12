#!/usr/bin/env python3
"""Patch the exact 2.0.31 DEX using access-preserving ChatUi bridges."""
import pathlib,sys,re,shutil
root=pathlib.Path(sys.argv[1])
helpers=pathlib.Path(sys.argv[2])
P='com/dubaocheng/toolkit/'
main=root/'smali'/P
extra=root/'smali_classes6'/P
A='L'+P+'MessageRowActions;'
U='L'+P+'ChatUi;'
H='L'+P+'ChatHistory;'
J='Lorg/json/JSONObject;'
S='Ljava/lang/String;'
B='Landroid/database/sqlite/SQLiteDatabase;'
def replace(s,o,n):
 if s.count(o)!=1: raise ValueError((o,s.count(o)))
 return s.replace(o,n,1)
def method(s,prefix,fn):
 pattern=r'(?ms)^\.method [^\n]*?'+re.escape(prefix)+r'[^\n]*\n.*?^\.end method'
 found=list(re.finditer(pattern,s))
 if len(found)!=1:raise ValueError((prefix,len(found)))
 m=found[0];return s[:m.start()]+fn(m.group())+s[m.end():]
def before(s,needle,code):
 return replace(s,needle,code+'\n\n'+needle)
def after(s,needle,code):
 return replace(s,needle,needle+'\n\n'+code)
def first(s,body):
 m=re.search(r'(?m)^    \.locals \d+',s)
 return s[:m.end()]+'\n\n'+body+s[m.end():]
p=main/'ChatUi.smali';u=p.read_text()
for field,name,sig in [
 ('activeName','actionsName',S),('activeThread','actionsThread',S),('history','actionsHistory','Lorg/json/JSONArray;'),
 ('input','actionsInput','Landroid/widget/EditText;'),('detailRoot','actionsRoot','Landroid/view/View;'),
 ('paused','actionsPaused','Z'), ('log','actionsLog','Landroid/widget/ScrollView;')]:
 assert u.count(f'.field private {field}:{sig}')==1
 op='iget-boolean' if sig=='Z' else 'iget-object'
 ret='return' if sig=='Z' else 'return-object'
 u+=f'\n.method final {name}(){sig}\n    .locals 1\n    {op} v0, p0, {U}->{field}:{sig}\n    {ret} v0\n.end method\n'
u+=f'\n.method final actionsRefreshVisible()V\n    .locals 1\n    const/4 v0, 0x0\n    invoke-direct {{p0,v0}}, {U}->renderMessages(Z)V\n    return-void\n.end method\n'
for m in ('beginDetail(', 'signedOutRetainingHistory('):
 u=method(u,m,lambda s:first(s,f'    invoke-static {{p0}}, {A}->clear({U})V'))
u=method(u,'resume(',lambda s:first(s,f'    invoke-static {{p0}}, {A}->front({U})V'))
def render(s):
 # ART tracks both halves of wide pairs. v11 is reused for text sizing,
 # and the seemingly unused v17 is overwritten by the wide v16 constant.
 # Reload this row by the still-live loop index instead of keeping it in
 # a scratch register across control-flow branches.
 s=first(s,f'    invoke-static/range {{p0 .. p0}}, {A}->front({U})V')
 label='    :goto_6\n    iget-object v3, v0, '+U+'->messages:Landroid/widget/LinearLayout;'
 row=(
  f'    iget-object v3, v0, {U}->history:Lorg/json/JSONArray;\n\n'
  f'    invoke-static {{v3, v1}}, {U}->obj(Lorg/json/JSONArray;I){J}\n\n'
  '    move-result-object v3\n\n'
  f'    invoke-static {{v0, v2, v3}}, {A}->decorate({U}Landroid/widget/LinearLayout;{J})V\n\n'
 )
 return replace(s,label,'    :goto_6\n'+row+label.split('\n',1)[1])
u=method(u,'renderMessages(',render)
u=method(u,'submitAi(',lambda s:before(s,'    .line 830', f'    invoke-static {{v9,v7,v10}}, {A}->aiOutgoing({U}{J}{J})V'))
u=method(u,'submit()V',lambda s:before(s,'    new-instance v8, L'+P+'ChatUi$$ExternalSyntheticLambda34;',f'    invoke-static {{p0,v7}}, {A}->prepareFallback({U}{J})V'))
u=method(u,'syncNext()',lambda s:before(s,'    const-string v8, "body"\n\n    invoke-virtual {v0, v8}',f'    move-object/from16 v14, v0').replace('    new-instance v9, L'+P+'ChatUi$$ExternalSyntheticLambda15;',f'    invoke-static {{v17,v8}}, {A}->copyReply({J}{J})V\n\n    new-instance v9, L'+P+'ChatUi$$ExternalSyntheticLambda15;').replace('    move-object/from16 v14, v0','    move-object/from16 v17, v0').replace(f'    invoke-static {{v17,v8}}, {A}->copyReply({J}{J})V',f'    move-object/from16 v0, v17\n\n    invoke-static {{v0,v8}}, {A}->copyReply({J}{J})V').replace('    .locals 17','    .locals 18'))
u=method(u,'lambda$49$com-dubaocheng-toolkit-ChatUi(',lambda s:after(s,'    invoke-virtual/range {v4 .. v9}, '+H+'->ingest('+S+S+'Lorg/json/JSONArray;ZZ)V',f'    move-object/from16 v3, p7\n\n    invoke-static {{v4,v5,v6,v3}}, {A}->stored({H}{S}{S}{J})V\n\n    invoke-static {{v0,v3}}, {A}->reconcile({U}{J})V'))
p.write_text(u)

p=main/'ChatHistory.smali';h=p.read_text().replace('"id,body,mine,stamp,delivery"','"id,body,mine,stamp,delivery,action_meta"')
assert '.method public onOpen(' not in h
h+=f'\n.method public onOpen({B})V\n    .locals 0\n    invoke-super {{p0,p1}}, Landroid/database/sqlite/SQLiteOpenHelper;->onOpen({B})V\n    invoke-static {{p1}}, {A}->schema({B})V\n    return-void\n.end method\n'
def row(s):
 a='    move-result-object p0\n\n    invoke-virtual {v1, v2, p0}, '+J+'->put('+S+'Ljava/lang/Object;)'+J
 return replace(s,a,'    move-result-object v4\n\n    invoke-virtual {v1, v2, v4}, '+J+'->put('+S+'Ljava/lang/Object;)'+J+'\n\n    invoke-static {v0,p0}, '+A+'->fromCursor('+J+'Landroid/database/Cursor;)V')
h=method(h,'row(',row)
def ingest(s):
 s=replace(s,'    invoke-virtual {v13, v6}, '+J+'->optString('+S+')'+S,f'    invoke-static {{v13}}, {A}->storageBody({J}){S}')
 ins='    move-result-wide v13\n\n    const-wide/16 v15, 0x0'
 s=before(s,'    const/4 v13, 0x4\n\n    .line 52','    move-object/from16 v16, v13')
 # v13 may have been reused for upload's character limit; use the original JSON again by index.
 s=s.replace('    move-object/from16 v16, v13\n\n','')
 return replace(s,ins,'    move-result-wide v13\n\n    invoke-virtual/range {p3 .. p3}, '+ 'Lorg/json/JSONArray;->length()I\n\n    move-object/from16 v15, p3\n\n    invoke-virtual {v15,v12}, Lorg/json/JSONArray;->optJSONObject(I)'+J+'\n\n    move-result-object v15\n\n    invoke-static {v8,v0,v1,v15}, '+A+'->merge('+B+S+S+J+')V\n\n    const-wide/16 v15, 0x0').replace('    invoke-virtual/range {p3 .. p3}, Lorg/json/JSONArray;->length()I\n\n    move-object/from16 v15, p3','    move-object/from16 v15, p3')
h=method(h,'ingest(',ingest)
h=method(h,'nextUpload(',lambda s:replace(s,'    filled-new-array/range {v3 .. v8}, [Ljava/lang/String;','    const-string v9, "action_meta"\n\n    filled-new-array/range {v3 .. v9}, [Ljava/lang/String;'))
p.write_text(h)

p=extra/'ChatNext.smali';n=p.read_text()
n=method(n,'submit(',lambda s:before(before(s,'    .line 80',f'    invoke-static {{p0,v1}}, {A}->prepareOutgoing({U}{J})V'),'    const-string v0, ""\n\n    invoke-virtual {v4, v0}, Landroid/widget/EditText;->setText(Ljava/lang/CharSequence;)V',f'    invoke-static {{p0}}, {A}->clear({U})V'))
n=method(n,'send(',lambda s:before(s,'    new-instance v11, L'+P+'ChatNext$$ExternalSyntheticLambda1;',f'    invoke-static {{v8,v10}}, {A}->copyReply({J}{J})V'))
n=method(n,'lambda$1(',lambda s:before(s,'    invoke-virtual {v3, v1}, Lorg/json/JSONArray;->put(Ljava/lang/Object;)Lorg/json/JSONArray;',f'    move-object/from16 v2, p7\n\n    invoke-static {{v2,v1}}, {A}->acceptedHuman({J}{J})V\n\n    const-string v2, "disk"\n\n    invoke-static {{v8, v2}}, L'+P+'ChatNext;->read('+U+S+')Ljava/lang/Object;\n\n    move-result-object v2\n\n    check-cast v2, '+H))
p.write_text(n)
for f in helpers.glob('MessageRowActions*.smali'): shutil.copyfile(f,main/f.name)
