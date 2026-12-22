@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start.ps1" -Game TM2 -ChooseInstall
if errorlevel 1 pause
