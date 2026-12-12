from pathlib import Path
import sys
p=Path(sys.argv[1])/'smali/com/dubaocheng/toolkit/ChatUi.smali'
s=p.read_text()
def patch_method(signature,func):
 global s
 a=s.index('.method private '+signature); b=s.index('.end method',a)
 s=s[:a]+func(s[a:b])+s[b:]
def once(s,a,b):
 assert s.count(a)==1,(a,s.count(a))
 return s.replace(a,b)
def item(s):
 a='''    invoke-direct {p0, p4, p3, v1, v2}, Lcom/dubaocheng/toolkit/ChatUi;->text(Ljava/lang/String;IIZ)Landroid/widget/TextView;

    move-result-object p3
'''
 return once(s,a,a+'''
    iget-object v1, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-static {p3, v1, p4}, Lcom/dubaocheng/toolkit/TravelNative;->chatPreview(Landroid/widget/TextView;Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;)V
''')
def messages(s):
 s=once(s,'''
    iget-object v8, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-static {v7, v8, v11}, Lcom/dubaocheng/toolkit/TravelNative;->prepareChat(Landroid/widget/TextView;Lcom/dubaocheng/toolkit/MainActivity;Lorg/json/JSONObject;)V
''','')
 a='    invoke-virtual {v7, v3}, Landroid/widget/TextView;->setBackground(Landroid/graphics/drawable/Drawable;)V\n'
 return once(s,a,a+'''
    iget-object v8, v0, Lcom/dubaocheng/toolkit/ChatUi;->history:Lorg/json/JSONArray;

    invoke-static {v8, v1}, Lcom/dubaocheng/toolkit/ChatUi;->obj(Lorg/json/JSONArray;I)Lorg/json/JSONObject;

    move-result-object v11

    iget-object v8, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-static {v7, v8, v11}, Lcom/dubaocheng/toolkit/TravelNative;->chatCard(Landroid/widget/TextView;Lcom/dubaocheng/toolkit/MainActivity;Lorg/json/JSONObject;)Landroid/view/View;

    move-result-object v7
''')
patch_method('item(',item);patch_method('renderMessages(Z)V',messages)
p.write_text(s)
