from pathlib import Path
D=Path(__file__).parent
def replace(s, a, b):
    assert s.count(a)==1, a
    return s.replace(a,b,1)
p=D/'build/patch/smali/com/dubaocheng/toolkit/OfflineTools.smali'
s=p.read_text()
s=replace(s,'.method static constructor <clinit>()V\n    .locals 33','.method static constructor <clinit>()V\n    .locals 35')
s=replace(s,'    filled-new-array/range {v1 .. v32}, [Ljava/lang/String;', '''    const-string v33, "arcade/sudoku.js"
    const-string v34, "arcade/sudoku.css"
    filled-new-array/range {v1 .. v34}, [Ljava/lang/String;''')
start=s.index('.method private rankMessage(Ljava/lang/String;)V')
end=s.index('.end method',start)
part=s[start:end]
part=replace(part,'    .locals 9\n','''    .locals 9

    iget-object v0, p0, Lcom/dubaocheng/toolkit/OfflineTools;->host:Lcom/dubaocheng/toolkit/MainActivity;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/OfflineTools;->view:Landroid/webkit/WebView;
    iget-object v2, p0, Lcom/dubaocheng/toolkit/OfflineTools;->rankPort:Landroid/webkit/WebMessagePort;
    invoke-static {v0, v1, v2, p1}, Lcom/dubaocheng/toolkit/SudokuRankBridge;->intercept(Lcom/dubaocheng/toolkit/MainActivity;Landroid/webkit/WebView;Landroid/webkit/WebMessagePort;Ljava/lang/String;)Z
    move-result v0
    if-eqz v0, :orig_rank_message
    return-void
    :orig_rank_message
''')
part=replace(part,'    if-nez v6, :cond_2\n\n    goto/16 :goto_1','''    if-nez v6, :cond_2

    const-string v6, "sudoku"
    invoke-virtual {v6, v2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v6
    if-eqz v6, :cond_b

    const-string v6, "board"
    invoke-virtual {v6, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v6
    if-eqz v6, :cond_b''')
p.write_text(s[:start]+part+s[end:])
