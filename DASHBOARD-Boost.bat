@echo off
setlocal
set "SCRIPT=%~dp0Dashboard-Boost.ps1"
set "MODULE=%~dp0Dashboard-Tools.psm1"
if not exist "%SCRIPT%" (
  echo [ERREUR] Dashboard-Boost.ps1 est introuvable.
  pause
  exit /b 1
)
if not exist "%MODULE%" (
  echo [ERREUR] Dashboard-Tools.psm1 est introuvable.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 (
  echo.
  echo Le dashboard n'a pas pu demarrer. Verifie Windows PowerShell 5.1.
  pause
)
endlocal
