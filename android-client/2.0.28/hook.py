from pathlib import Path
import sys
base=Path(sys.argv[1])
profile=base/'smali_classes4/com/dubaocheng/toolkit/ProfileMoments.smali'
data=profile.read_text()
def hook(method_name, marker, injection):
    global data
    start=data.index('.method static '+method_name+'(')
    end=data.index('.end method',start)
    section=data[start:end]
    assert section.count(marker)==1, method_name
    data=data[:start]+section.replace(marker,marker+'\n\n'+injection)+data[end:]
hook('fillMe','    invoke-static {v0, v4}, Lcom/dubaocheng/toolkit/OwnMembership;->bind(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;)V',
     '    invoke-static {v0, v4}, Lcom/dubaocheng/toolkit/SiteOwnerBadge;->bindSelf(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;)V')
hook('attachPreview','    move-object/from16 v10, p1',
     '    if-nez p4, :site_owner_skip\n\n    move-object/from16 v3, p2\n\n    invoke-static {v0, v10, v3}, Lcom/dubaocheng/toolkit/SiteOwnerBadge;->bindVisitor(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;Ljava/lang/String;)V\n\n    :site_owner_skip')
profile.write_text(data)
info=base/'apktool.yml'
data=info.read_text()
assert 'versionCode: 41' in data and 'versionName: 2.0.27' in data
info.write_text(data.replace('versionCode: 41','versionCode: 42').replace('versionName: 2.0.27','versionName: 2.0.28'))
