from pathlib import Path
import sys
base=Path(sys.argv[1])
profile=base/'smali_classes4/com/dubaocheng/toolkit/ProfileMoments.smali'
data=profile.read_text()
start=data.index('.method static fillMe(')
end=data.index('.end method',start)
method=data[start:end]
needle='    invoke-virtual {v4, v12, v14}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V\n\n    .line 92'
assert method.count(needle)==1
method=method.replace(needle,needle.replace('\n\n    .line 92','\n\n    invoke-static {v0, v4}, Lcom/dubaocheng/toolkit/OwnMembership;->bind(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;)V\n\n    .line 92'))
profile.write_text(data[:start]+method+data[end:])
info=base/'apktool.yml'
data=info.read_text()
assert 'versionCode: 40' in data and 'versionName: 2.0.26' in data
info.write_text(data.replace('versionCode: 40','versionCode: 41').replace('versionName: 2.0.26','versionName: 2.0.27'))
