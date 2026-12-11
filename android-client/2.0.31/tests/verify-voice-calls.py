#!/usr/bin/env python3
"""Check DEX disassembly, not just Java: ART requires the correct invoke opcode."""
from pathlib import Path
import re
import sys

base, fixed = map(Path, sys.argv[1:3])
chat = "smali/com/dubaocheng/toolkit/ChatUi.smali"
bad = re.compile(r"invoke-direct(?:/range)? \{[^}\n]+\}, Lcom/dubaocheng/toolkit/ChatUi;->(?:card|ink|muted|reloadHistory)\(")
before=(base/chat).read_text()
after=(fixed/chat).read_text()
assert len(bad.findall(before)) == 34
assert not bad.search(after)
for sig in ["muted()I","card()I","ink()I","reloadHistory(Z)V"]:
    assert "\n.method "+sig+"\n" in after
for source in fixed.glob("smali*/com/dubaocheng/toolkit/*.smali"):
    assert not bad.search(source.read_text()), source
assert (base/chat).with_name("MainActivity.smali").read_bytes()==(fixed/chat).with_name("MainActivity.smali").read_bytes()
voice=(fixed/chat).with_name("AvatarVoiceAndroid.smali").read_text()
assert r'"\u8f6c"' in voice and r'"\u8f6c\u6587\u5b57\uff0c\u663e\u793a\u6216\u9690\u85cf"' in voice
print("PASS: all 34 wrong invoke opcodes removed; startup activity unchanged; compact transcript label and accessibility text present")
