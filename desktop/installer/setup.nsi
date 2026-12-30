; Packaging only. The installed application is the original native Love EXE.
Unicode true
RequestExecutionLevel user
SetCompressor /SOLID zlib
!include "LogicLib.nsh"
!include "x64.nsh"
!include "WinVer.nsh"
!ifndef DIST
  !error "Pass -DDIST=<absolute path containing LovelyClipboard.exe>"
!endif
!define PRODUCT "LovelyClipboard"
!define RUN "Software\Microsoft\Windows\CurrentVersion\Run"
!define REMOVE "Software\Microsoft\Windows\CurrentVersion\Uninstall\LovelyClipboard"
Name "LovelyClipboard"
OutFile "${DIST}/LovelyClipboard-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\LovelyClipboard"
ShowInstDetails nevershow
AutoCloseWindow true
VIProductVersion 1.1.0.8
VIAddVersionKey /LANG=1033 "ProductName" "LovelyClipboard"
VIAddVersionKey /LANG=1033 "ProductVersion" "1.1"
VIAddVersionKey /LANG=1033 "FileVersion" "1.1.0.8"
VIAddVersionKey /LANG=1033 "FileDescription" "LovelyClipboard per-user setup"
VIAddVersionKey /LANG=1033 "LegalCopyright" "LovelyClipboard contributors"
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles
!macro CheckClosed
  System::Call 'kernel32::OpenMutexW(i 0x100000, i 0, w "Local\LovelyClipboard") p.r0'
  ${If} $0 != 0
    System::Call 'kernel32::CloseHandle(p r0)'
    MessageBox MB_ICONEXCLAMATION|MB_OK "Quit LovelyClipboard from its tray menu first, then try again." /SD IDOK
    SetErrorLevel 10
    Abort
  ${EndIf}
!macroend
Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_ICONSTOP|MB_OK "LovelyClipboard requires a Windows 10 or 11 computer that runs x64 applications." /SD IDOK
    SetErrorLevel 11
    Abort
  ${EndIf}
  SetRegView 64
  SetShellVarContext current
  !insertmacro CheckClosed
FunctionEnd
Function un.onInit
  SetRegView 64
  SetShellVarContext current
  !insertmacro CheckClosed
FunctionEnd
Section
  InitPluginsDir
  SetOutPath "$PLUGINSDIR"
  File "/oname=LovelyClipboard.exe" "${DIST}/LovelyClipboard.exe"
  ClearErrors
  ExecWait '"$PLUGINSDIR\LovelyClipboard.exe" --test' $0
  ${If} ${Errors}
  ${OrIf} $0 != 0
    MessageBox MB_ICONSTOP|MB_OK "Windows could not start LovelyClipboard. Check the Windows error message and include code $0 in your report. Setup has not changed your installation." /SD IDOK
    SetErrorLevel 12
    Abort
  ${EndIf}
  SetOutPath "$INSTDIR"
  ClearErrors
  CopyFiles /SILENT "$PLUGINSDIR\LovelyClipboard.exe" "$INSTDIR\LovelyClipboard.exe"
  ${If} ${Errors}
    MessageBox MB_ICONSTOP|MB_OK "Could not install the application. Close any running copy and check folder permissions." /SD IDOK
    SetErrorLevel 13
    Abort
  ${EndIf}
  File "../../LICENSE"
  File "../../Maccy-LICENSE"
  File "../../THIRD-PARTY-NOTICES.md"
  File "../../UNICODE-LICENSE.txt"
  File "NSIS-LICENSE.txt"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\LovelyClipboard.lnk" "$INSTDIR\LovelyClipboard.exe"
  WriteRegStr HKCU "${REMOVE}" "DisplayName" "LovelyClipboard"
  WriteRegStr HKCU "${REMOVE}" "DisplayVersion" "1.1 Preview 5"
  WriteRegStr HKCU "${REMOVE}" "DisplayIcon" "$INSTDIR\LovelyClipboard.exe"
  WriteRegStr HKCU "${REMOVE}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${REMOVE}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${REMOVE}" "NoModify" 1
  WriteRegDWORD HKCU "${REMOVE}" "NoRepair" 1
  ; Preserve the user's opt-out, including upgrades from a portable copy.
  StrCpy $1 "login"
  IfFileExists "$LOCALAPPDATA\LovelyClipboard\options" 0 register
  FileOpen $0 "$LOCALAPPDATA\LovelyClipboard\options" r
  IfErrors finish
  FileRead $0 $1 6
  FileClose $0
  StrCmp $1 "manual" finish
  register:
    WriteRegStr HKCU "${RUN}" "LovelyClipboard" '"$INSTDIR\LovelyClipboard.exe" --login'
  finish:
  IfSilent done
  Exec '"$INSTDIR\LovelyClipboard.exe"'
  done:
SectionEnd

Section "Uninstall"
  ReadRegStr $0 HKCU "${RUN}" "LovelyClipboard"
  StrCmp $0 '"$INSTDIR\LovelyClipboard.exe" --login' 0 +2
  DeleteRegValue HKCU "${RUN}" "LovelyClipboard"
  DeleteRegKey HKCU "${REMOVE}"
  Delete "$SMPROGRAMS\LovelyClipboard.lnk"
  Delete "$INSTDIR\LovelyClipboard.exe"
  Delete "$INSTDIR\LICENSE"
  Delete "$INSTDIR\Maccy-LICENSE"
  Delete "$INSTDIR\THIRD-PARTY-NOTICES.md"
  Delete "$INSTDIR\UNICODE-LICENSE.txt"
  Delete "$INSTDIR\NSIS-LICENSE.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  ; The separate history directory belongs to the user.
SectionEnd
