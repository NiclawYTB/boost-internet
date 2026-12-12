@echo off
setlocal
powershell.exe -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Dashboard-Boost.ps1"
if errorlevel 1 (
  echo.
  echo Le tableau de bord n'a pas pu demarrer.
  pause
)
endlocal
