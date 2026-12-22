@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Profile.ps1" -Game TM2 -Seconds 900
if errorlevel 1 pause
