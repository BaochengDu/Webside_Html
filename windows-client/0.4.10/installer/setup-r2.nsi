Unicode true
RequestExecutionLevel user
!include "MUI2.nsh"
!include "nsDialogs.nsh"
!include "LogicLib.nsh"
!include "x64.nsh"
!define PRODUCT "潼Chat"
!define VERSION "0.4.10"
!define REGKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\TongChatNative"
Name "${PRODUCT} 安装程序"
OutFile "TongChat-Setup-x64-0.4.10.exe"
InstallDir "$LOCALAPPDATA\Programs\TongChat"
SetCompressor zlib
ShowInstDetails show
Icon "TongChat.ico"
UninstallIcon "TongChat.ico"
!define MUI_ICON "TongChat.ico"
!define MUI_UNICON "TongChat.ico"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "Header.bmp"
!define MUI_HEADERIMAGE_RIGHT
Page custom SetupPage SetupLeave
!define MUI_PAGE_HEADER_TEXT "正在安装"
!define MUI_PAGE_HEADER_SUBTEXT "正在安装潼Chat，并保留已有聊天记录。"
!insertmacro MUI_PAGE_INSTFILES
Page custom FinishPage FinishLeave
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "SimpChinese"
VIProductVersion "0.4.10.0"
VIAddVersionKey /LANG=${LANG_SIMPCHINESE} "ProductName" "潼Chat"
VIAddVersionKey /LANG=${LANG_SIMPCHINESE} "FileDescription" "潼Chat Windows x64 安装程序"
VIAddVersionKey /LANG=${LANG_SIMPCHINESE} "FileVersion" "0.4.10.0"
VIAddVersionKey /LANG=${LANG_SIMPCHINESE} "ProductVersion" "0.4.10"
VIAddVersionKey /LANG=${LANG_SIMPCHINESE} "LegalCopyright" "潼Chat"
Var oldInstall
Var savedData
Var chosenData
Var dialog
Var pText
Var dText
Var startupBox
Var desktopBox
Var launchBox
Var useStartup
Var useDesktop
Function .onInit
  SetShellVarContext current
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONEXCLAMATION "此安装包需要 64 位 Windows。"
    Abort
  ${EndIf}
  Call EnsureClosed
  ReadRegStr $oldInstall HKCU "${REGKEY}" "InstallLocation"
  ${If} $oldInstall != ""
    StrCpy $INSTDIR "$oldInstall"
  ${EndIf}
  ReadRegDWORD $useStartup HKCU "${REGKEY}" "StartAtLogin"
  ${If} $useStartup != 1
    StrCpy $useStartup ${BST_UNCHECKED}
  ${EndIf}
  ReadRegDWORD $useDesktop HKCU "${REGKEY}" "DesktopShortcut"
  ${If} ${Errors}
    StrCpy $useDesktop ${BST_CHECKED}
  ${EndIf}
  InitPluginsDir
  SetOutPath "$PLUGINSDIR\setup-runtime"
  File "payload\runtime\python.exe"
  File "payload\runtime\python313.dll"
  File "payload\runtime\python3.dll"
  File "payload\runtime\python313.zip"
  File "payload\runtime\vcruntime140.dll"
  File "payload\runtime\vcruntime140_1.dll"
  File "payload\runtime\_ctypes.pyd"
  File "payload\runtime\libffi-8.dll"
  File "payload\runtime\_hashlib.pyd"
  File "payload\runtime\libcrypto-3.dll"
  File "setup-python313._pth"
  Rename "$PLUGINSDIR\setup-runtime\setup-python313._pth" "$PLUGINSDIR\setup-runtime\python313._pth"
  File "install_check.py"
  File "payload\app\chat_data.py"
  nsExec::ExecToStack '"$PLUGINSDIR\setup-runtime\python.exe" "$PLUGINSDIR\setup-runtime\install_check.py" --prefill "$PLUGINSDIR\location.ini"'
  Pop $0
  Pop $1
  ReadINIStr $savedData "$PLUGINSDIR\location.ini" "Setup" "DataDirectory"
  ${If} $0 != 0
  ${OrIf} $savedData == ""
    StrCpy $savedData "$LOCALAPPDATA\TongChatNative"
  ${EndIf}
  StrCpy $chosenData "$savedData"
FunctionEnd
Function EnsureClosed
  FindWindow $0 "" "潼Chat"
  ${If} $0 != 0
    MessageBox MB_ICONEXCLAMATION "请先彻底退出潼Chat（托盘图标右键 → 彻底退出），再继续安装。"
    Abort
  ${EndIf}
FunctionEnd
Function SetupPage
  !insertmacro MUI_HEADER_TEXT "安装设置" "选择程序和聊天数据的保存位置。"
  nsDialogs::Create 1018
  Pop $dialog
  ${If} $dialog == error
    Abort
  ${EndIf}
  ${NSD_CreateLabel} 0 0 25% 129u "✦  潼Chat$\r$\n$\r$\n① 安装设置$\r$\n$\r$\n② 正在安装$\r$\n$\r$\n③ 完成"
  Pop $0
  SetCtlColors $0 342450 EDE3FC
  ${NSD_CreateLabel} 30% 0 69% 11u "程序安装目录"
  Pop $0
  ${NSD_CreateDirRequest} 30% 13u 51% 14u "$INSTDIR"
  Pop $pText
  ${NSD_CreateBrowseButton} 83% 12u 16% 16u "浏览..."
  Pop $0
  ${NSD_OnClick} $0 BrowseProgram
  ${NSD_CreateLabel} 30% 34u 69% 11u "聊天记录保存目录"
  Pop $0
  ${NSD_CreateDirRequest} 30% 47u 51% 14u "$chosenData"
  Pop $dText
  ${NSD_CreateBrowseButton} 83% 46u 16% 16u "浏览..."
  Pop $0
  ${NSD_OnClick} $0 BrowseData
  ${NSD_CreateLabel} 30% 66u 69% 19u "聊天记录与缓存独立保存。升级默认沿用旧目录；改目录时保留旧副本。"
  Pop $0
  SetCtlColors $0 534277 transparent
  ${NSD_CreateLabel} 30% 87u 69% 10u "启动与快捷方式"
  Pop $0
  ${NSD_CreateCheckbox} 30% 102u 69% 10u "开机登录 Windows 时自动启动潼Chat"
  Pop $startupBox
  ${NSD_SetState} $startupBox $useStartup
  ${NSD_CreateCheckbox} 30% 117u 69% 10u "创建桌面快捷方式"
  Pop $desktopBox
  ${NSD_SetState} $desktopBox $useDesktop
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${WM_SETTEXT} 0 "STR:开始安装"
  nsDialogs::Show
FunctionEnd
Function BrowseProgram
  Pop $2
  ${NSD_GetText} $pText $0
  nsDialogs::SelectFolderDialog "选择程序安装目录（建议用一个新的潼Chat文件夹）" "$0"
  Pop $0
  ${If} $0 != error
    ${NSD_SetText} $pText "$0"
  ${EndIf}
FunctionEnd
Function BrowseData
  Pop $2
  ${NSD_GetText} $dText $0
  nsDialogs::SelectFolderDialog "选择聊天数据保存目录" "$0"
  Pop $0
  ${If} $0 != error
    ${NSD_SetText} $dText "$0"
  ${EndIf}
FunctionEnd
Function SetupLeave
  Call EnsureClosed
  ${NSD_GetText} $pText $INSTDIR
  ${NSD_GetText} $dText $chosenData
  ${NSD_GetState} $startupBox $useStartup
  ${NSD_GetState} $desktopBox $useDesktop
  Call ValidateLocations
FunctionEnd
Function ValidateLocations
  nsExec::ExecToStack '"$PLUGINSDIR\setup-runtime\python.exe" "$PLUGINSDIR\setup-runtime\install_check.py" "$INSTDIR" "$chosenData" "$oldInstall"'
  Pop $0
  Pop $1
  ${If} $0 != 0
    MessageBox MB_ICONEXCLAMATION "请选择可用的安装与聊天数据目录。$\r$\n$1"
    Abort
  ${EndIf}
FunctionEnd
Section
  Call EnsureClosed
  Call ValidateLocations
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  ClearErrors
  File /r "payload\*"
  ${If} ${Errors}
    MessageBox MB_ICONSTOP "未能完整安装。已有聊天记录未被删除。请检查权限并重试。"
    SetErrorLevel 2
    Abort
  ${EndIf}
  nsExec::ExecToStack '"$INSTDIR\runtime\python.exe" "$INSTDIR\app\chat_data.py" --configure --data-dir "$chosenData" --install-dir "$INSTDIR"'
  Pop $0
  Pop $1
  ${If} $0 != 0
    MessageBox MB_ICONSTOP "聊天数据目录未切换，原聊天记录仍保留。请退出安装程序后换一个数据目录再试。$\r$\n$1"
    SetErrorLevel 3
    Abort
  ${EndIf}
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\潼Chat.lnk" "$INSTDIR\潼Chat.exe" "" "$INSTDIR\TongChat.ico"
  ${If} $useDesktop == ${BST_CHECKED}
    CreateShortcut "$DESKTOP\潼Chat.lnk" "$INSTDIR\潼Chat.exe" "" "$INSTDIR\TongChat.ico"
  ${Else}
    Delete "$DESKTOP\潼Chat.lnk"
  ${EndIf}
  ${If} $useStartup == ${BST_CHECKED}
    CreateShortcut "$SMSTARTUP\潼Chat.lnk" "$INSTDIR\潼Chat.exe" "" "$INSTDIR\TongChat.ico"
  ${Else}
    Delete "$SMSTARTUP\潼Chat.lnk"
  ${EndIf}
  WriteRegStr HKCU "${REGKEY}" "DisplayName" "潼Chat"
  WriteRegStr HKCU "${REGKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${REGKEY}" "Publisher" "潼Chat"
  WriteRegStr HKCU "${REGKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${REGKEY}" "DisplayIcon" "$INSTDIR\TongChat.ico"
  WriteRegStr HKCU "${REGKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${REGKEY}" "StartAtLogin" $useStartup
  WriteRegDWORD HKCU "${REGKEY}" "DesktopShortcut" $useDesktop
  WriteRegDWORD HKCU "${REGKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${REGKEY}" "NoRepair" 1
SectionEnd
Function FinishPage
  !insertmacro MUI_HEADER_TEXT "安装完成" "潼Chat 已安装到你的电脑。"
  nsDialogs::Create 1018
  Pop $dialog
  ${If} $dialog == error
    Abort
  ${EndIf}
  ${NSD_CreateLabel} 0 0 25% 129u "✦  潼Chat$\r$\n$\r$\n✓ 安装设置$\r$\n$\r$\n✓ 正在安装$\r$\n$\r$\n③ 完成"
  Pop $0
  SetCtlColors $0 342450 EDE3FC
  ${NSD_CreateLabel} 30% 22u 69% 22u "安装完成"
  Pop $0
  CreateFont $1 "Microsoft YaHei UI" 17 700
  SendMessage $0 ${WM_SETFONT} $1 1
  ${NSD_CreateCheckbox} 30% 59u 69% 14u "打开潼Chat.exe"
  Pop $launchBox
  ${NSD_SetState} $launchBox ${BST_CHECKED}
  ${NSD_CreateLabel} 30% 83u 68% 22u "勾选后，点击「完成」就会启动潼Chat。"
  Pop $0
  SetCtlColors $0 534277 transparent
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${WM_SETTEXT} 0 "STR:完成"
  GetDlgItem $0 $HWNDPARENT 2
  EnableWindow $0 0
  nsDialogs::Show
FunctionEnd
Function FinishLeave
  ${NSD_GetState} $launchBox $0
  ${If} $0 == ${BST_CHECKED}
    SetOutPath "$INSTDIR"
    Exec '"$INSTDIR\潼Chat.exe"'
  ${EndIf}
FunctionEnd
Section "Uninstall"
  SetShellVarContext current
  FindWindow $0 "" "潼Chat"
  ${If} $0 != 0
    MessageBox MB_ICONEXCLAMATION "请先彻底退出潼Chat，再卸载。"
    Abort
  ${EndIf}
  ReadRegStr $0 HKCU "${REGKEY}" "InstallLocation"
  ${If} $0 == "$INSTDIR"
    Delete "$SMPROGRAMS\潼Chat.lnk"
    Delete "$DESKTOP\潼Chat.lnk"
    Delete "$SMSTARTUP\潼Chat.lnk"
    DeleteRegKey HKCU "${REGKEY}"
  ${EndIf}
  Delete "$INSTDIR\TongChat.cmd"
  Delete "$INSTDIR\TongChat-Debug.cmd"
  Delete "$INSTDIR\TongChat.ico"
  Delete "$INSTDIR\使用说明.md"
  Delete "$INSTDIR\潼Chat.exe"
  RMDir /r "$INSTDIR\app"
  RMDir /r "$INSTDIR\runtime"
  RMDir /r "$INSTDIR\ThirdParty"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  ; No user data directory is touched by the uninstaller.
SectionEnd

