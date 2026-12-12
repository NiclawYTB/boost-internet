@echo off
title Suivi de connexion
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Suivi-Connexion.ps1"
echo.
pause
