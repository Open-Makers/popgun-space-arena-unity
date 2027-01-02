!ifndef VERSION
  !error "VERSION must be defined"
!endif
!ifndef PAYLOAD_DIR
  !error "PAYLOAD_DIR must be defined"
!endif
!ifndef OUTFILE
  !error "OUTFILE must be defined"
!endif

Unicode true
ManifestDPIAware true
RequestExecutionLevel user

!ifndef PRODUCT_NAME
  !define PRODUCT_NAME "PopGun Arena"
!endif
!define PRODUCT_PUBLISHER "Open Makers"
!ifndef PRODUCT_EXE
  !define PRODUCT_EXE "PopGunArena.exe"
!endif
!ifndef UNINSTALL_ID
  !define UNINSTALL_ID "PopGunArena"
!endif
!ifndef URL_SCHEME
  !define URL_SCHEME "popgun"
!endif
!ifndef WELCOME_NOTE
  !define WELCOME_NOTE "(no Godot or SDK installation required)"
!endif
!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${UNINSTALL_ID}"

Name "${PRODUCT_NAME} ${VERSION}"
OutFile "${OUTFILE}"
InstallDir "$LOCALAPPDATA\Programs\${PRODUCT_NAME}"
InstallDirRegKey HKCU "${UNINSTALL_KEY}" "InstallLocation"
BrandingText "${PRODUCT_PUBLISHER} - ${PRODUCT_NAME} ${VERSION}"

!include LogicLib.nsh
!include MUI2.nsh

!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "Install ${PRODUCT_NAME} ${VERSION}"
!define MUI_WELCOMEPAGE_TEXT "This wizard will install ${PRODUCT_NAME} — the standalone test client for PopGun Multiplayer Engine ${WELCOME_NOTE}.$\r$\n$\r$\nClick Next to continue."
!define MUI_FINISHPAGE_TITLE "${PRODUCT_NAME} ${VERSION} Installed"
!define MUI_FINISHPAGE_TEXT "${PRODUCT_NAME} has been installed.$\r$\n$\r$\nEnter your server IP:Port in the menu (or click a ${URL_SCHEME}:// link from the server panel) and press Connect."
!define MUI_FINISHPAGE_RUN "$INSTDIR\${PRODUCT_EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Launch ${PRODUCT_NAME}"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

Section "${PRODUCT_NAME}" SecPopgunArena
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File /r "${PAYLOAD_DIR}\*"

  WriteUninstaller "$INSTDIR\Uninstall.exe"

  ; Start Menu & Desktop shortcuts
  CreateDirectory "$SMPROGRAMS\${PRODUCT_NAME}"
  CreateShortcut "$SMPROGRAMS\${PRODUCT_NAME}\${PRODUCT_NAME}.lnk" "$INSTDIR\${PRODUCT_EXE}"
  CreateShortcut "$SMPROGRAMS\${PRODUCT_NAME}\Uninstall ${PRODUCT_NAME}.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\${PRODUCT_NAME}.lnk" "$INSTDIR\${PRODUCT_EXE}"

  ; Register per-user URL protocol handler (`--` isolates URI from Godot engine flags)
  WriteRegStr HKCU "Software\Classes\${URL_SCHEME}" "" "URL:${PRODUCT_NAME} Server Protocol"
  WriteRegStr HKCU "Software\Classes\${URL_SCHEME}" "URL Protocol" ""
  WriteRegStr HKCU "Software\Classes\${URL_SCHEME}\DefaultIcon" "" "$INSTDIR\${PRODUCT_EXE},0"
  WriteRegStr HKCU "Software\Classes\${URL_SCHEME}\shell\open\command" "" '"$INSTDIR\${PRODUCT_EXE}" -- "%1"'

  ; Add/Remove Programs entry
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "${PRODUCT_NAME}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "Publisher" "${PRODUCT_PUBLISHER}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\${PRODUCT_EXE}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current

  Delete "$DESKTOP\${PRODUCT_NAME}.lnk"
  RMDir /r "$SMPROGRAMS\${PRODUCT_NAME}"
  RMDir /r "$INSTDIR"

  DeleteRegKey HKCU "Software\Classes\${URL_SCHEME}"
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
SectionEnd
