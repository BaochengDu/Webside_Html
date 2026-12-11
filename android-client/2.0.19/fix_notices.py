"""Patch the notification verifier error in the decoded official 2.0.18 APK."""
import re
from hashlib import file_digest
from pathlib import Path

ROOT = Path(__file__).resolve().parent
with (ROOT/'base.apk').open('rb') as apk:
    assert file_digest(apk, 'sha256').hexdigest() == 'eb8ad1418f297528da3317b70c63ca909bd200dd81c5298e364a0b7f34e83d83'
p = ROOT/'decoded/smali/com/dubaocheng/toolkit/AppNotices.smali'
s = p.read_text()
old = """    move-object/from16 v7, p0

    invoke-static {v12, v7, v15}, Lcom/dubaocheng/toolkit/ChatNext;->noticeMuted(Landroid/content/Context;Ljava/lang/String;Lorg/json/JSONObject;)Z

    move-result v7"""
new = """    invoke-virtual/range {p1 .. p1}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object v7

    move-object/from16 v9, p8

    invoke-static {v9, v7, v15}, Lcom/dubaocheng/toolkit/ChatNext;->noticeMuted(Landroid/content/Context;Ljava/lang/String;Lorg/json/JSONObject;)Z

    move-result v7

    const/4 v9, 0x0"""
def patch(m):
    assert m[0].count(old) == 1
    assert 'JLjava/lang/String;Ljava/lang/String;Landroid/content/Context;' in m[0].splitlines()[0]
    assert 'move-object/from16 v12, p7' in m[0]
    return m[0].replace(old,new)
out, count = re.subn(r'^\.method static synthetic lambda\$4\(.*?^\.end method$', patch, s, flags=re.M | re.S)
assert count == 1
p.write_text(out)
