Unicode true
RequestExecutionLevel user
Name "潼Chat"
OutFile "payload\潼Chat.exe"
Icon "TongChat.ico"
SilentInstall silent
ShowInstDetails nevershow
AutoCloseWindow true
VIProductVersion "0.4.8.0"
VIAddVersionKey "ProductName" "潼Chat"
VIAddVersionKey "FileDescription" "潼Chat Windows 启动程序"
VIAddVersionKey "FileVersion" "0.4.8"
VIAddVersionKey "LegalCopyright" "潼Chat"
Section
  IfFileExists "$EXEDIR\runtime\pythonw.exe" 0 missing
  IfFileExists "$EXEDIR\app\launch.py" 0 missing
  SetOutPath "$EXEDIR"
  Exec '"$EXEDIR\runtime\pythonw.exe" "$EXEDIR\app\launch.py"'
  Quit
 missing:
  MessageBox MB_ICONEXCLAMATION "没有找到潼Chat 程序文件。请从官网重新安装。"
SectionEnd

