@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start.ps1" -Game Turbo -ReadAhead -ProfileLoads
if errorlevel 1 pause
