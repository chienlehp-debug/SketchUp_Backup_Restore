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
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
try { $Host.UI.RawUI.WindowTitle = "[SKETCHUP] SAO LƯU & ĐỒNG BỘ CẤU HÌNH" } catch {}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

try {
    $libPath = Join-Path $scriptDir "lib_sketchup_sync.ps1"
    if (-not (Test-Path -LiteralPath $libPath)) {
        throw "Không tìm thấy file thư viện: $libPath"
    }
    . ([ScriptBlock]::Create([System.IO.File]::ReadAllText($libPath, [System.Text.Encoding]::UTF8)))

    # 1. Tìm các phiên bản SketchUp hiện có dữ liệu trên máy
    $allProfiles = @(Get-InstalledSketchUpProfiles)
    $profiles = @($allProfiles | Where-Object { $_.HasAnyData })
    if ($profiles.Count -eq 0) { $profiles = $allProfiles }
    if ($profiles.Count -eq 0) {
        [void](Show-SyncMessageBox -Text "Không tìm thấy dữ liệu cấu hình SketchUp nào trên máy này!`n`nVui lòng mở SketchUp ít nhất 1 lần để hệ thống tạo thư mục cấu hình." -Caption "Lỗi không tìm thấy SketchUp" -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) -Icon ([System.Windows.Forms.MessageBoxIcon]::Error))
        exit 1
    }

    # 2. Kiểm tra SketchUp có đang chạy không (hỗ trợ phát hiện nhiều cửa sổ mở cùng lúc)
    $runningWins = @(Get-RunningSketchUpWindows)
    if ($runningWins.Count -gt 0) {
        $winLines = @()
        $idx = 1
        foreach ($rw in $runningWins) {
            $winLines += "  $idx) [$($rw.VersionName)] $($rw.Title)"
            $idx++
        }
        $multiNote = ""
        if ($runningWins.Count -ge 2) {
            $multiNote = "`n`n⚠ LƯU Ý QUAN TRỌNG KHI MỞ $($runningWins.Count) CỬA SỔ:`n" +
            "SketchUp chỉ ghi giao diện xuống ổ đĩa lúc ĐÓNG cửa sổ, và cửa sổ ĐÓNG SAU CÙNG sẽ GHI ĐÈ các cửa sổ đóng trước!`n" +
            "➔ Nếu mở 2 file cùng phiên bản, hãy bấm [NO] rồi tự đóng file phụ trước, đóng file muốn lưu SAU CÙNG, sau đó bấm nút [Làm mới] trên bảng sao lưu!"
        }

        $msgResult = Show-SyncMessageBox `
            -Text ("Phát hiện $($runningWins.Count) cửa sổ SketchUp đang mở:`n" + ($winLines -join "`n") + $multiNote +
            "`n`n• Bấm [YES]: Gửi lệnh đóng nhẹ nhàng (sẽ hỏi lưu file nếu cần) rồi mở bảng sao lưu.`n• Bấm [NO]: Mở bảng sao lưu ngay (có thể tự đóng cửa sổ và bấm [Làm mới] sau).`n• Bấm [CANCEL]: Hủy bỏ.") `
            -Caption "Cảnh báo: SketchUp đang chạy ($($runningWins.Count) cửa sổ)" `
            -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNoCancel) `
            -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)

        if ($msgResult -eq [System.Windows.Forms.DialogResult]::Yes) {
            $closedOk = Close-SketchUpGracefully -TimeoutSeconds 10
            if (-not $closedOk) {
                [void](Show-SyncMessageBox `
                        -Text "Một số cửa sổ SketchUp vẫn đang mở (có thể đang chờ bạn bấm Save/Cancel).`n`nVui lòng đóng cửa sổ bạn muốn lưu SAU CÙNG, rồi bấm nút [Làm mới] trên bảng sao lưu!" `
                        -Caption "Chưa đóng hết SketchUp" `
                        -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) `
                        -Icon ([System.Windows.Forms.MessageBoxIcon]::Information))
            }
            $allProfiles = @(Get-InstalledSketchUpProfiles)
            $profiles = @($allProfiles | Where-Object { $_.HasAnyData })
            if ($profiles.Count -eq 0) { $profiles = $allProfiles }
        }
        elseif ($msgResult -eq [System.Windows.Forms.DialogResult]::Cancel) {
            exit 0
        }
    }

    $apiDir = Find-SketchUpApiDir

    # 3. Tạo cửa sổ BẢNG LỰA CHỌN SAO LƯU (Phiên bản + Vị trí lưu + Checklist hạng mục)
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $workArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $formH = [Math]::Min(850, [Math]::Max(640, $workArea.Height - 36))

    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Sao Lưu & Đồng Bộ Cấu Hình SketchUp (v2.0) - CLV"
    $form.Size = New-Object System.Drawing.Size(760, $formH)
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $form.MaximizeBox = $false
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $form.BackColor = [System.Drawing.Color]::White
    $form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
    Set-FormIconSafe -TargetForm $form -IconPath (Join-Path $scriptDir "assets\backup_icon.ico")

    # Header
    $pnlHeader = New-Object System.Windows.Forms.Panel
    $pnlHeader.Dock = [System.Windows.Forms.DockStyle]::Top
    $pnlHeader.Height = 54
    $pnlHeader.BackColor = [System.Drawing.Color]::FromArgb(24, 90, 157)

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Location = New-Object System.Drawing.Point(16, 7)
    $lblTitle.Size = New-Object System.Drawing.Size(710, 22)
    $lblTitle.UseMnemonic = $false
    $lblTitle.ForeColor = [System.Drawing.Color]::White
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 11.5, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Text = "SAO LƯU & ĐỒNG BỘ CẤU HÌNH SKETCHUP"

    $lblSubTitle = New-Object System.Windows.Forms.Label
    $lblSubTitle.Location = New-Object System.Drawing.Point(16, 30)
    $lblSubTitle.Size = New-Object System.Drawing.Size(710, 18)
    $lblSubTitle.UseMnemonic = $false
    $lblSubTitle.ForeColor = [System.Drawing.Color]::FromArgb(219, 234, 254)
    $lblSubTitle.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblSubTitle.Text = "Chọn phiên bản nguồn, vị trí lưu file (.zip) và tích chọn từng hạng mục muốn đóng gói"
    $pnlHeader.Controls.AddRange(@($lblTitle, $lblSubTitle))
    $form.Controls.Add($pnlHeader)

    # Chọn phiên bản SketchUp nguồn
    $lblVer = New-Object System.Windows.Forms.Label
    $lblVer.Location = New-Object System.Drawing.Point(16, 65)
    $lblVer.Size = New-Object System.Drawing.Size(185, 24)
    $lblVer.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblVer.Text = "Phiên bản SketchUp nguồn:"
    $form.Controls.Add($lblVer)

    $cmbVer = New-Object System.Windows.Forms.ComboBox
    $cmbVer.Location = New-Object System.Drawing.Point(205, 62)
    $cmbVer.Size = New-Object System.Drawing.Size(282, 26)
    $cmbVer.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList

    $script:sortedProfiles = @($profiles | Sort-Object LastModified -Descending)
    foreach ($p in $script:sortedProfiles) {
        $modStr = if ($p.LastModified -gt [datetime]::MinValue) { $p.LastModified.ToString("dd/MM HH:mm:ss") } else { "Mới" }
        [void]$cmbVer.Items.Add("$($p.VersionName) (Lưu đĩa: $modStr)")
    }
    $cmbVer.SelectedIndex = 0
    $form.Controls.Add($cmbVer)

    $btnRefresh = New-Object System.Windows.Forms.Button
    $btnRefresh.Location = New-Object System.Drawing.Point(494, 61)
    $btnRefresh.Size = New-Object System.Drawing.Size(84, 27)
    $btnRefresh.Text = "Làm mới"
    $form.Controls.Add($btnRefresh)

    # Trạng thái cửa sổ đang mở & bản lưu trên ổ đĩa
    $lblLiveState = New-Object System.Windows.Forms.Label
    $lblLiveState.Location = New-Object System.Drawing.Point(16, 94)
    $lblLiveState.Size = New-Object System.Drawing.Size(712, 38)
    $lblLiveState.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblLiveState.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $lblLiveState.Padding = New-Object System.Windows.Forms.Padding(6, 4, 6, 4)
    $form.Controls.Add($lblLiveState)

    # Chọn vị trí lưu ngay trên bảng
    $grpSaveLoc = New-Object System.Windows.Forms.GroupBox
    $grpSaveLoc.Location = New-Object System.Drawing.Point(16, 137)
    $grpSaveLoc.Size = New-Object System.Drawing.Size(712, 72)
    $grpSaveLoc.Text = "Vị trí lưu gói sao lưu (.zip)"
    $grpSaveLoc.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($grpSaveLoc)

    $defaultZipPath = Join-Path $ToolDir "sketchup_dong_bo_backup.zip"
    $txtDestPath = New-Object System.Windows.Forms.TextBox
    $txtDestPath.Location = New-Object System.Drawing.Point(10, 21)
    $txtDestPath.Size = New-Object System.Drawing.Size(554, 24)
    $txtDestPath.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $txtDestPath.Text = $defaultZipPath
    $grpSaveLoc.Controls.Add($txtDestPath)

    $btnBrowse = New-Object System.Windows.Forms.Button
    $btnBrowse.Location = New-Object System.Drawing.Point(570, 20)
    $btnBrowse.Size = New-Object System.Drawing.Size(132, 26)
    $btnBrowse.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $btnBrowse.Text = "Chọn vị trí lưu..."
    $grpSaveLoc.Controls.Add($btnBrowse)

    $lblHistHint = New-Object System.Windows.Forms.Label
    $lblHistHint.Location = New-Object System.Drawing.Point(10, 49)
    $lblHistHint.Size = New-Object System.Drawing.Size(690, 17)
    $lblHistHint.Font = New-Object System.Drawing.Font("Segoe UI", 8)
    $lblHistHint.ForeColor = [System.Drawing.Color]::FromArgb(75, 85, 99)
    $lblHistHint.Text = "ℹ Ngoài file chính ở trên, hệ thống luôn tự động lưu thêm 1 bản lịch sử theo ngày giờ vào thư mục lich_su_sao_luu."
    $grpSaveLoc.Controls.Add($lblHistHint)

    # Tiêu đề bảng tích chọn + Chọn tất cả / Bỏ chọn hết
    $lblChoose = New-Object System.Windows.Forms.Label
    $lblChoose.Location = New-Object System.Drawing.Point(16, 219)
    $lblChoose.Size = New-Object System.Drawing.Size(450, 22)
    $lblChoose.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblChoose.Text = "Tích chọn từng hạng mục muốn đóng gói (8/8 mục):"
    $form.Controls.Add($lblChoose)

    $btnAll = New-Object System.Windows.Forms.Button
    $btnAll.Location = New-Object System.Drawing.Point(524, 215)
    $btnAll.Size = New-Object System.Drawing.Size(98, 26)
    $btnAll.Text = "Chọn tất cả"
    $form.Controls.Add($btnAll)

    $btnNone = New-Object System.Windows.Forms.Button
    $btnNone.Location = New-Object System.Drawing.Point(628, 215)
    $btnNone.Size = New-Object System.Drawing.Size(100, 26)
    $btnNone.Text = "Bỏ chọn hết"
    $form.Controls.Add($btnNone)

    # Danh sách lựa chọn (co giãn tự động theo chiều cao màn hình)
    $listTop = 245
    $bottomReserved = 228
    $listHeight = [Math]::Max(170, $form.ClientSize.Height - $listTop - $bottomReserved)

    $pnlList = New-Object System.Windows.Forms.Panel
    $pnlList.Location = New-Object System.Drawing.Point(16, $listTop)
    $pnlList.Size = New-Object System.Drawing.Size(712, $listHeight)
    $pnlList.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $pnlList.AutoScroll = $true
    $pnlList.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($pnlList)

    $itemControls = Add-SyncChecklistRows -ContainerPanel $pnlList -RowWidth 684

    # Tùy chọn nguồn đóng gói cho mục [Thư mục Plugins]
    $plugSrcY = $form.ClientSize.Height - 220
    $grpPlugSrc = New-Object System.Windows.Forms.GroupBox
    $grpPlugSrc.Location = New-Object System.Drawing.Point(16, $plugSrcY)
    $grpPlugSrc.Size = New-Object System.Drawing.Size(712, 68)
    $grpPlugSrc.Text = "Nguồn đóng gói Thư mục Plugins (chỉ dùng khi tích mục [Thư mục Plugins])"
    $grpPlugSrc.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $grpPlugSrc.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($grpPlugSrc)

    $chkIncRoamingPlugins = New-Object System.Windows.Forms.CheckBox
    $chkIncRoamingPlugins.Location = New-Object System.Drawing.Point(12, 18)
    $chkIncRoamingPlugins.Size = New-Object System.Drawing.Size(688, 20)
    $chkIncRoamingPlugins.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $chkIncRoamingPlugins.UseMnemonic = $false
    $chkIncRoamingPlugins.Checked = $true
    $chkIncRoamingPlugins.Text = "Đóng gói kèm thư mục Roaming\...\Plugins"
    $grpPlugSrc.Controls.Add($chkIncRoamingPlugins)

    $chkIncExtraPlugins = New-Object System.Windows.Forms.CheckBox
    $chkIncExtraPlugins.Location = New-Object System.Drawing.Point(12, 41)
    $chkIncExtraPlugins.Size = New-Object System.Drawing.Size(188, 20)
    $chkIncExtraPlugins.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $chkIncExtraPlugins.UseMnemonic = $false
    $chkIncExtraPlugins.Checked = $false
    $chkIncExtraPlugins.Text = "Thêm thư mục plugin ngoài:"
    $grpPlugSrc.Controls.Add($chkIncExtraPlugins)

    $txtExtraPluginDir = New-Object System.Windows.Forms.TextBox
    $txtExtraPluginDir.Location = New-Object System.Drawing.Point(202, 40)
    $txtExtraPluginDir.Size = New-Object System.Drawing.Size(360, 22)
    $txtExtraPluginDir.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $grpPlugSrc.Controls.Add($txtExtraPluginDir)

    $btnBrowsePluginDir = New-Object System.Windows.Forms.Button
    $btnBrowsePluginDir.Location = New-Object System.Drawing.Point(568, 39)
    $btnBrowsePluginDir.Size = New-Object System.Drawing.Size(78, 24)
    $btnBrowsePluginDir.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $btnBrowsePluginDir.Text = "Chọn..."
    $grpPlugSrc.Controls.Add($btnBrowsePluginDir)

    $btnClearPluginDir = New-Object System.Windows.Forms.Button
    $btnClearPluginDir.Location = New-Object System.Drawing.Point(650, 39)
    $btnClearPluginDir.Size = New-Object System.Drawing.Size(52, 24)
    $btnClearPluginDir.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $btnClearPluginDir.Text = "Xóa"
    $grpPlugSrc.Controls.Add($btnClearPluginDir)

    # Ghi chú kỹ thuật (neo đáy trái)
    $noteY = $form.ClientSize.Height - 146
    $lblNote = New-Object System.Windows.Forms.Label
    $lblNote.Location = New-Object System.Drawing.Point(16, $noteY)
    $lblNote.Size = New-Object System.Drawing.Size(568, 48)
    $lblNote.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblNote.ForeColor = [System.Drawing.Color]::FromArgb(30, 64, 175)
    $lblNote.BackColor = [System.Drawing.Color]::FromArgb(239, 246, 255)
    $lblNote.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $lblNote.Padding = New-Object System.Windows.Forms.Padding(6, 5, 6, 4)
    $lblNote.UseMnemonic = $false
    $lblNote.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $lblNote.Text = "ℹ Mẹo: Model Info (Dimension & Screen/Leader Text) của SketchUp nằm trong file Template (.skp). Nên giữ tích [Template] để đồng bộ 100%."
    $form.Controls.Add($lblNote)

    # Nút hành động (neo đáy trái)
    $btnY = $form.ClientSize.Height - 86
    $btnSave = New-Object System.Windows.Forms.Button
    $btnSave.Location = New-Object System.Drawing.Point(290, $btnY)
    $btnSave.Size = New-Object System.Drawing.Size(190, 36)
    $btnSave.Text = "Bắt đầu Sao Lưu (.zip)"
    $btnSave.BackColor = [System.Drawing.Color]::FromArgb(24, 90, 157)
    $btnSave.ForeColor = [System.Drawing.Color]::White
    $btnSave.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnSave.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $btnSave.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($btnSave)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Location = New-Object System.Drawing.Point(488, $btnY)
    $btnCancel.Size = New-Object System.Drawing.Size(96, 36)
    $btnCancel.Text = "Hủy"
    $btnCancel.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
    $form.Controls.Add($btnCancel)

    $lblFooter = New-Object System.Windows.Forms.Label
    $lblFooter.Location = New-Object System.Drawing.Point(16, ($form.ClientSize.Height - 32))
    $lblFooter.Size = New-Object System.Drawing.Size(568, 18)
    $lblFooter.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblFooter.ForeColor = [System.Drawing.Color]::FromArgb(108, 117, 125)
    $lblFooter.UseMnemonic = $false
    $lblFooter.Text = "Sao Lưu & Đồng Bộ SketchUp v2.0 • Hỗ trợ SketchUp 2023 - 2026+"
    $lblFooter.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
    $form.Controls.Add($lblFooter)

    # Box Tác Giả CLV (neo đáy phải)
    [void](Add-ClvAuthorBox -ParentForm $form -AssetsDir (Join-Path $scriptDir "assets") -X 594 -Y ($form.ClientSize.Height - 146))

    $script:lastPlugStats = $null
    $updatePluginsSubLabelAndState = {
        $plugChecked = $itemControls["plugins_files"].CheckBox.Checked
        $chkIncRoamingPlugins.Enabled = $plugChecked
        $chkIncExtraPlugins.Enabled = $plugChecked
        $txtExtraPluginDir.Enabled = $plugChecked -and $chkIncExtraPlugins.Checked
        $btnBrowsePluginDir.Enabled = $plugChecked
        $btnClearPluginDir.Enabled = $plugChecked

        $roamText = "Chưa có thư mục Roaming\...\Plugins"
        if ($script:lastPlugStats -and $script:lastPlugStats.Exists -and $script:lastPlugStats.FilesCount -gt 0) {
            $roamText = "Đóng gói kèm thư mục Roaming\...\Plugins ($($script:lastPlugStats.TopItems) mục, $($script:lastPlugStats.FilesCount) file, $($script:lastPlugStats.SizeMB) MB)"
        }
        $chkIncRoamingPlugins.Text = $roamText

        if (-not $plugChecked) {
            if ($script:lastPlugStats -and $script:lastPlugStats.Exists -and $script:lastPlugStats.FilesCount -gt 0) {
                $itemControls["plugins_files"].SubLabel.Text = "Không đóng gói • Roaming\Plugins có $($script:lastPlugStats.FilesCount) file ($($script:lastPlugStats.SizeMB) MB) — tích để bật"
            } else {
                $itemControls["plugins_files"].SubLabel.Text = "Không đóng gói • Tích chọn để đóng gói Roaming\Plugins hoặc thư mục plugin ngoài"
            }
            return
        }

        $parts = @()
        if ($chkIncRoamingPlugins.Checked) {
            if ($script:lastPlugStats -and $script:lastPlugStats.Exists -and $script:lastPlugStats.FilesCount -gt 0) {
                $parts += "Roaming\Plugins ($($script:lastPlugStats.FilesCount) file, $($script:lastPlugStats.SizeMB) MB)"
            } else {
                $parts += "Roaming\Plugins (trống)"
            }
        }
        $exDir = $txtExtraPluginDir.Text.Trim().Trim('"')
        if ($chkIncExtraPlugins.Checked -and $exDir) {
            if (Test-Path -LiteralPath $exDir) {
                $parts += "Ngoài: $([System.IO.Path]::GetFileName($exDir.TrimEnd('\','/')))"
            } else {
                $parts += "Ngoài: (không tìm thấy đường dẫn)"
            }
        }
        if ($parts.Count -eq 0) {
            $itemControls["plugins_files"].SubLabel.Text = "⚠ Hãy tích Roaming\Plugins hoặc chọn thư mục plugin ngoài ở bên dưới"
        } else {
            $itemControls["plugins_files"].SubLabel.Text = "Sẽ đóng gói: " + ($parts -join " + ")
        }
    }

    $updateCountLabel = {
        $cnt = @($itemControls.Values | Where-Object { $_.CheckBox.Checked }).Count
        $lblChoose.Text = "Tích chọn từng hạng mục muốn đóng gói (Đang chọn: $cnt/$($itemControls.Count) mục):"
        & $updatePluginsSubLabelAndState
    }

    foreach ($ctrl in $itemControls.Values) {
        $ctrl.CheckBox.Add_CheckedChanged($updateCountLabel)
    }
    $chkIncRoamingPlugins.Add_CheckedChanged($updatePluginsSubLabelAndState)
    $chkIncExtraPlugins.Add_CheckedChanged($updatePluginsSubLabelAndState)
    $txtExtraPluginDir.Add_TextChanged($updatePluginsSubLabelAndState)

    $btnBrowsePluginDir.Add_Click({
        $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
        $fbd.Description = "Chọn thư mục chứa plugin ngoài muốn đóng gói thêm vào file .zip"
        $fbd.ShowNewFolderButton = $false
        $curEx = $txtExtraPluginDir.Text.Trim().Trim('"')
        if ($curEx -and (Test-Path -LiteralPath $curEx)) { $fbd.SelectedPath = $curEx }
        if ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK -and $fbd.SelectedPath) {
            $txtExtraPluginDir.Text = $fbd.SelectedPath
            $chkIncExtraPlugins.Checked = $true
            $itemControls["plugins_files"].CheckBox.Checked = $true
            & $updateCountLabel
        }
        $fbd.Dispose()
    })

    $btnClearPluginDir.Add_Click({
        $txtExtraPluginDir.Text = ""
        $chkIncExtraPlugins.Checked = $false
        & $updatePluginsSubLabelAndState
    })

    $script:activeProfile = $script:sortedProfiles[0]
    $updatePreviews = {
        $idx = $cmbVer.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $script:sortedProfiles.Count) { return }
        $script:activeProfile = $script:sortedProfiles[$idx]
        $prev = Get-ProfilePreviewInfo -Profile $script:activeProfile -ApiDir $apiDir
        $script:lastPlugStats = $prev.PluginsDirStats
        foreach ($id in $itemControls.Keys) {
            if ($id -eq "plugins_files") { continue }
            $ctrl = $itemControls[$id]
            $ctrl.SubLabel.Text = $prev.Summaries[$id]
        }
        & $updatePluginsSubLabelAndState

        $winsOfVer = @(Get-RunningSketchUpWindows | Where-Object { $_.VersionName -eq $script:activeProfile.VersionName })
        $modFull = if ($script:activeProfile.LastModified -gt [datetime]::MinValue) { $script:activeProfile.LastModified.ToString("dd/MM/yyyy HH:mm:ss") } else { "Chưa có" }
        if ($winsOfVer.Count -eq 0) {
            $lblLiveState.BackColor = [System.Drawing.Color]::FromArgb(240, 253, 244)
            $lblLiveState.ForeColor = [System.Drawing.Color]::FromArgb(22, 101, 52)
            $lblLiveState.Text = "✓ $($script:activeProfile.VersionName) đã đóng hoàn toàn — Bản sao lưu sẽ lấy cấu hình ghi trên ổ đĩa lúc: $modFull (cửa sổ đóng sau cùng)."
        }
        else {
            $names = ($winsOfVer | ForEach-Object { $_.Title }) -join " | "
            $lblLiveState.BackColor = [System.Drawing.Color]::FromArgb(255, 247, 237)
            $lblLiveState.ForeColor = [System.Drawing.Color]::FromArgb(154, 52, 18)
            $lblLiveState.Text = "⚠ Đang mở $($winsOfVer.Count) cửa sổ $($script:activeProfile.VersionName): $names`nDữ liệu trên đĩa hiện là bản cũ ($modFull). Nếu mở nhiều file, hãy đóng file phụ trước, đóng file chuẩn SAU CÙNG rồi bấm [Làm mới]!"
        }
    }

    $script:confirmedOverwritePath = ""
    $btnBrowse.Add_Click({
            $curPath = $txtDestPath.Text.Trim()
            $initDir = $ToolDir
            $initName = "sketchup_dong_bo_backup.zip"
            if ($curPath) {
                try {
                    $parent = Split-Path -Parent $curPath
                    $leaf = Split-Path -Leaf $curPath
                    if ($parent -and (Test-Path -LiteralPath $parent)) { $initDir = $parent }
                    if ($leaf) { $initName = $leaf }
                }
                catch {}
            }

            $sfd = New-Object System.Windows.Forms.SaveFileDialog
            $sfd.Title = "Chọn vị trí lưu gói sao lưu cấu hình SketchUp (.zip)"
            $sfd.Filter = "SketchUp Sync Backup (*.zip)|*.zip|All Files (*.*)|*.*"
            $sfd.FileName = $initName
            $sfd.InitialDirectory = $initDir
            $sfd.OverwritePrompt = $true
            $sfd.RestoreDirectory = $true

            if ($sfd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK -and -not [string]::IsNullOrWhiteSpace($sfd.FileName)) {
                $txtDestPath.Text = $sfd.FileName
                $script:confirmedOverwritePath = $sfd.FileName
            }
        })

    $btnRefresh.Add_Click({
            $curVer = if ($script:activeProfile) { $script:activeProfile.VersionName } else { "" }
            $freshAll = @(Get-InstalledSketchUpProfiles)
            $freshAct = @($freshAll | Where-Object { $_.HasAnyData })
            if ($freshAct.Count -eq 0) { $freshAct = $freshAll }
            $script:sortedProfiles = @($freshAct | Sort-Object LastModified -Descending)

            $cmbVer.Items.Clear()
            if ($script:sortedProfiles.Count -eq 0) { return }
            $selIdx = 0
            for ($i = 0; $i -lt $script:sortedProfiles.Count; $i++) {
                $p = $script:sortedProfiles[$i]
                $modStr = if ($p.LastModified -gt [datetime]::MinValue) { $p.LastModified.ToString("dd/MM HH:mm:ss") } else { "Mới" }
                [void]$cmbVer.Items.Add("$($p.VersionName) (Lưu đĩa: $modStr)")
                if ($p.VersionName -eq $curVer) { $selIdx = $i }
            }
            $cmbVer.SelectedIndex = $selIdx
            & $updatePreviews
        })

    $cmbVer.Add_SelectedIndexChanged($updatePreviews)
    $btnAll.Add_Click({
            foreach ($ctrl in $itemControls.Values) { $ctrl.CheckBox.Checked = $true }
            & $updateCountLabel
        })
    $btnNone.Add_Click({
            foreach ($ctrl in $itemControls.Values) { $ctrl.CheckBox.Checked = $false }
            & $updateCountLabel
        })
    $btnCancel.Add_Click({
            $form.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
            $form.Close()
        })

    $script:selectedKeys = @()
    $script:targetBackupFile = ""
    $script:incRoamingPlugVal = $true
    $script:extraPlugDirsVal = @()
    $btnSave.Add_Click({
            $chosen = @($itemControls.Values | Where-Object { $_.CheckBox.Checked } | ForEach-Object { $_.Id })
            if ($chosen.Count -eq 0) {
                [System.Windows.Forms.MessageBox]::Show(
                    $form,
                    "Bạn chưa tích chọn hạng mục nào để sao lưu!",
                    "Chưa chọn hạng mục",
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Warning
                )
                return
            }

            $incRoam = $chkIncRoamingPlugins.Checked
            $extraList = @()
            if ($chosen -contains "plugins_files") {
                $exPath = $txtExtraPluginDir.Text.Trim().Trim('"')
                if ($chkIncExtraPlugins.Checked) {
                    if ([string]::IsNullOrWhiteSpace($exPath) -or -not (Test-Path -LiteralPath $exPath)) {
                        [System.Windows.Forms.MessageBox]::Show(
                            $form,
                            "Bạn đã tích [Thêm thư mục plugin ngoài] nhưng đường dẫn chưa hợp lệ.`nVui lòng bấm [Chọn...] để chọn thư mục hoặc bỏ tích tùy chọn này!",
                            "Thư mục plugin ngoài không hợp lệ",
                            [System.Windows.Forms.MessageBoxButtons]::OK,
                            [System.Windows.Forms.MessageBoxIcon]::Warning
                        )
                        return
                    }
                    $extraList = @($exPath)
                }
                $hasRoamFiles = $incRoam -and $script:lastPlugStats -and $script:lastPlugStats.Exists -and ($script:lastPlugStats.FilesCount -gt 0)
                if (-not $hasRoamFiles -and $extraList.Count -eq 0) {
                    [System.Windows.Forms.MessageBox]::Show(
                        $form,
                        "Bạn đã tích [Thư mục Plugins], nhưng Roaming\Plugins đang trống (hoặc bị bỏ chọn) và chưa chọn thư mục plugin ngoài nào!`n`nVui lòng chọn ít nhất 1 nguồn plugin hoặc bỏ tích mục [Thư mục Plugins].",
                        "Chưa có nguồn Thư mục Plugins",
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Warning
                    )
                    return
                }
            }

            $destPath = $txtDestPath.Text.Trim().Trim('"')
            if ([string]::IsNullOrWhiteSpace($destPath)) {
                [System.Windows.Forms.MessageBox]::Show(
                    $form,
                    "Vui lòng chọn hoặc nhập vị trí lưu file sao lưu (.zip)!",
                    "Thiếu vị trí lưu",
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Warning
                )
                return
            }

            if ([System.IO.Path]::GetExtension($destPath).ToLowerInvariant() -ne ".zip") {
                $destPath = $destPath + ".zip"
                $txtDestPath.Text = $destPath
            }

            if ((Test-Path -LiteralPath $destPath) -and ($destPath -ne $script:confirmedOverwritePath)) {
                $ow = [System.Windows.Forms.MessageBox]::Show(
                    $form,
                    "File sao lưu sau đã tồn tại:`n$destPath`n`nBạn có muốn ghi đè bằng bản sao lưu mới không?`n(Bản mới cũng sẽ tự động lưu thêm vào thư mục lich_su_sao_luu.)",
                    "Xác nhận ghi đè file",
                    [System.Windows.Forms.MessageBoxButtons]::YesNo,
                    [System.Windows.Forms.MessageBoxIcon]::Question
                )
                if ($ow -ne [System.Windows.Forms.DialogResult]::Yes) {
                    return
                }
            }

            $script:selectedKeys = $chosen
            $script:targetBackupFile = $destPath
            $script:incRoamingPlugVal = $incRoam
            $script:extraPlugDirsVal = $extraList
            $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
            $form.Close()
        })

    $form.Add_Shown({
            Set-FormForeground $form
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()
            & $updatePreviews
            & $updateCountLabel
        })

    if ($form.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
        $form.Dispose()
        exit 0
    }
    $form.Dispose()

    $targetBackupFile = $script:targetBackupFile
    $historyDir = Join-Path $ToolDir "lich_su_sao_luu"

    # 4. Thực hiện đóng gói sao lưu và hiển thị báo cáo chi tiết
    try {
        [System.Windows.Forms.Cursor]::Current = [System.Windows.Forms.Cursors]::WaitCursor
        $saveResult = Save-SyncBackupPackage `
            -Profile $script:activeProfile `
            -SelectedItems $script:selectedKeys `
            -DestZipPath $targetBackupFile `
            -HistoryDir $historyDir `
            -ApiDir $apiDir `
            -IncludeRoamingPlugins $script:incRoamingPlugVal `
            -ExtraPluginDirs $script:extraPlugDirsVal
        [System.Windows.Forms.Cursor]::Current = [System.Windows.Forms.Cursors]::Default

        $manifest = $saveResult.Manifest
        $sizeText = if ($saveResult.FileSizeBytes -ge 1MB) {
            [Math]::Round($saveResult.FileSizeBytes / 1MB, 2).ToString() + " MB"
        } else {
            [Math]::Round($saveResult.FileSizeBytes / 1KB, 1).ToString() + " KB"
        }
        $catDefs = Get-SyncCategoryDefinitions
        $reportMap = @{}
        foreach ($sr in $saveResult.SectionReports) { $reportMap[$sr.Id] = $sr }

        $savedLines = @()
        $skippedLines = @()
        $savedOkCount = 0
        foreach ($c in $catDefs) {
            if ($script:selectedKeys -contains $c.Id) {
                $sr = $reportMap[$c.Id]
                if ($sr -and $sr.Ok) {
                    $savedOkCount++
                    $savedLines += "  ✓ $($c.Title)"
                    $savedLines += "      Chi tiết: $($sr.Detail)"
                }
                else {
                    $det = if ($sr) { $sr.Detail } else { "Không có dữ liệu" }
                    $savedLines += "  ⚠ $($c.Title)"
                    $savedLines += "      Ghi chú: $det"
                }
            }
            else {
                $skippedLines += "  - $($c.Title)"
            }
        }

        $reportParts = @(
            "ĐÃ SAO LƯU & ĐÓNG GÓI CẤU HÌNH SKETCHUP THÀNH CÔNG!",
            "",
            "1. THÔNG TIN CHUNG:",
            "  • Phiên bản nguồn : $($manifest.source_version)",
            "  • Máy tính / User : $($manifest.machine_name) ($($manifest.windows_user))",
            "  • Thời gian tạo   : $($manifest.created_at)",
            "",
            "2. VỊ TRÍ ĐÃ LƯU FILE:",
            "  • File sao lưu chính : $($saveResult.DestZipPath) ($sizeText)"
        )
        if ($saveResult.HistoryZipPath) {
            $reportParts += "  • Bản dự phòng lịch sử: $($saveResult.HistoryZipPath)"
        }
        $reportParts += @(
            "",
            "3. CÁC HẠNG MỤC ĐÃ ĐÓNG GÓI ($savedOkCount/$($script:selectedKeys.Count) mục có dữ liệu):"
        )
        $reportParts += $savedLines

        if ($skippedLines.Count -gt 0) {
            $reportParts += @(
                "",
                "4. CÁC HẠNG MỤC ĐÃ BỎ TÍCH (KHÔNG SAO LƯU - $($skippedLines.Count) mục):"
            )
            $reportParts += $skippedLines
        }

        $reportParts += @(
            "",
            "-----------------------------------------------------------------------",
            "Khi sang máy tính mới hoặc phiên bản SketchUp khác, chỉ cần chạy",
            "'2_KHOI_PHUC_GIAO_DIEN.bat' và chọn file .zip ở trên để khôi phục!"
        )

        Show-SyncReportDialog `
            -WindowTitle "Báo Cáo Kết Quả Sao Lưu SketchUp (v2.0)" `
            -HeaderTitle "✓ SAO LƯU CẤU HÌNH SKETCHUP THÀNH CÔNG" `
            -HeaderSubTitle "Đã đóng gói $savedOkCount hạng mục từ $($manifest.source_version) ($sizeText)" `
            -HeaderColor ([System.Drawing.Color]::FromArgb(24, 90, 157)) `
            -ReportBody ($reportParts -join "`r`n") `
            -SelectFilePath $saveResult.DestZipPath `
            -OpenButtonText "Mở thư mục lưu file" `
            -IconPath (Join-Path $scriptDir "assets\backup_icon.ico")
    }
    catch {
        [void](Show-SyncMessageBox `
                -Text "Lỗi trong quá trình sao lưu:`n`n$($_.Exception.Message)" `
                -Caption "Sao lưu thất bại" `
                -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) `
                -Icon ([System.Windows.Forms.MessageBoxIcon]::Error))
        exit 1
    }
}
catch {
    [void][System.Windows.Forms.MessageBox]::Show(
        "Lỗi khởi tạo giao diện sao lưu:`n`n$($_.Exception.Message)",
        "Lỗi chương trình sao lưu",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    )
    exit 1
}
