; DEAD AIR: Last Transmission — instalador do launcher para Windows 10/11 (NSIS).
; Instala na pasta do usuário (sem pedir administrador), cria atalhos na Área de Trabalho e no
; Menu Iniciar, registra o desinstalador e abre o jogo no fim. O jogo em si (1,5 GB) é baixado pelo
; launcher depois da ativação.
;   makensis -DVERSION=1.1 tools/installer/deadair.nsi   (rode da raiz do projeto)

Unicode true
!ifndef VERSION
  !define VERSION "1.0"
!endif
!define APP "DEAD AIR"
!define FULL "DEAD AIR: Last Transmission"
!define SRC "..\..\builds\launcher\windows"

Name "${FULL}"
OutFile "..\..\builds\installer\DeadAir-Setup-${VERSION}.exe"
InstallDir "$LOCALAPPDATA\Programs\${APP}"
RequestExecutionLevel user
SetCompressor /SOLID lzma
Icon "..\..\assets\icon.ico"
UninstallIcon "..\..\assets\icon.ico"
BrandingText "${FULL} ${VERSION}"

!include "MUI2.nsh"
!define MUI_ICON "..\..\assets\icon.ico"
!define MUI_UNICON "..\..\assets\icon.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\DeadAir.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Abrir o ${APP} agora"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"

Section "Instalar"
  SetOutPath "$INSTDIR"
  File "${SRC}\DeadAir.exe"
  File "${SRC}\DeadAir.pck"
  File "${SRC}\*.dll"
  WriteUninstaller "$INSTDIR\Desinstalar.exe"
  CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\DeadAir.exe"
  CreateDirectory "$SMPROGRAMS\${APP}"
  CreateShortcut "$SMPROGRAMS\${APP}\${APP}.lnk" "$INSTDIR\DeadAir.exe"
  CreateShortcut "$SMPROGRAMS\${APP}\Desinstalar.lnk" "$INSTDIR\Desinstalar.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\DeadAir" "DisplayName" "${FULL}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\DeadAir" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\DeadAir" "Publisher" "allanmt_dev"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\DeadAir" "DisplayIcon" "$INSTDIR\DeadAir.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\DeadAir" "UninstallString" "$\"$INSTDIR\Desinstalar.exe$\""
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\DeadAir.exe"
  Delete "$INSTDIR\DeadAir.pck"
  Delete "$INSTDIR\*.dll"
  Delete "$INSTDIR\Desinstalar.exe"
  RMDir "$INSTDIR"
  Delete "$DESKTOP\${APP}.lnk"
  Delete "$SMPROGRAMS\${APP}\${APP}.lnk"
  Delete "$SMPROGRAMS\${APP}\Desinstalar.lnk"
  RMDir "$SMPROGRAMS\${APP}"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\DeadAir"
SectionEnd
