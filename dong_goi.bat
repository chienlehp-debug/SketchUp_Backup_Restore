@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0dong_goi.ps1"
if %errorlevel% neq 0 pause
