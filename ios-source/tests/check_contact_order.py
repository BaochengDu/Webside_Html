#!/usr/bin/env python3
# Run on macOS with DEVELOPER_DIR pointing to Xcode.
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
root = Path(__file__).resolve().parents[1]
source = (root / "TongChat/TongChat.swift").read_text()
contact = source[source.index("struct Contact:"):source.index("struct Contacts:")]
order = source[source.index("enum ContactDirectoryOrder {"):source.index("struct ContactsView: View {")]
test = 'let examples = [Contact(username:"z",nickname:"张三",thread_id:"1"),Contact(username:"b",nickname:"Bowen",thread_id:"2"),Contact(username:"a",nickname:"阿狸",thread_id:"3"),Contact(username:"n",nickname:"南小鸟",thread_id:"4"),Contact(username:"x",nickname:"123",thread_id:"5"),Contact(username:"e",nickname:"Éric",thread_id:"6")]\nlet groups=Dictionary(grouping:examples.sorted(by:ContactDirectoryOrder.precedes)){ContactDirectoryOrder.section($0.nickname)}\nassert(groups["A"]?.first?.nickname=="阿狸")\nassert(groups["B"]?.first?.nickname=="Bowen")\nassert(groups["N"]?.first?.nickname=="南小鸟")\nassert(groups["Z"]?.first?.nickname=="张三")\nassert(groups["E"]?.first?.nickname=="Éric")\nassert(groups["#"]?.first?.nickname=="123")\nassert(ContactDirectoryOrder.matches(nickname:"南小鸟",username:"kotori",query:"nanxiaoniao"))\nassert(ContactDirectoryOrder.matches(nickname:"南小鸟",username:"kotori",query:"KOTORI"))\nassert(ContactDirectoryOrder.matches(nickname:"AI 小助手",username:"AI helper",query:"助手"))\nassert(!ContactDirectoryOrder.matches(nickname:"AI Bowen 分身",username:"Bowen",query:"南"))\nprint("通讯录排序、分组、拼音匹配、AI 过滤测试通过")\n'
with TemporaryDirectory() as d:
    f = Path(d) / "contact-order.swift"
    f.write_text("import Foundation\n" + contact + order + test)
    subprocess.run(["xcrun", "swift", str(f)], check=True)
