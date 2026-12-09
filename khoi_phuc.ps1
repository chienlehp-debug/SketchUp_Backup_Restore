param(
    [string]$ToolDir = ""
)

$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path } else { "" }
$ToolDir = ([string]$ToolDir).Trim('"', "'", ' ', "`t")
if ($ToolDir) {
    try { $ToolDir = [System.IO.Path]::GetFullPath($ToolDir) } catch {}
    $ToolDir = $ToolDir.TrimEnd('\', '/')
    if ($ToolDir -match '^[A-Za-z]:$') { $ToolDir = $ToolDir + '\' }
}
if (-not $ToolDir -or -not (Test-Path -LiteralPath $ToolDir)) { $ToolDir = $scriptDir }
if (-not $scriptDir -or -not (Test-Path -LiteralPath $scriptDir)) { $scriptDir = $ToolDir }

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
try { $Host.UI.RawUI.WindowTitle = "[SKETCHUP] KHÔI PHỤC & ĐỒNG BỘ CẤU HÌNH" } catch {}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

try {
$libPath = Join-Path $scriptDir "lib_sketchup_sync.ps1"
if (-not (Test-Path -LiteralPath $libPath)) {
    throw "Không tìm thấy file thư viện: $libPath"
}
. ([ScriptBlock]::Create([System.IO.File]::ReadAllText($libPath, [System.Text.Encoding]::UTF8)))

# 1. Kiểm tra đóng SketchUp trước khi khôi phục
function Ensure-SketchUpClosed {
    $runningWins = @(Get-RunningSketchUpWindows)
    if ($runningWins.Count -gt 0) {
        $winLines = @()
        $idx = 1
        foreach ($rw in $runningWins) {
            $winLines += "  $idx) [$($rw.VersionName)] $($rw.Title)"
            $idx++
        }
        $closeRes = Show-SyncMessageBox `
            -Text ("Đang có $($runningWins.Count) cửa sổ SketchUp mở:`n" + ($winLines -join "`n") +
                   "`n`nNếu khôi phục khi SketchUp đang chạy, lúc bạn tắt SketchUp nó sẽ ghi đè cấu hình cũ và làm mất dữ liệu vừa khôi phục.`n`n• Bấm [YES]: Gửi lệnh đóng nhẹ nhàng SketchUp (hỏi lưu file nếu có) và tiếp tục.`n• Bấm [NO]: Hủy bỏ thao tác.") `
            -Caption "Yêu cầu đóng SketchUp" `
            -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) `
            -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)

        if ($closeRes -eq [System.Windows.Forms.DialogResult]::Yes) {
            $closedOk = Close-SketchUpGracefully -TimeoutSeconds 12
            if (-not $closedOk) {
                [void](Show-SyncMessageBox `
                    -Text "SketchUp vẫn đang mở (có thể đang chờ bạn lưu file hoặc đóng hộp thoại).`n`nVui lòng đóng hoàn toàn các cửa sổ SketchUp trước khi khôi phục để tránh bị ghi đè mất cấu hình!" `
                    -Caption "Không thể đóng tự động" `
                    -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) `
                    -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning))
                return $false
            }
            return $true
        }
        return $false
    }
    return $true
}

if (-not (Ensure-SketchUpClosed)) { exit 0 }

# 2. Mở hộp thoại chọn file sao lưu (.zip mới hoặc .json cũ)
function Show-PickBackupFileDialog {
    param([string]$DefaultDir)
    $owner = New-TopMostOwner
    try {
        $ofd = New-Object System.Windows.Forms.OpenFileDialog
        $ofd.Title = "Chọn file sao lưu SketchUp (.zip hoặc .json cũ)"
        $ofd.Filter = "Gói sao lưu SketchUp (*.zip;*.json)|*.zip;*.json|Gói đồng bộ mới (*.zip)|*.zip|Bản sao lưu cũ (*.json)|*.json|All Files (*.*)|*.*"

        $defZip = Join-Path $DefaultDir "sketchup_dong_bo_backup.zip"
        $defJson = Join-Path $DefaultDir "sketchup_ui_layout_backup.json"
        $histSub = Join-Path $DefaultDir "lich_su_sao_luu"
        if (Test-Path -LiteralPath $defZip) {
            $ofd.InitialDirectory = $DefaultDir
            $ofd.FileName = "sketchup_dong_bo_backup.zip"
        } elseif (Test-Path -LiteralPath $defJson) {
            $ofd.InitialDirectory = $DefaultDir
            $ofd.FileName = "sketchup_ui_layout_backup.json"
        } elseif ((Test-Path -LiteralPath $histSub) -and ((Get-ChildItem -Path $histSub -Filter "*.zip" -File -ErrorAction SilentlyContinue).Count -gt 0) -and ((Get-ChildItem -Path $DefaultDir -Filter "*.zip" -File -ErrorAction SilentlyContinue).Count -eq 0)) {
            $ofd.InitialDirectory = $histSub
        } else {
            $ofd.InitialDirectory = $DefaultDir
        }

        $res = $ofd.ShowDialog($owner)
        if ($res -ne [System.Windows.Forms.DialogResult]::OK -or [string]::IsNullOrWhiteSpace($ofd.FileName)) {
            return $null
        }
        return $ofd.FileName
    } finally {
        $owner.Dispose()
    }
}

$backupFile = Show-PickBackupFileDialog -DefaultDir $ToolDir
if (-not $backupFile) { exit 0 }
} catch {
    [void][System.Windows.Forms.MessageBox]::Show(
        "Lỗi khởi tạo khôi phục:`n`n$($_.Exception.Message)",
        "Lỗi chương trình khôi phục",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    )
    exit 1
}

try {
    $backupInfo = Read-BackupPackage -FilePath $backupFile
} catch {
    [void](Show-SyncMessageBox `
        -Text "File sao lưu không hợp lệ:`n`n$($_.Exception.Message)" `
        -Caption "Lỗi đọc file sao lưu" `
        -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) `
        -Icon ([System.Windows.Forms.MessageBoxIcon]::Error))
    exit 1
}

try {
    # 3. Tìm hoặc tạo profile SketchUp đích
    $targetProfiles = @(Get-InstalledSketchUpProfiles)
    if ($targetProfiles.Count -eq 0) {
        $fallbackVer = if ($backupInfo.Manifest.source_version -match "^SketchUp 20\d{2}$") { $backupInfo.Manifest.source_version } else { "SketchUp 2026" }
        $yr = if ($fallbackVer -match "20(\d{2})") { $matches[1] } else { "26" }
        $locDir = Join-Path $env:LOCALAPPDATA "SketchUp\$fallbackVer\SketchUp"
        $roamDir = Join-Path $env:APPDATA "SketchUp\$fallbackVer\SketchUp"
        $targetProfiles = @([PSCustomObject]@{
            VersionName         = $fallbackVer
            YearNum             = $yr
            LocalDir            = $locDir
            RoamingDir          = $roamDir
            PrivatePrefPath     = (Join-Path $locDir "PrivatePreferences.json")
            SharedPrefPath      = (Join-Path $roamDir "SharedPreferences.json")
            TemplatesDir        = (Join-Path $roamDir "Templates")
            DefaultTemplatePath = ""
            DefaultTemplateName = ""
            TemplateFiles       = @()
            ShortcutsCount      = 0
            HasPrivatePref      = $false
            HasSharedPref       = $false
            HasAnyData          = $false
            IsInstalled         = $false
            StatusLabel         = "mới"
            LastModified        = [datetime]::MinValue
        })
    }

    $apiDir = Find-SketchUpApiDir

    # 4. Tạo cửa sổ BẢNG LỰA CHỌN KHÔI PHỤC
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $workArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $formH = [Math]::Min(850, [Math]::Max(640, $workArea.Height - 36))

    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Khôi Phục & Đồng Bộ Cấu Hình SketchUp (v2.0) - CLV"
    $form.Size = New-Object System.Drawing.Size(760, $formH)
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $form.MaximizeBox = $false
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $form.BackColor = [System.Drawing.Color]::White
    $form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
    Set-FormIconSafe -TargetForm $form -IconPath (Join-Path $scriptDir "assets\restore_icon.ico")

    # Header
    $pnlHeader = New-Object System.Windows.Forms.Panel
    $pnlHeader.Dock = [System.Windows.Forms.DockStyle]::Top
    $pnlHeader.Height = 54
    $pnlHeader.BackColor = [System.Drawing.Color]::FromArgb(21, 128, 61)

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Location = New-Object System.Drawing.Point(16, 7)
    $lblTitle.Size = New-Object System.Drawing.Size(710, 22)
    $lblTitle.UseMnemonic = $false
    $lblTitle.ForeColor = [System.Drawing.Color]::White
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 11.5, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Text = "KHÔI PHỤC & ĐỒNG BỘ CẤU HÌNH SKETCHUP"

    $lblSubTitle = New-Object System.Windows.Forms.Label
    $lblSubTitle.Location = New-Object System.Drawing.Point(16, 30)
    $lblSubTitle.Size = New-Object System.Drawing.Size(710, 18)
    $lblSubTitle.ForeColor = [System.Drawing.Color]::FromArgb(220, 252, 231)
    $lblSubTitle.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblSubTitle.Text = "Chọn phiên bản SketchUp đích và tích chọn từng hạng mục muốn áp dụng"
    $pnlHeader.Controls.AddRange(@($lblTitle, $lblSubTitle))
    $form.Controls.Add($pnlHeader)

    # Thông tin gói sao lưu
    $grpMeta = New-Object System.Windows.Forms.GroupBox
    $grpMeta.Location = New-Object System.Drawing.Point(16, 60)
    $grpMeta.Size = New-Object System.Drawing.Size(712, 66)
    $grpMeta.Text = "Gói sao lưu đã chọn"
    $grpMeta.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($grpMeta)

    $lblFileInfo = New-Object System.Windows.Forms.Label
    $lblFileInfo.Location = New-Object System.Drawing.Point(10, 19)
    $lblFileInfo.Size = New-Object System.Drawing.Size(580, 40)
    $lblFileInfo.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblFileInfo.ForeColor = [System.Drawing.Color]::FromArgb(55, 65, 81)
    $grpMeta.Controls.Add($lblFileInfo)

    $btnChangeFile = New-Object System.Windows.Forms.Button
    $btnChangeFile.Location = New-Object System.Drawing.Point(596, 22)
    $btnChangeFile.Size = New-Object System.Drawing.Size(106, 28)
    $btnChangeFile.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $btnChangeFile.Text = "Đổi file khác..."
    $grpMeta.Controls.Add($btnChangeFile)

    # Chọn phiên bản SketchUp đích
    $grpTargets = New-Object System.Windows.Forms.GroupBox
    $grpTargets.Location = New-Object System.Drawing.Point(16, 130)
    $grpTargets.Size = New-Object System.Drawing.Size(712, 64)
    $grpTargets.Text = "Áp dụng cho phiên bản SketchUp trên máy này"
    $grpTargets.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($grpTargets)

    $flpTargets = New-Object System.Windows.Forms.FlowLayoutPanel
    $flpTargets.Location = New-Object System.Drawing.Point(8, 19)
    $flpTargets.Size = New-Object System.Drawing.Size(694, 40)
    $flpTargets.WrapContents = $true
    $flpTargets.AutoScroll = $true
    $grpTargets.Controls.Add($flpTargets)

    $targetChecks = @()
    foreach ($tp in $targetProfiles) {
        $tChk = New-Object System.Windows.Forms.CheckBox
        $tChk.Size = New-Object System.Drawing.Size(164, 24)
        $tChk.Margin = New-Object System.Windows.Forms.Padding(4, 2, 4, 2)
        $tChk.Font = New-Object System.Drawing.Font("Segoe UI", 9)
        $tChk.Text = "$($tp.VersionName) ($($tp.StatusLabel))"
        $tChk.Tag = $tp
        $tChk.Checked = ($tp.VersionName -eq $backupInfo.Manifest.source_version) -or ($targetProfiles.Count -eq 1)
        $flpTargets.Controls.Add($tChk)
        $targetChecks += $tChk
    }
    if (-not ($targetChecks | Where-Object { $_.Checked })) {
        $firstWithData = $targetChecks | Where-Object { $_.Tag.HasAnyData } | Select-Object -First 1
        if ($firstWithData) { $firstWithData.Checked = $true } else { $targetChecks[0].Checked = $true }
    }

    # Nút chọn nhanh hạng mục
    $lblChoose = New-Object System.Windows.Forms.Label
    $lblChoose.Location = New-Object System.Drawing.Point(16, 203)
    $lblChoose.Size = New-Object System.Drawing.Size(480, 22)
    $lblChoose.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblChoose.Text = "Bảng lựa chọn các hạng mục khôi phục:"
    $form.Controls.Add($lblChoose)

    $btnAll = New-Object System.Windows.Forms.Button
    $btnAll.Location = New-Object System.Drawing.Point(518, 199)
    $btnAll.Size = New-Object System.Drawing.Size(102, 26)
    $btnAll.Text = "Chọn tất cả"
    $form.Controls.Add($btnAll)

    $btnNone = New-Object System.Windows.Forms.Button
    $btnNone.Location = New-Object System.Drawing.Point(626, 199)
    $btnNone.Size = New-Object System.Drawing.Size(102, 26)
    $btnNone.Text = "Bỏ chọn hết"
    $form.Controls.Add($btnNone)

    # Danh sách hạng mục (tự co giãn theo màn hình)
    $listTop = 230
    $bottomReserved = 232
    $listHeight = [Math]::Max(170, $form.ClientSize.Height - $listTop - $bottomReserved)

    $pnlList = New-Object System.Windows.Forms.Panel
    $pnlList.Location = New-Object System.Drawing.Point(16, $listTop)
    $pnlList.Size = New-Object System.Drawing.Size(712, $listHeight)
    $pnlList.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $pnlList.AutoScroll = $true
    $pnlList.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($pnlList)

    $itemControls = Add-SyncChecklistRows -ContainerPanel $pnlList -RowWidth 684

    # Tùy chọn khôi phục cho mục [Thư mục Plugins]
    $plugResY = $form.ClientSize.Height - 224
    $grpPlugRestore = New-Object System.Windows.Forms.GroupBox
    $grpPlugRestore.Location = New-Object System.Drawing.Point(16, $plugResY)
    $grpPlugRestore.Size = New-Object System.Drawing.Size(712, 68)
    $grpPlugRestore.Text = "Tùy chọn khôi phục Thư mục Plugins (áp dụng khi tích mục [Thư mục Plugins])"
    $grpPlugRestore.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $grpPlugRestore.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($grpPlugRestore)

    $chkResRoamingPlugins = New-Object System.Windows.Forms.CheckBox
    $chkResRoamingPlugins.Location = New-Object System.Drawing.Point(12, 18)
    $chkResRoamingPlugins.Size = New-Object System.Drawing.Size(688, 20)
    $chkResRoamingPlugins.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $chkResRoamingPlugins.UseMnemonic = $false
    $chkResRoamingPlugins.Text = "Khôi phục thư mục Roaming\...\Plugins vào phiên bản đích"
    $grpPlugRestore.Controls.Add($chkResRoamingPlugins)

    $chkResExternalPlugins = New-Object System.Windows.Forms.CheckBox
    $chkResExternalPlugins.Location = New-Object System.Drawing.Point(12, 41)
    $chkResExternalPlugins.Size = New-Object System.Drawing.Size(202, 20)
    $chkResExternalPlugins.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $chkResExternalPlugins.UseMnemonic = $false
    $chkResExternalPlugins.Text = "Thư mục ngoài (trống = gộp Roaming):"
    $grpPlugRestore.Controls.Add($chkResExternalPlugins)

    $txtExtPluginDest = New-Object System.Windows.Forms.TextBox
    $txtExtPluginDest.Location = New-Object System.Drawing.Point(218, 40)
    $txtExtPluginDest.Size = New-Object System.Drawing.Size(400, 22)
    $txtExtPluginDest.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $grpPlugRestore.Controls.Add($txtExtPluginDest)

    $btnBrowseExtDest = New-Object System.Windows.Forms.Button
    $btnBrowseExtDest.Location = New-Object System.Drawing.Point(624, 39)
    $btnBrowseExtDest.Size = New-Object System.Drawing.Size(78, 24)
    $btnBrowseExtDest.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $btnBrowseExtDest.Text = "Chọn..."
    $grpPlugRestore.Controls.Add($btnBrowseExtDest)

    # Cảnh báo động (neo đáy trái)
    $warnY = $form.ClientSize.Height - 150
    $lblWarn = New-Object System.Windows.Forms.Label
    $lblWarn.Location = New-Object System.Drawing.Point(16, $warnY)
    $lblWarn.Size = New-Object System.Drawing.Size(568, 52)
    $lblWarn.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblWarn.Padding = New-Object System.Windows.Forms.Padding(6, 4, 6, 4)
    $lblWarn.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $lblWarn.UseMnemonic = $false
    $lblWarn.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($lblWarn)

    # Tự động backup .bak & Nút hành động (neo đáy trái)
    $chkAutoBak = New-Object System.Windows.Forms.CheckBox
    $chkAutoBak.Location = New-Object System.Drawing.Point(16, ($form.ClientSize.Height - 92))
    $chkAutoBak.Size = New-Object System.Drawing.Size(568, 22)
    $chkAutoBak.Checked = $true
    $chkAutoBak.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $chkAutoBak.Text = "Tự động lưu dự phòng cấu hình hiện tại (.bak) trước khi ghi đè"
    $chkAutoBak.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
    $form.Controls.Add($chkAutoBak)

    $btnY = $form.ClientSize.Height - 62
    $btnApply = New-Object System.Windows.Forms.Button
    $btnApply.Location = New-Object System.Drawing.Point(308, $btnY)
    $btnApply.Size = New-Object System.Drawing.Size(172, 34)
    $btnApply.Text = "Áp dụng Khôi Phục"
    $btnApply.BackColor = [System.Drawing.Color]::FromArgb(21, 128, 61)
    $btnApply.ForeColor = [System.Drawing.Color]::White
    $btnApply.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnApply.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $btnApply.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($btnApply)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Location = New-Object System.Drawing.Point(488, $btnY)
    $btnCancel.Size = New-Object System.Drawing.Size(96, 34)
    $btnCancel.Text = "Hủy"
    $btnCancel.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($btnCancel)

    $lblFooter = New-Object System.Windows.Forms.Label
    $lblFooter.Location = New-Object System.Drawing.Point(16, ($form.ClientSize.Height - 22))
    $lblFooter.Size = New-Object System.Drawing.Size(568, 18)
    $lblFooter.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblFooter.ForeColor = [System.Drawing.Color]::FromArgb(108, 117, 125)
        $lblFooter.UseMnemonic = $false
    $lblFooter.Text = "Sao Lưu & Đồng Bộ SketchUp v2.0 • Hỗ trợ SketchUp 2023 - 2026+"
    $lblFooter.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
    $form.Controls.Add($lblFooter)

    # Box Tác Giả CLV (neo đáy phải)
    [void](Add-ClvAuthorBox -ParentForm $form -AssetsDir (Join-Path $scriptDir "assets") -X 594 -Y ($form.ClientSize.Height - 150))

    $updatePluginsRestoreState = {
        $plugAvail = [bool]$backupInfo.AvailableItems["plugins_files"]
        $plugChecked = $plugAvail -and $itemControls["plugins_files"].CheckBox.Checked
        $pm = $backupInfo.PluginsMeta
        $hasRoam = $plugAvail -and $pm -and [bool]$pm.include_roaming
        $hasExt = $plugAvail -and $pm -and [bool]$pm.include_external

        $chkResRoamingPlugins.Enabled = $plugChecked -and $hasRoam
        $chkResExternalPlugins.Enabled = $plugChecked -and $hasExt
        $txtExtPluginDest.Enabled = $plugChecked -and $hasExt -and $chkResExternalPlugins.Checked
        $btnBrowseExtDest.Enabled = $plugChecked -and $hasExt -and $chkResExternalPlugins.Checked
    }

    $updateTemplateWarning = {
        $availCnt = @($itemControls.Values | Where-Object { $_.CheckBox.Enabled }).Count
        $checkedCnt = @($itemControls.Values | Where-Object { $_.CheckBox.Enabled -and $_.CheckBox.Checked }).Count
        $lblChoose.Text = "Bảng lựa chọn các hạng mục khôi phục (Đang chọn: $checkedCnt/$availCnt mục khả dụng):"

        $dimOn = $itemControls["dimension"].CheckBox.Checked -and $itemControls["dimension"].CheckBox.Enabled
        $txtOn = $itemControls["text"].CheckBox.Checked -and $itemControls["text"].CheckBox.Enabled
        $tplOn = $itemControls["template"].CheckBox.Checked -and $itemControls["template"].CheckBox.Enabled
        $tplAvail = $backupInfo.AvailableItems["template"]

        if (($dimOn -or $txtOn) -and -not $tplOn -and $tplAvail) {
            $lblWarn.BackColor = [System.Drawing.Color]::FromArgb(255, 247, 237)
            $lblWarn.ForeColor = [System.Drawing.Color]::FromArgb(154, 52, 18)
            $lblWarn.Text = "⚠ Lưu ý: Font & Mũi tên trong Model Info (Dimension & Screen/Leader Text) nằm trong file Template .skp. Bạn đang bỏ chọn [Template] nên hệ thống chỉ áp 3D Text & bật/tắt hiển thị Dim/Text, giữ nguyên Template hiện tại."
        } else {
            $lblWarn.BackColor = [System.Drawing.Color]::FromArgb(240, 253, 244)
            $lblWarn.ForeColor = [System.Drawing.Color]::FromArgb(22, 101, 52)
            $lblWarn.Text = "✓ Sẵn sàng đồng bộ độc lập từng mục đã chọn. Hệ thống tự động đổi đường dẫn Template & cấu hình cho đúng tên máy tính này."
        }
        & $updatePluginsRestoreState
    }

    $bindBackupInfo = {
        $m = $backupInfo.Manifest
        $lblFileInfo.Text = "File: $($backupInfo.FilePath)`nNguồn: $($m.source_version) | Máy: $($m.machine_name) ($($m.windows_user)) | Ngày lưu: $($m.created_at)"

        foreach ($id in $itemControls.Keys) {
            $ctrl = $itemControls[$id]
            $avail = [bool]$backupInfo.AvailableItems[$id]
            $ctrl.CheckBox.Enabled = $avail
            $ctrl.CheckBox.Checked = $avail
            $ctrl.SubLabel.Text = $backupInfo.Summaries[$id]
            if ($avail) {
                $ctrl.RowPanel.BackColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
                $ctrl.SubLabel.ForeColor = [System.Drawing.Color]::FromArgb(75, 85, 99)
            } else {
                $ctrl.RowPanel.BackColor = [System.Drawing.Color]::FromArgb(243, 244, 246)
                $ctrl.SubLabel.ForeColor = [System.Drawing.Color]::FromArgb(156, 163, 175)
            }
        }

        $pm = $backupInfo.PluginsMeta
        if ($backupInfo.AvailableItems["plugins_files"] -and $pm) {
            $hasRoam = [bool]$pm.include_roaming
            $hasExt = [bool]$pm.include_external
            $chkResRoamingPlugins.Checked = $hasRoam
            $chkResRoamingPlugins.Text = if ($hasRoam) {
                "Khôi phục thư mục Roaming\...\Plugins ($($pm.roaming_files_count) file, $([Math]::Round($pm.roaming_size_bytes / 1MB, 1)) MB)"
            } else {
                "Bản sao lưu này không chứa Roaming\...\Plugins"
            }

            $chkResExternalPlugins.Checked = $hasExt
            if ($hasExt -and $pm.external_source_dirs -and @($pm.external_source_dirs).Count -gt 0) {
                $origExt = [string]@($pm.external_source_dirs)[0]
                $txtExtPluginDest.Text = $origExt
            } else {
                $txtExtPluginDest.Text = ""
            }
        } else {
            $chkResRoamingPlugins.Checked = $false
            $chkResRoamingPlugins.Text = "Bản sao lưu này không chứa Thư mục Plugins"
            $chkResExternalPlugins.Checked = $false
            $txtExtPluginDest.Text = ""
        }

        & $updateTemplateWarning
    }

    $chkResExternalPlugins.Add_CheckedChanged($updatePluginsRestoreState)
    $btnBrowseExtDest.Add_Click({
        $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
        $fbd.Description = "Chọn thư mục đích để giải nén thư mục plugin ngoài (để trống nếu muốn gộp vào Roaming\...\Plugins)"
        $fbd.ShowNewFolderButton = $true
        $cur = $txtExtPluginDest.Text.Trim().Trim('"')
        if ($cur -and (Test-Path -LiteralPath $cur)) { $fbd.SelectedPath = $cur }
        if ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK -and $fbd.SelectedPath) {
            $txtExtPluginDest.Text = $fbd.SelectedPath
        }
        $fbd.Dispose()
    })

    foreach ($ctrl in $itemControls.Values) {
        $ctrl.CheckBox.Add_CheckedChanged($updateTemplateWarning)
    }

    $btnAll.Add_Click({
        foreach ($ctrl in $itemControls.Values) {
            if ($ctrl.CheckBox.Enabled) { $ctrl.CheckBox.Checked = $true }
        }
        & $updateTemplateWarning
    })
    $btnNone.Add_Click({
        foreach ($ctrl in $itemControls.Values) { $ctrl.CheckBox.Checked = $false }
        & $updateTemplateWarning
    })

    $btnChangeFile.Add_Click({
        $newFile = Show-PickBackupFileDialog -DefaultDir (Split-Path -Parent $backupInfo.FilePath)
        if (-not $newFile) { return }
        try {
            $newInfo = Read-BackupPackage -FilePath $newFile
            if ($backupInfo.ExtractedTempDir -and (Test-Path -LiteralPath $backupInfo.ExtractedTempDir)) {
                Remove-Item -LiteralPath $backupInfo.ExtractedTempDir -Recurse -Force -ErrorAction SilentlyContinue
            }
            $backupInfo = $newInfo
            & $bindBackupInfo
        } catch {
            [System.Windows.Forms.MessageBox]::Show($form, "Không đọc được file sao lưu:`n`n$($_.Exception.Message)", "Lỗi", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
        }
    })

    $btnCancel.Add_Click({
        $form.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $form.Close()
    })

    $script:chosenItems = @()
    $script:chosenTargets = @()
    $script:resRoamPlug = $true
    $script:resExtPlug = $true
    $script:extPlugDest = ""
    $btnApply.Add_Click({
        $targets = @($targetChecks | Where-Object { $_.Checked } | ForEach-Object { $_.Tag })
        if ($targets.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($form, "Vui lòng chọn ít nhất 1 phiên bản SketchUp đích!", "Chưa chọn phiên bản", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning)
            return
        }
        $items = @($itemControls.Values | Where-Object { $_.CheckBox.Enabled -and $_.CheckBox.Checked } | ForEach-Object { $_.Id })
        if ($items.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($form, "Vui lòng tích chọn ít nhất 1 hạng mục muốn khôi phục!", "Chưa chọn hạng mục", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning)
            return
        }
        if ($items -contains "plugins_files") {
            $wantRoam = $chkResRoamingPlugins.Enabled -and $chkResRoamingPlugins.Checked
            $wantExt = $chkResExternalPlugins.Enabled -and $chkResExternalPlugins.Checked
            if (-not $wantRoam -and -not $wantExt) {
                [System.Windows.Forms.MessageBox]::Show($form, "Bạn đã tích [Thư mục Plugins] nhưng lại bỏ chọn cả Roaming\Plugins lẫn Thư mục ngoài.`nVui lòng tích chọn ít nhất 1 phần muốn khôi phục hoặc bỏ tích [Thư mục Plugins]!", "Chưa chọn phần Plugins", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning)
                return
            }
        }
        $script:chosenTargets = $targets
        $script:chosenItems = $items
        $script:resRoamPlug = $chkResRoamingPlugins.Enabled -and $chkResRoamingPlugins.Checked
        $script:resExtPlug = $chkResExternalPlugins.Enabled -and $chkResExternalPlugins.Checked
        $script:extPlugDest = $txtExtPluginDest.Text.Trim().Trim('"')
        $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $form.Close()
    })

    $form.Add_Shown({
        Set-FormForeground $form
        $form.Refresh()
        [System.Windows.Forms.Application]::DoEvents()
        & $bindBackupInfo
    })

    if ($form.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
        $form.Dispose()
        exit 0
    }
    $createBak = $chkAutoBak.Checked
    $form.Dispose()

    # Kiểm tra lại lần cuối SketchUp có bị mở trong lúc chọn không
    if (-not (Ensure-SketchUpClosed)) { exit 0 }

    # 5. Thực thi khôi phục & báo cáo kết quả chi tiết
    [System.Windows.Forms.Cursor]::Current = [System.Windows.Forms.Cursors]::WaitCursor
    $restoreRes = Restore-SyncBackupPackage `
        -BackupInfo $backupInfo `
        -TargetProfiles $script:chosenTargets `
        -SelectedItems $script:chosenItems `
        -CreateBackup $createBak `
        -ApiDir $apiDir `
        -RestoreRoamingPlugins $script:resRoamPlug `
        -RestoreExternalPlugins $script:resExtPlug `
        -ExternalPluginsDestDir $script:extPlugDest
    [System.Windows.Forms.Cursor]::Current = [System.Windows.Forms.Cursors]::Default

    $targetNames = ($script:chosenTargets | ForEach-Object { $_.VersionName }) -join ", "
    $catDefs = Get-SyncCategoryDefinitions
    $uncheckedAvail = @()
    $unavailItems = @()
    foreach ($c in $catDefs) {
        $isAvail = [bool]$backupInfo.AvailableItems[$c.Id]
        if ($isAvail -and ($script:chosenItems -notcontains $c.Id)) {
            $uncheckedAvail += "  - $($c.Title)"
        } elseif (-not $isAvail) {
            $unavailItems += "  - $($c.Title)"
        }
    }

    $hasIssues = ($restoreRes.WarningCount -gt 0 -or $restoreRes.ErrorCount -gt 0)
    $bannerText = if ($restoreRes.ErrorCount -gt 0) {
        "KHÔI PHỤC HOÀN TẤT (CÓ LỖI CẦN LƯU Ý)"
    } elseif ($restoreRes.WarningCount -gt 0) {
        "KHÔI PHỤC HOÀN TẤT (CÓ MỘT SỐ LƯU Ý)"
    } else {
        "ĐÃ KHÔI PHỤC CẤU HÌNH SKETCHUP THÀNH CÔNG!"
    }
    $hdrColor = if ($restoreRes.ErrorCount -gt 0) {
        [System.Drawing.Color]::FromArgb(180, 83, 9)
    } else {
        [System.Drawing.Color]::FromArgb(21, 128, 61)
    }

    $reportParts = @(
        $bannerText,
        "",
        "1. THÔNG TIN KHÔI PHỤC:",
        "  • Gói sao lưu nguồn : $($backupInfo.FilePath)",
        "  • Tạo từ            : $($backupInfo.Manifest.source_version) ($($backupInfo.Manifest.created_at))",
        "  • Phiên bản đích    : $targetNames",
        "  • Kết quả tổng hợp  : $($restoreRes.SuccessCount) thành công | $($restoreRes.WarningCount) lưu ý | $($restoreRes.ErrorCount) lỗi",
        "",
        "2. BÁO CÁO CHI TIẾT TỪNG HẠNG MỤC ĐÃ ÁP DỤNG:"
    )
    foreach ($line in $restoreRes.Logs) {
        $reportParts += "  $line"
    }

    if ($uncheckedAvail.Count -gt 0) {
        $reportParts += @(
            "",
            "3. CÁC HẠNG MỤC BẠN ĐÃ BỎ CHỌN (GIỮ NGUYÊN CẤU HÌNH CŨ):"
        )
        $reportParts += $uncheckedAvail
    }

    if ($restoreRes.BackupFilesCreated.Count -gt 0) {
        $reportParts += @(
            "",
            "4. CÁC FILE DỰ PHÒNG (.bak) ĐÃ TẠO TRƯỚC KHI GHI ĐÈ:"
        )
        foreach ($bf in $restoreRes.BackupFilesCreated) {
            $reportParts += "  • $bf"
        }
    }

    $reportParts += @(
        "",
        "-----------------------------------------------------------------------",
        "Bây giờ bạn có thể MỞ LẠI SKETCHUP để kiểm tra và sử dụng ngay!"
    )

    $openDir = if ($restoreRes.TargetDirs.Count -gt 0) { $restoreRes.TargetDirs[0] } else { "" }
    Show-SyncReportDialog `
        -WindowTitle "Báo Cáo Kết Quả Khôi Phục SketchUp (v2.0)" `
        -HeaderTitle $(if ($hasIssues) { "✓ KHÔI PHỤC HOÀN TẤT (XEM CHI TIẾT)" } else { "✓ KHÔI PHỤC CẤU HÌNH THÀNH CÔNG" }) `
        -HeaderSubTitle "Đích: $targetNames | Thành công: $($restoreRes.SuccessCount) | Lưu ý: $($restoreRes.WarningCount) | Lỗi: $($restoreRes.ErrorCount)" `
        -HeaderColor $hdrColor `
        -ReportBody ($reportParts -join "`r`n") `
        -OpenFolderPath $openDir `
        -OpenButtonText "Mở thư mục SketchUp đích" `
        -IconPath (Join-Path $scriptDir "assets\restore_icon.ico")
} catch {
    [void](Show-SyncMessageBox `
        -Text "Lỗi trong quá trình khôi phục:`n`n$($_.Exception.Message)" `
        -Caption "Khôi phục thất bại" `
        -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) `
        -Icon ([System.Windows.Forms.MessageBoxIcon]::Error))
    exit 1
} finally {
    if ($backupInfo -and $backupInfo.ExtractedTempDir -and (Test-Path -LiteralPath $backupInfo.ExtractedTempDir)) {
        Remove-Item -LiteralPath $backupInfo.ExtractedTempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
