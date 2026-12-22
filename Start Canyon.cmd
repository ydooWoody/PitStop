@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start.ps1" -Game TM2 -Title Canyon -ReadAhead -Workers 20
if errorlevel 1 pause
