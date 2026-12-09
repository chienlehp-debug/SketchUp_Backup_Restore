@echo off
setlocal
cd /d "%~dp0"
if exist "%~dp0khoi_phuc.ps1" goto :run
echo [LOI] Khong tim thay file khoi_phuc.ps1 trong thu muc hien tai.
pause
exit /b 1

:run
set "SU_TOOL_DIR=%~dp0."
set "SU_PS1_FILE=%~dp0khoi_phuc.ps1"
echo Dang mo hop thoai Khoi Phuc SketchUp - vui long cho 1-2 giay...
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -Command "try { $c = [System.IO.File]::ReadAllText($env:SU_PS1_FILE, [System.Text.Encoding]::UTF8); & ([ScriptBlock]::Create($c)) -ToolDir $env:SU_TOOL_DIR } catch { Write-Host $_ -ForegroundColor Red; [Environment]::Exit(1) }"
set "EXIT_CODE=%errorlevel%"
if "%EXIT_CODE%"=="0" exit /b 0
echo.
echo [LOI] Qua trinh khoi phuc gap su co - Ma loi: %EXIT_CODE%
pause
exit /b %EXIT_CODE%
