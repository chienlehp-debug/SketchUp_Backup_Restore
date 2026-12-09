@echo off
setlocal
title Bo Cong Cu Sao Luu ^& Khoi Phuc Giao Dien SketchUp v2.0
cd /d "%~dp0"
set "SU_TOOL_DIR=%~dp0."

:menu
cls
echo ================================================================================
echo     BO CONG CU DONG BO ^& SAO LUU SKETCHUP TOAN DIEN v2.0 (Tao boi CLV)
echo     Giao dien ^| Shortcuts ^| Dimension ^| Text ^| Units ^| Template ^| Plugins
echo     Dong bo qua Google Drive - Tuong thich SketchUp 2023, 2024, 2025, 2026+
echo     Tac gia: CLV Design - Zalo ho tro: 0394096677
echo ================================================================================
echo.
echo   [1] SAO LUU cau hinh hien tai (Chon tung hang muc -^> Tao goi .zip)
echo   [2] KHOI PHUC cau hinh ve may nay (Chon tung hang muc -^> Ap dung 1-Click)
echo   [3] Mo thu muc chua goi sao luu tren Google Drive
echo   [4] Mo thu muc lich su cac ban sao luu (lich_su_sao_luu)
echo   [5] Xem huong dan su dung
echo   [0] Thoat
echo.
echo ================================================================================
set "opt="
set /p opt="Nhap lua chon cua ban [1, 2, 3, 4, 5, 0]: "

if "%opt%"=="1" goto :do_backup
if "%opt%"=="2" goto :do_restore
if "%opt%"=="3" goto :do_open_dir
if "%opt%"=="4" goto :do_open_hist
if "%opt%"=="5" goto :do_open_doc
if "%opt%"=="0" exit /b 0
goto :menu

:do_backup
set "SU_PS1_FILE=%~dp0sao_luu.ps1"
echo Dang mo hop thoai Sao Luu...
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -Command "try { $c = [System.IO.File]::ReadAllText($env:SU_PS1_FILE, [System.Text.Encoding]::UTF8); & ([ScriptBlock]::Create($c)) -ToolDir $env:SU_TOOL_DIR } catch { Write-Host $_ -ForegroundColor Red; [Environment]::Exit(1) }"
if %errorlevel% neq 0 pause
goto :menu

:do_restore
set "SU_PS1_FILE=%~dp0khoi_phuc.ps1"
echo Dang mo hop thoai Khoi Phuc...
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -Command "try { $c = [System.IO.File]::ReadAllText($env:SU_PS1_FILE, [System.Text.Encoding]::UTF8); & ([ScriptBlock]::Create($c)) -ToolDir $env:SU_TOOL_DIR } catch { Write-Host $_ -ForegroundColor Red; [Environment]::Exit(1) }"
if %errorlevel% neq 0 pause
goto :menu

:do_open_dir
explorer.exe "%~dp0"
goto :menu

:do_open_hist
if not exist "%~dp0lich_su_sao_luu" mkdir "%~dp0lich_su_sao_luu"
explorer.exe "%~dp0lich_su_sao_luu"
goto :menu

:do_open_doc
echo Dang mo cua so Huong Dan Su Dung...
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -Command "try { . (Join-Path $env:SU_TOOL_DIR 'lib_sketchup_sync.ps1'); Show-UserGuideDialog -ToolDir $env:SU_TOOL_DIR } catch { & notepad.exe (Join-Path $env:SU_TOOL_DIR 'HUONG_DAN_SU_DUNG.txt') }"
goto :menu
