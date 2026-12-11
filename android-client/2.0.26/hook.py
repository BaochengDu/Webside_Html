from pathlib import Path
import sys
base=Path(sys.argv[1])
main=base/'smali/com/dubaocheng/toolkit/MainActivity.smali'
text=main.read_text()
begin=text.index('.method private about()V')
end=text.index('.end method',begin)
method=text[begin:end]
find='    .line 323\n    new-instance v9, Lcom/dubaocheng/toolkit/MainActivity$$ExternalSyntheticLambda19;'
assert method.count(find)==1
method=method.replace(find,'    invoke-static {p0, v1}, Lcom/dubaocheng/toolkit/NextAccountUi;->addComplaintResults(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;)V\n\n'+find)
text=text[:begin]+method+text[end:]
bad=r'\n\u90e8\u5206\u529f\u80fd\u9700\u8981\u4f7f\u7528\u6f7c\u5e01\u652f\u4ed8'
assert text.count(bad)==1
text=text.replace(bad,'')
assert '.method nextAbout()V' not in text
text+='''

.method nextAbout()V
    .locals 0
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/MainActivity;->about()V
    return-void
.end method
'''
main.write_text(text)
profile=base/'smali_classes4/com/dubaocheng/toolkit/ProfileMoments.smali'
text=profile.read_text()
start=text.index('    .line 115\n    iget-object v1, v0, Lcom/dubaocheng/toolkit/MainActivity;->api:')
end=text.index('    move-object/from16 v1, p1\n',start)
segment=text[start:end]
assert 'ProfileMoments$$ExternalSyntheticLambda3' in segment and '/api/social-profile?network=1&user=' in segment
text=text[:start]+'''    .line 115
    invoke-static {v0, v11, v12}, Lcom/dubaocheng/toolkit/NextAccountUi;->bindCounts(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/TextView;Landroid/widget/TextView;)V

'''+text[end:]
profile.write_text(text)
html=base/'assets/offline/video-subtitles.html'
text=html.read_text()
needle='<p>部分功能需要使用潼币支付。</p></section>\n<div class="layout">'
assert text.count(needle)==1
text=text.replace(needle,'''</section>
<aside aria-label="付费提示" style="display:flex;align-items:center;gap:8px;margin:22px 0 16px;padding:9px 13px;background:#ffeb9d;border:1px solid #c5a55c;border-radius:10px;font-size:.87rem;font-weight:720;color:#28213a"><span aria-hidden="true">★</span><span>部分功能需要使用潼币支付</span></aside>
<div class="layout">''')
html.write_text(text)
cfg=base/'apktool.yml'
text=cfg.read_text()
assert 'versionCode: 39' in text and 'versionName: 2.0.25' in text
cfg.write_text(text.replace('versionCode: 39','versionCode: 40').replace('versionName: 2.0.25','versionName: 2.0.26'))
