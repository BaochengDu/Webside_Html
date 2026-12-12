Unicode true
RequestExecutionLevel user
SilentInstall silent
AutoCloseWindow true
Name "潼Chat"
OutFile "payload/潼Chat.exe"
Icon "TongChat.ico"
VIProductVersion "0.4.14.0"
VIAddVersionKey "ProductName" "潼Chat"
VIAddVersionKey "FileDescription" "潼Chat Windows"
VIAddVersionKey "FileVersion" "0.4.14.0"
Section
  ClearErrors
  SetOutPath "$EXEDIR"
  Exec '"$EXEDIR\runtime\pythonw.exe" "$EXEDIR\app\launch.py"'
  IfErrors 0 done
  MessageBox MB_ICONSTOP "潼Chat 启动失败。请使用官网安装包重新安装。"
  done:
SectionEnd
