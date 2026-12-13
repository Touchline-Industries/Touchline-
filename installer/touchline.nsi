Unicode true
!include "MUI2.nsh"
; Keep in step with the VERSION file (checked by tools/ci/check_version.py).
!define VERSION "0.20.4.7"
Name "Touchline"
OutFile "..\\build\\Touchline-Setup-${VERSION}.exe"
InstallDir "$LOCALAPPDATA\\Programs\\Touchline"
RequestExecutionLevel user
SetCompressor /SOLID lzma
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\\Touchline.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!define KEY "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\Touchline"
Section
  SetOutPath "$INSTDIR"
  File "..\\build\\Touchline.exe"
  WriteUninstaller "$INSTDIR\\Uninstall.exe"
  CreateShortcut "$DESKTOP\\Touchline.lnk" "$INSTDIR\\Touchline.exe"
  CreateShortcut "$SMPROGRAMS\\Touchline.lnk" "$INSTDIR\\Touchline.exe"
  WriteRegStr HKCU "${KEY}" "DisplayName" "Touchline"
  WriteRegStr HKCU "${KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${KEY}" "UninstallString" '"$INSTDIR\\Uninstall.exe"'
SectionEnd
Section "Uninstall"
  Delete "$INSTDIR\\Touchline.exe"
  Delete "$INSTDIR\\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$DESKTOP\\Touchline.lnk"
  Delete "$SMPROGRAMS\\Touchline.lnk"
  DeleteRegKey HKCU "${KEY}"
SectionEnd
