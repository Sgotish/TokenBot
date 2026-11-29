@echo off
setlocal DisableDelayedExpansion
if not exist "%~dp0native-menu\repair-login.ps1" (
  echo [INCOMPLETE_PACKAGE] Right-click the ZIP and select Extract All. Keep native-menu beside this file.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0native-menu\repair-login.ps1"
set "result=%errorlevel%"
pause
exit /b %result%
