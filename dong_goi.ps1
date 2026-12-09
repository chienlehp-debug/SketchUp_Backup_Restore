# dong_goi.ps1 - Đóng gói bộ cài đặt công cụ SketchUp Sync v2.0 (không kèm dữ liệu sao lưu/khôi phục)
param(
    [switch]$IncludePortableZip = $false
)

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
if (-not $scriptDir) { $scriptDir = (Get-Location).Path }
$distDir = Join-Path $scriptDir "dist"
$setupAppDir = Join-Path (Split-Path -Parent $scriptDir) "Setup\App\SketchUp_Backup_Restore"
$desktopDir = [Environment]::GetFolderPath("Desktop")

$isccCandidates = @(
    "C:\Users\Admin\AppData\Local\Programs\Inno Setup 6\ISCC.exe",
    "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
    "C:\Program Files\Inno Setup 6\ISCC.exe",
    "C:\Users\Admin\AppData\Local\Programs\Antigravity IDE\resources\app\node_modules\innosetup\bin\ISCC.exe"
)
$iscc = $isccCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

if (-not (Test-Path -LiteralPath $distDir)) { New-Item -ItemType Directory -Path $distDir -Force | Out-Null }

Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "   DONG GOI BO CAI DAT SKETCHUP SYNC v2.0" -ForegroundColor Yellow
Write-Host "   Tac gia: CLV Design (Zalo: 0394096677)" -ForegroundColor Cyan
Write-Host "========================================================`n" -ForegroundColor Cyan

# 1. Biên dịch bộ cài đặt duy nhất (.exe) bằng Inno Setup (chỉ đóng gói file app, không kèm dữ liệu backup)
if (-not $iscc) {
    throw "Không tìm thấy ISCC.exe (Inno Setup 6) để đóng gói file cài đặt .exe!"
}

Write-Host "[*] Dang bien dich file cai dat Setup v2.0 bang Inno Setup..." -ForegroundColor Green
& $iscc (Join-Path $scriptDir "installer.iss")
if ($LASTEXITCODE -ne 0) {
    throw "ISCC.exe thất bại với mã lỗi: $LASTEXITCODE"
}

$setupName = "Backup_Sketchup_V2.0_Setup.exe"
$setupSrc = Join-Path $distDir $setupName
if (-not (Test-Path -LiteralPath $setupSrc)) {
    throw "Không tìm thấy file cài đặt sau khi biên dịch: $setupSrc"
}

$desktopSetup = Join-Path $desktopDir $setupName
Copy-Item -LiteralPath $setupSrc -Destination $desktopSetup -Force
if (-not (Test-Path -LiteralPath $setupAppDir)) { New-Item -ItemType Directory -Path $setupAppDir -Force | Out-Null }
Copy-Item -LiteralPath $setupSrc -Destination (Join-Path $setupAppDir $setupName) -Force
Write-Host "    -> Da luu file cai dat tai Desktop & Setup\App: $setupAppDir\$setupName" -ForegroundColor Green

# 2. Tùy chọn tạo thêm bản Portable ZIP (chỉ chạy khi truyền -IncludePortableZip)
if ($IncludePortableZip) {
    Write-Host "`n[*] Dang dong goi them ban Portable ZIP v2.0..." -ForegroundColor Green
    $tempStage = Join-Path $env:TEMP ("pkg_su_portable_" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $tempStage -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tempStage "assets") -Force | Out-Null

    Copy-Item (Join-Path $scriptDir "1_SAO_LUU_GIAO_DIEN.bat") $tempStage
    Copy-Item (Join-Path $scriptDir "2_KHOI_PHUC_GIAO_DIEN.bat") $tempStage
    Copy-Item (Join-Path $scriptDir "CONG_CU_GIAO_DIEN_SKETCHUP.bat") $tempStage
    Copy-Item (Join-Path $scriptDir "sao_luu.ps1") $tempStage
    Copy-Item (Join-Path $scriptDir "khoi_phuc.ps1") $tempStage
    Copy-Item (Join-Path $scriptDir "lib_sketchup_sync.ps1") $tempStage
    Copy-Item (Join-Path $scriptDir "HUONG_DAN_SU_DUNG.txt") $tempStage
    Copy-Item (Join-Path $scriptDir "assets\logo_clv.png") (Join-Path $tempStage "assets")
    Copy-Item (Join-Path $scriptDir "assets\app_icon.ico") (Join-Path $tempStage "assets")

    $zipPath = Join-Path $distDir "Backup_Sketchup_V2.0_Portable.zip"
    if (Test-Path -LiteralPath $zipPath) {
        [System.IO.File]::Delete($zipPath)
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($tempStage, $zipPath, [System.IO.Compression.CompressionLevel]::Optimal, $false)
    if (Test-Path -LiteralPath $tempStage) {
        Remove-Item -LiteralPath $tempStage -Recurse -Force -ErrorAction SilentlyContinue
    }
    Copy-Item -LiteralPath $zipPath -Destination (Join-Path $setupAppDir "Backup_Sketchup_V2.0_Portable.zip") -Force
    Write-Host "    -> Da tao Portable ZIP tai dist & Setup\App: $zipPath" -ForegroundColor Green
}

Write-Host "`n========================================================" -ForegroundColor Cyan
Write-Host "   HOAN THANH DONG GOI FILE CAI DAT RA DESKTOP!" -ForegroundColor Green
Write-Host "========================================================" -ForegroundColor Cyan
