# ==============================================================================
# THƯ VIỆN DÙNG CHUNG: SAO LƯU & KHÔI PHỤC CẤU HÌNH SKETCHUP (v2.0)
# Hỗ trợ: Giao diện (Toolbar/Tray), Shortcuts, Dimension, Text, Units, Template,
#         Cài đặt chung & Cài đặt Plugin (có bảng lựa chọn từng hạng mục)
# ==============================================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# ------------------------------------------------------------------------------
# 1. C# P/INVOKE BRIDGE CHO SKETCHUP C API (SketchUpAPI.dll)
# ------------------------------------------------------------------------------
function Initialize-SkpApiBridge {
    if ("SkpApiBridge" -as [type]) { return $true }

    $code = @"
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

public static class SkpApiBridge {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool SetDllDirectory(string lpPathName);

    [StructLayout(LayoutKind.Sequential)] public struct SUHandle { public IntPtr ptr; }
    [StructLayout(LayoutKind.Sequential)] public struct SUColor { public byte red, green, blue, alpha; }

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern void SUInitialize();
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern void SUTerminate();

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUModelCreateFromFile(out SUHandle model, byte[] file_path);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUModelRelease(ref SUHandle model);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUModelSaveToFile(SUHandle model, byte[] file_path);

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUModelGetOptionsManager(SUHandle model, out SUHandle options_manager);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUOptionsManagerGetOptionsProviderByName(SUHandle om, byte[] name, out SUHandle op);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUOptionsProviderGetNumKeys(SUHandle op, out UIntPtr count);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUOptionsProviderGetKeys(SUHandle op, UIntPtr len, [In, Out] SUHandle[] keys, out UIntPtr count);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUOptionsProviderGetValue(SUHandle op, byte[] key, ref SUHandle val);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUOptionsProviderSetValue(SUHandle op, byte[] key, SUHandle val);

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUModelGetRenderingOptions(SUHandle model, out SUHandle ro);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SURenderingOptionsGetValue(SUHandle ro, byte[] key, ref SUHandle val);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SURenderingOptionsSetValue(SUHandle ro, byte[] key, SUHandle val);

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUModelGetDimensionStyle(SUHandle model, out SUHandle ds);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetFont(SUHandle ds, out SUHandle font);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetArrowType(SUHandle ds, out int arrow_type);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGet3D(SUHandle ds, [MarshalAs(UnmanagedType.I1)] out bool is_3d);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetColor(SUHandle ds, out SUColor color);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetTextColor(SUHandle ds, out SUColor color);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetLineWeight(SUHandle ds, out int lw);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetExtensionLineOffset(SUHandle ds, out int offset);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetExtensionLineOvershoot(SUHandle ds, out int overshoot);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetHideOutOfPlane(SUHandle ds, [MarshalAs(UnmanagedType.I1)] out bool hide);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetHideSmall(SUHandle ds, [MarshalAs(UnmanagedType.I1)] out bool hide);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUDimensionStyleGetShowRadialPrefix(SUHandle ds, [MarshalAs(UnmanagedType.I1)] out bool show);

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUFontGetFaceName(SUHandle font, ref SUHandle name);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUFontGetPointSize(SUHandle font, out UIntPtr pt);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUFontGetBold(SUHandle font, [MarshalAs(UnmanagedType.I1)] out bool bold);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUFontGetItalic(SUHandle font, [MarshalAs(UnmanagedType.I1)] out bool italic);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUFontGetUseWorldSize(SUHandle font, [MarshalAs(UnmanagedType.I1)] out bool uws);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUFontGetWorldSize(SUHandle font, out double ws);

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUStringCreate(out SUHandle str);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUStringRelease(ref SUHandle str);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUStringGetUTF8Length(SUHandle str, out UIntPtr len);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUStringGetUTF8(SUHandle str, UIntPtr bufLen, byte[] buf, out UIntPtr copied);

    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueCreate(out SUHandle tv);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueRelease(ref SUHandle tv);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueGetType(SUHandle tv, out int type);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueGetInt32(SUHandle tv, out int val);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueSetInt32(SUHandle tv, int val);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueGetDouble(SUHandle tv, out double val);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueSetDouble(SUHandle tv, double val);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueGetBool(SUHandle tv, [MarshalAs(UnmanagedType.I1)] out bool val);
    [DllImport("SketchUpAPI.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int SUTypedValueSetBool(SUHandle tv, [MarshalAs(UnmanagedType.I1)] bool val);

    private static byte[] ToUtf8Z(string s) {
        byte[] b = Encoding.UTF8.GetBytes(s);
        byte[] z = new byte[b.Length + 1];
        Array.Copy(b, z, b.Length);
        return z;
    }

    private static string ReadSUString(SUHandle h) {
        UIntPtr len;
        SUStringGetUTF8Length(h, out len);
        int n = (int)len.ToUInt64();
        byte[] buf = new byte[n + 1];
        UIntPtr copied;
        SUStringGetUTF8(h, (UIntPtr)(n + 1), buf, out copied);
        return Encoding.UTF8.GetString(buf, 0, Math.Min(n, (int)copied.ToUInt64()));
    }

    private static object ReadTypedValue(SUHandle tv) {
        int t;
        SUTypedValueGetType(tv, out t);
        if (t == 3) { int v; SUTypedValueGetInt32(tv, out v); return v; }
        if (t == 5) { double v; SUTypedValueGetDouble(tv, out v); return v; }
        if (t == 6) { bool v; SUTypedValueGetBool(tv, out v); return v; }
        return null;
    }

    public static Dictionary<string, object> InspectSkp(string dllDir, string skpPath) {
        SetDllDirectory(dllDir);
        SUInitialize();
        var result = new Dictionary<string, object>();
        SUHandle model = new SUHandle();
        try {
            int res = SUModelCreateFromFile(out model, ToUtf8Z(skpPath));
            if (res != 0) throw new Exception("SUModelCreateFromFile error code: " + res);

            var units = new Dictionary<string, object>();
            SUHandle om, op;
            if (SUModelGetOptionsManager(model, out om) == 0 &&
                SUOptionsManagerGetOptionsProviderByName(om, ToUtf8Z("UnitsOptions"), out op) == 0) {
                UIntPtr nk;
                SUOptionsProviderGetNumKeys(op, out nk);
                int n = (int)nk.ToUInt64();
                SUHandle[] keys = new SUHandle[n];
                for (int i = 0; i < n; i++) SUStringCreate(out keys[i]);
                UIntPtr got;
                SUOptionsProviderGetKeys(op, nk, keys, out got);
                for (int i = 0; i < (int)got.ToUInt64(); i++) {
                    string kn = ReadSUString(keys[i]);
                    SUHandle tv;
                    SUTypedValueCreate(out tv);
                    if (SUOptionsProviderGetValue(op, ToUtf8Z(kn), ref tv) == 0) {
                        object val = ReadTypedValue(tv);
                        if (val != null) units[kn] = val;
                    }
                    SUTypedValueRelease(ref tv);
                }
                for (int i = 0; i < n; i++) SUStringRelease(ref keys[i]);
            }
            result["UnitsOptions"] = units;

            var dim = new Dictionary<string, object>();
            SUHandle ds;
            if (SUModelGetDimensionStyle(model, out ds) == 0) {
                SUHandle font;
                if (SUDimensionStyleGetFont(ds, out font) == 0) {
                    SUHandle fn; SUStringCreate(out fn);
                    SUFontGetFaceName(font, ref fn);
                    dim["FontName"] = ReadSUString(fn);
                    SUStringRelease(ref fn);
                    UIntPtr pt; SUFontGetPointSize(font, out pt);
                    dim["FontPointSize"] = (int)pt.ToUInt64();
                    bool b, it, uws; double ws;
                    SUFontGetBold(font, out b); dim["FontBold"] = b;
                    SUFontGetItalic(font, out it); dim["FontItalic"] = it;
                    SUFontGetUseWorldSize(font, out uws); dim["FontUseWorldSize"] = uws;
                    SUFontGetWorldSize(font, out ws); dim["FontWorldSize"] = ws;
                }
                int arr; SUDimensionStyleGetArrowType(ds, out arr); dim["ArrowType"] = arr;
                bool is3d; SUDimensionStyleGet3D(ds, out is3d); dim["Is3D"] = is3d;
                SUColor col, tcol;
                SUDimensionStyleGetColor(ds, out col); dim["Color"] = string.Format("{0},{1},{2}", col.red, col.green, col.blue);
                SUDimensionStyleGetTextColor(ds, out tcol); dim["TextColor"] = string.Format("{0},{1},{2}", tcol.red, tcol.green, tcol.blue);
                int lw, off, ovs;
                SUDimensionStyleGetLineWeight(ds, out lw); dim["LineWeight"] = lw;
                SUDimensionStyleGetExtensionLineOffset(ds, out off); dim["ExtensionLineOffset"] = off;
                SUDimensionStyleGetExtensionLineOvershoot(ds, out ovs); dim["ExtensionLineOvershoot"] = ovs;
                bool ho, hs, sr;
                SUDimensionStyleGetHideOutOfPlane(ds, out ho); dim["HideOutOfPlane"] = ho;
                SUDimensionStyleGetHideSmall(ds, out hs); dim["HideSmall"] = hs;
                SUDimensionStyleGetShowRadialPrefix(ds, out sr); dim["ShowRadialPrefix"] = sr;
            }
            SUHandle ro;
            if (SUModelGetRenderingOptions(model, out ro) == 0) {
                foreach (string rk in new[] { "DisplayDims", "DisplayText" }) {
                    SUHandle tv; SUTypedValueCreate(out tv);
                    if (SURenderingOptionsGetValue(ro, ToUtf8Z(rk), ref tv) == 0) {
                        bool bv; SUTypedValueGetBool(tv, out bv);
                        dim[rk] = bv;
                    }
                    SUTypedValueRelease(ref tv);
                }
            }
            result["DimensionAndText"] = dim;
        } finally {
            if (model.ptr != IntPtr.Zero) SUModelRelease(ref model);
            SUTerminate();
        }
        return result;
    }

    public static void ApplySkpSettings(
        string dllDir,
        string skpPath,
        Dictionary<string, object> unitsOptions,
        int displayDimsFlag,
        int displayTextFlag
    ) {
        SetDllDirectory(dllDir);
        SUInitialize();
        SUHandle model = new SUHandle();
        string tmpOut = skpPath + ".tmp_save.skp";
        try {
            int res = SUModelCreateFromFile(out model, ToUtf8Z(skpPath));
            if (res != 0) throw new Exception("SUModelCreateFromFile error code: " + res);

            if (unitsOptions != null && unitsOptions.Count > 0) {
                SUHandle om, op;
                if (SUModelGetOptionsManager(model, out om) == 0 &&
                    SUOptionsManagerGetOptionsProviderByName(om, ToUtf8Z("UnitsOptions"), out op) == 0) {
                    foreach (var kv in unitsOptions) {
                        if (kv.Value == null) continue;
                        SUHandle curTv; SUTypedValueCreate(out curTv);
                        int curType = 0;
                        if (SUOptionsProviderGetValue(op, ToUtf8Z(kv.Key), ref curTv) == 0) {
                            SUTypedValueGetType(curTv, out curType);
                        }
                        SUTypedValueRelease(ref curTv);

                        SUHandle newTv; SUTypedValueCreate(out newTv);
                        bool shouldSet = true;
                        if (curType == 6 || kv.Value is bool) {
                            SUTypedValueSetBool(newTv, Convert.ToBoolean(kv.Value));
                        } else if (curType == 5 || kv.Value is double || kv.Value is float || (kv.Key == "LengthSnapLength" || kv.Key == "SnapAngle")) {
                            SUTypedValueSetDouble(newTv, Convert.ToDouble(kv.Value));
                        } else if (curType == 3 || kv.Value is int || kv.Value is long) {
                            SUTypedValueSetInt32(newTv, Convert.ToInt32(kv.Value));
                        } else if (kv.Value is decimal) {
                            double dv = Convert.ToDouble(kv.Value);
                            if (Math.Abs(dv - Math.Truncate(dv)) > 1e-9) {
                                SUTypedValueSetDouble(newTv, dv);
                            } else {
                                SUTypedValueSetInt32(newTv, Convert.ToInt32(kv.Value));
                            }
                        } else {
                            shouldSet = false;
                        }
                        if (shouldSet) {
                            SUOptionsProviderSetValue(op, ToUtf8Z(kv.Key), newTv);
                        }
                        SUTypedValueRelease(ref newTv);
                    }
                }
            }

            if (displayDimsFlag >= 0 || displayTextFlag >= 0) {
                SUHandle ro;
                if (SUModelGetRenderingOptions(model, out ro) == 0) {
                    if (displayDimsFlag >= 0) {
                        SUHandle tv; SUTypedValueCreate(out tv);
                        SUTypedValueSetBool(tv, displayDimsFlag > 0);
                        SURenderingOptionsSetValue(ro, ToUtf8Z("DisplayDims"), tv);
                        SUTypedValueRelease(ref tv);
                    }
                    if (displayTextFlag >= 0) {
                        SUHandle tv; SUTypedValueCreate(out tv);
                        SUTypedValueSetBool(tv, displayTextFlag > 0);
                        SURenderingOptionsSetValue(ro, ToUtf8Z("DisplayText"), tv);
                        SUTypedValueRelease(ref tv);
                    }
                }
            }

            if (File.Exists(tmpOut)) File.Delete(tmpOut);
            int saveRes = SUModelSaveToFile(model, ToUtf8Z(tmpOut));
            if (saveRes != 0 || !File.Exists(tmpOut)) {
                throw new Exception("SUModelSaveToFile error code: " + saveRes);
            }
        } finally {
            if (model.ptr != IntPtr.Zero) SUModelRelease(ref model);
            SUTerminate();
        }

        if (File.Exists(tmpOut)) {
            FileInfo fi = new FileInfo(tmpOut);
            if (fi.Length > 1024) {
                File.Copy(tmpOut, skpPath, true);
            }
            File.Delete(tmpOut);
        }
    }
}
"@
    try {
        Add-Type -TypeDefinition $code -Language CSharp
        return $true
    }
    catch {
        return $false
    }
}

function Find-SketchUpApiDir {
    $candidates = New-Object System.Collections.Generic.List[string]

    # 1. Registry Uninstall & SketchUp keys
    foreach ($regRoot in @(
            "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
            "HKLM:\SOFTWARE\SketchUp\*"
        )) {
        try {
            Get-ItemProperty $regRoot -ErrorAction SilentlyContinue | ForEach-Object {
                $loc = $_.InstallLocation
                if (-not $loc) { $loc = $_.'(default)' }
                if ($loc -and ($loc -match "SketchUp" -or $_.DisplayName -match "SketchUp")) {
                    $cleanLoc = $loc.Trim().TrimEnd('\', '/')
                    if ($cleanLoc) {
                        $candidates.Add((Join-Path $cleanLoc "SketchUp"))
                        $candidates.Add($cleanLoc)
                    }
                }
            }
        }
        catch {}
    }

    # 2. App Paths
    try {
        $appPath = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\SketchUp.exe" -ErrorAction SilentlyContinue).'(default)'
        if ($appPath) {
            $candidates.Add((Split-Path -Parent $appPath))
        }
    }
    catch {}

    # 3. Standard paths (newest versions first)
    foreach ($yr in @("2026", "2025", "2024", "2023")) {
        $candidates.Add("C:\Program Files\SketchUp\SketchUp $yr\SketchUp")
        $candidates.Add("C:\Program Files\SketchUp\SketchUp $yr")
        $candidates.Add("D:\Setup\Sketchup\Sketchup$yr")
        $candidates.Add("D:\Setup\Sketchup\Sketchup$yr\SketchUp")
    }

    $valid = @()
    foreach ($dir in ($candidates | Select-Object -Unique)) {
        if ($dir -and (Test-Path (Join-Path $dir "SketchUpAPI.dll"))) {
            $verScore = 0
            if ($dir -match "20(\d{2})") { $verScore = [int]$matches[1] }
            $valid += [PSCustomObject]@{ Dir = $dir; Score = $verScore }
        }
    }

    if ($valid.Count -gt 0) {
        return ($valid | Sort-Object Score -Descending)[0].Dir
    }
    return $null
}

# ------------------------------------------------------------------------------
# 2. JSON HELPERS (UTF-8 KHÔNG BOM, AN TOÀN PS 5.1)
# ------------------------------------------------------------------------------
function Read-JsonSafe {
    param([string]$Path, [switch]$IgnoreParseError)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
    try {
        return ($raw | ConvertFrom-Json)
    }
    catch {
        if ($IgnoreParseError) { return $null }
        throw
    }
}

function Write-JsonNoBom {
    param([string]$Path, $Object)
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $json = $Object | ConvertTo-Json -Depth 20
    [System.IO.File]::WriteAllText($Path, $json, $script:Utf8NoBom)
}

function Set-JsonProp {
    param($Obj, [string]$Name, $Value)
    if ($null -eq $Obj) { return }
    Add-Member -InputObject $Obj -MemberType NoteProperty -Name $Name -Value $Value -Force
}

function Remove-JsonProp {
    param($Obj, [string]$Name)
    if ($null -eq $Obj) { return }
    if ($Obj.PSObject.Properties[$Name]) {
        $Obj.PSObject.Properties.Remove($Name) | Out-Null
    }
}

function Get-OrCreateJsonChild {
    param($ParentObj, [string]$Name)
    $prop = $ParentObj.PSObject.Properties[$Name]
    if ($null -eq $prop -or $null -eq $prop.Value) {
        $child = New-Object PSObject
        Set-JsonProp $ParentObj $Name $child
        return $child
    }
    return $prop.Value
}

function Get-JsonPropNames {
    param($Obj)
    if ($null -eq $Obj) { return @() }
    return @($Obj.PSObject.Properties | ForEach-Object { $_.Name })
}

function Clone-JsonObject {
    param($Obj)
    if ($null -eq $Obj) { return (New-Object PSObject) }
    return (($Obj | ConvertTo-Json -Depth 20) | ConvertFrom-Json)
}

# ------------------------------------------------------------------------------
# 3. PHÁT HIỆN CÁC PHIÊN BẢN SKETCHUP & PHÂN LOẠI KHÓA CẤU HÌNH
# ------------------------------------------------------------------------------
function Get-InstalledSketchUpVersionsMap {
    $installed = @{}
    foreach ($regRoot in @(
            "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
            "HKLM:\SOFTWARE\SketchUp\*"
        )) {
        try {
            Get-ItemProperty $regRoot -ErrorAction SilentlyContinue | ForEach-Object {
                $dn = [string]$_.DisplayName
                $loc = [string]$_.InstallLocation
                if ($dn -match "SketchUp\s*(20\d{2})") {
                    $installed["SketchUp $($matches[1])"] = $true
                }
                elseif ($loc -match "SketchUp\s*(20\d{2})") {
                    $installed["SketchUp $($matches[1])"] = $true
                }
            }
        }
        catch {}
    }

    foreach ($yr in @("2026", "2025", "2024", "2023", "2022")) {
        $verName = "SketchUp $yr"
        foreach ($probe in @(
                "C:\Program Files\SketchUp\SketchUp $yr\SketchUp\SketchUp.exe",
                "C:\Program Files\SketchUp\SketchUp $yr\SketchUp.exe",
                "D:\Setup\Sketchup\Sketchup$yr\SketchUp.exe",
                "D:\Setup\Sketchup\Sketchup$yr\SketchUp\SketchUp.exe"
            )) {
            if (Test-Path -LiteralPath $probe) {
                $installed[$verName] = $true
            }
        }
    }
    return $installed
}

function Get-InstalledSketchUpProfiles {
    $localBase = Join-Path $env:LOCALAPPDATA "SketchUp"
    $roamingBase = Join-Path $env:APPDATA "SketchUp"
    $installedMap = Get-InstalledSketchUpVersionsMap
    $versionSet = New-Object System.Collections.Generic.HashSet[string]

    foreach ($iv in $installedMap.Keys) {
        [void]$versionSet.Add($iv)
    }
    foreach ($base in @($localBase, $roamingBase)) {
        if (Test-Path -LiteralPath $base) {
            Get-ChildItem -Path $base -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match "^SketchUp 20\d{2}$" } | ForEach-Object {
                [void]$versionSet.Add($_.Name)
            }
        }
    }

    $profiles = @()
    foreach ($verName in ($versionSet | Sort-Object -Descending)) {
        $yearNum = ""
        if ($verName -match "20(\d{2})") { $yearNum = $matches[1] }

        $localDir = Join-Path (Join-Path $localBase $verName) "SketchUp"
        $roamingDir = Join-Path (Join-Path $roamingBase $verName) "SketchUp"
        $privPath = Join-Path $localDir "PrivatePreferences.json"
        $sharedPath = Join-Path $roamingDir "SharedPreferences.json"
        $templatesDir = Join-Path $roamingDir "Templates"

        $privObj = Read-JsonSafe $privPath -IgnoreParseError
        $sharedObj = Read-JsonSafe $sharedPath -IgnoreParseError
        $tco = if ($privObj -and $privObj.PSObject.Properties["This Computer Only"]) { $privObj."This Computer Only" } else { $null }

        if ($tco -and $tco.PSObject.Properties["File Locations"] -and $tco."File Locations".PSObject.Properties["Templates"]) {
            $cfgTdir = [string]$tco."File Locations".Templates
            $cfgTdir = $cfgTdir.Trim().TrimEnd('\', '/')
            if ($cfgTdir -and (Test-Path -LiteralPath $cfgTdir)) {
                $templatesDir = $cfgTdir
            }
        }

        $defTplPath = ""
        $defTplKey = "DefaultTemplate$yearNum"
        if ($tco -and $tco.PSObject.Properties["Preferences"] -and $tco.Preferences.PSObject.Properties[$defTplKey]) {
            $defTplPath = ([string]$tco.Preferences.$defTplKey).Replace('/', '\')
        }
        $defTplName = if ($defTplPath) { [System.IO.Path]::GetFileName($defTplPath) } else { "" }

        $tplFiles = @()
        if (Test-Path -LiteralPath $templatesDir) {
            $tplFiles = @(Get-ChildItem -Path $templatesDir -Filter "*.skp" -File -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
        }
        if (-not $defTplPath -or -not (Test-Path -LiteralPath $defTplPath)) {
            if ($defTplName -and (Test-Path -LiteralPath (Join-Path $templatesDir $defTplName))) {
                $defTplPath = Join-Path $templatesDir $defTplName
            }
            elseif ($tplFiles.Count -gt 0) {
                $defTplPath = Join-Path $templatesDir $tplFiles[0]
                if (-not $defTplName) { $defTplName = $tplFiles[0] }
            }
        }

        $shortcutsCount = 0
        if ($sharedObj -and $sharedObj.PSObject.Properties["Windows Only"] -and $sharedObj."Windows Only".PSObject.Properties["Settings"]) {
            $settings = $sharedObj."Windows Only".Settings
            $scKeys = @(Get-JsonPropNames $settings | Where-Object { $_ -match "^Shortcut_\d+$" })
            $shortcutsCount = $scKeys.Count
        }

        $lastMod = [datetime]::MinValue
        if (Test-Path -LiteralPath $privPath) {
            $lm = (Get-Item -LiteralPath $privPath).LastWriteTime
            if ($lm -gt $lastMod) { $lastMod = $lm }
        }
        if (Test-Path -LiteralPath $sharedPath) {
            $lm = (Get-Item -LiteralPath $sharedPath).LastWriteTime
            if ($lm -gt $lastMod) { $lastMod = $lm }
        }

        $hasData = ((Test-Path -LiteralPath $privPath) -or (Test-Path -LiteralPath $sharedPath) -or ($tplFiles.Count -gt 0))
        $isInstalled = $installedMap.ContainsKey($verName)
        if (-not $hasData -and -not $isInstalled) { continue }

        $statusLabel = if ($hasData) { "có cấu hình" } else { "đã cài, chưa chạy" }

        $pluginsDir = Join-Path $roamingDir "Plugins"

        $profiles += [PSCustomObject]@{
            VersionName         = $verName
            YearNum             = $yearNum
            LocalDir            = $localDir
            RoamingDir          = $roamingDir
            PluginsDir          = $pluginsDir
            PrivatePrefPath     = $privPath
            SharedPrefPath      = $sharedPath
            TemplatesDir        = $templatesDir
            DefaultTemplatePath = $defTplPath
            DefaultTemplateName = $defTplName
            TemplateFiles       = $tplFiles
            ShortcutsCount      = $shortcutsCount
            HasPrivatePref      = (Test-Path -LiteralPath $privPath)
            HasSharedPref       = (Test-Path -LiteralPath $sharedPath)
            HasAnyData          = $hasData
            IsInstalled         = $isInstalled
            StatusLabel         = $statusLabel
            LastModified        = $lastMod
        }
    }

    return $profiles
}

function Test-IsUiLayoutKey {
    param([string]$Key)
    $exactUi = @(
        "MainWindow", "MainFrame", "ToolbarSettings", "ToolBarCustomize", "StatusBarState",
        "ChooseColorDlg", "ComponentCreateDlg", "ModelInfoDlg", "PrefsPS", "RubyConsoleDlg",
        "ScreenImageCreate", "SectionToolDlg", "WatermarkDlg", "WelcomeDialog",
        "ExtensionErrorsDialog", "ExtensionManagerDialogQt", "LibraryManagerDlg", "ModalEditMaterialDlg"
    )
    if ($exactUi -contains $Key) { return $true }
    if ($Key.StartsWith("QtRubyWorkspace\")) { return $true }
    if ($Key.StartsWith("Workspace\")) { return $true }
    if ($Key.StartsWith("WebCommonDialog_")) { return $true }
    if ($Key.StartsWith("WebDialog_")) { return $true }
    return $false
}

function Test-IsSystemExcludedKey {
    param([string]$Key)
    $excluded = @(
        "Application", "AutoUpdate", "RecentFiles", "OpenedTimeForLocalRecentFiles",
        "Common", "ExpirationDays", "SCF", "su_extension_migrator",
        "File Locations", "Preferences", "RecentTemplates", "ThreeDTextDlg"
    )
    return ($excluded -contains $Key)
}

function Get-DictOrPropValue {
    param($Obj, [string]$Key, $Default = $null)
    if ($null -eq $Obj) { return $Default }
    if ($Obj -is [System.Collections.IDictionary]) {
        if ($Obj.Keys -contains $Key) { return $Obj[$Key] }
        return $Default
    }
    if ($Obj.PSObject.Properties[$Key]) {
        return $Obj.$Key
    }
    return $Default
}

function Format-UnitsSummary {
    param($UnitsObj)
    if ($null -eq $UnitsObj) { return "Chưa đọc được (cần Template .skp hoặc SketchUpAPI.dll)" }
    $unitMap = @{ 0 = "Inches"; 1 = "Feet"; 2 = "Millimeters (mm)"; 3 = "Centimeters (cm)"; 4 = "Meters (m)"; 5 = "Yards" }
    $fmtMap = @{ 0 = "Decimal"; 1 = "Architectural"; 2 = "Engineering"; 3 = "Fractional" }

    $uCode = [int](Get-DictOrPropValue $UnitsObj "LengthUnit" -1)
    $fCode = [int](Get-DictOrPropValue $UnitsObj "LengthFormat" -1)
    $prec = [int](Get-DictOrPropValue $UnitsObj "LengthPrecision" 0)
    $snapEn = [bool](Get-DictOrPropValue $UnitsObj "LengthSnapEnabled" $false)
    $snapIn = [double](Get-DictOrPropValue $UnitsObj "LengthSnapLength" 0.0)

    $uStr = if ($unitMap.ContainsKey($uCode)) { $unitMap[$uCode] } else { "Mã $uCode" }
    $fStr = if ($fmtMap.ContainsKey($fCode)) { $fmtMap[$fCode] } else { "Fmt $fCode" }
    $precSample = if ($prec -le 0) { "0" } else { "0." + ("0" * $prec) }

    $snapText = "Tắt Snap"
    if ($snapEn) {
        if ($uCode -eq 2) { $snapText = "Snap: $([Math]::Round($snapIn * 25.4, 3)) mm" }
        elseif ($uCode -eq 3) { $snapText = "Snap: $([Math]::Round($snapIn * 2.54, 3)) cm" }
        elseif ($uCode -eq 4) { $snapText = "Snap: $([Math]::Round($snapIn * 0.0254, 4)) m" }
        else { $snapText = "Snap: $([Math]::Round($snapIn, 4)) in" }
    }
    return "$uStr | $fStr ($precSample) | $snapText"
}

function Format-DimensionSummary {
    param($DimObj)
    if ($null -eq $DimObj) { return "Theo Template .skp" }
    $arrowMap = @{ 0 = "None"; 1 = "Slash"; 2 = "Dot"; 3 = "Closed Arrow"; 4 = "Open Arrow" }

    $fn = Get-DictOrPropValue $DimObj "FontName" "?"
    $pt = Get-DictOrPropValue $DimObj "FontPointSize" "?"
    $arr = [int](Get-DictOrPropValue $DimObj "ArrowType" -1)
    $arrStr = if ($arrowMap.ContainsKey($arr)) { $arrowMap[$arr] } else { "Kiểu $arr" }
    $col = Get-DictOrPropValue $DimObj "Color" ""
    return "Font: $fn ${pt}pt | Mũi tên: $arrStr | Màu: ($col)"
}

function Format-TextSummary {
    param($ThreeDTextObj, $DisplayTextVal)
    $parts = @()
    if ($ThreeDTextObj) {
        $fn = if ($ThreeDTextObj.PSObject.Properties["FaceName"]) { $ThreeDTextObj.FaceName } else { "?" }
        $ht = if ($ThreeDTextObj.PSObject.Properties["Height"]) { $ThreeDTextObj.Height } else { "?" }
        $bd = if ($ThreeDTextObj.PSObject.Properties["Bold"] -and $ThreeDTextObj.Bold) { "Bold" } else { "Regular" }
        $parts += "3D Text: $fn (H=$ht, $bd)"
    }
    if ($null -ne $DisplayTextVal) {
        $parts += "Hiển thị Text: " + $(if ($DisplayTextVal) { "Bật" } else { "Tắt" })
    }
    if ($parts.Count -eq 0) { return "Theo Template .skp & ThreeDText" }
    return ($parts -join " | ")
}

function Get-DirectoryStatsSafe {
    param([string]$DirPath)
    $result = [PSCustomObject]@{
        Exists     = $false
        TopItems   = 0
        FilesCount = 0
        SizeBytes  = [long]0
        SizeMB     = 0.0
    }
    if (-not $DirPath -or -not (Test-Path -LiteralPath $DirPath)) { return $result }
    $result.Exists = $true
    try {
        $result.TopItems = @(Get-ChildItem -LiteralPath $DirPath -Force -ErrorAction SilentlyContinue).Count
        $di = New-Object System.IO.DirectoryInfo($DirPath)
        $files = $di.GetFiles("*", [System.IO.SearchOption]::AllDirectories)
        $cnt = 0
        [long]$sum = 0
        foreach ($f in $files) {
            $ln = $f.Name.ToLowerInvariant()
            if ($ln -eq "thumbs.db" -or $ln -eq "desktop.ini") { continue }
            $cnt++
            $sum += $f.Length
        }
        $result.FilesCount = $cnt
        $result.SizeBytes = $sum
        $result.SizeMB = [Math]::Round($sum / 1MB, 1)
    } catch {}
    return $result
}

function Copy-DirectoryContentsSafe {
    param(
        [string]$SourceDir,
        [string]$DestDir
    )
    $copiedFiles = 0
    [long]$copiedBytes = 0
    $failedFiles = New-Object System.Collections.Generic.List[string]

    if (-not $SourceDir -or -not (Test-Path -LiteralPath $SourceDir)) {
        return [PSCustomObject]@{ CopiedFiles = 0; CopiedBytes = [long]0; FailedFiles = @() }
    }
    if (-not (Test-Path -LiteralPath $DestDir)) {
        New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
    }

    $srcRoot = (Get-Item -LiteralPath $SourceDir).FullName.TrimEnd('\', '/')
    $di = New-Object System.IO.DirectoryInfo($srcRoot)
    foreach ($sub in $di.GetDirectories("*", [System.IO.SearchOption]::AllDirectories)) {
        $rel = $sub.FullName.Substring($srcRoot.Length).TrimStart('\', '/')
        if (-not $rel) { continue }
        $seg0 = ($rel -split '[\\/]')[0]
        if ($seg0 -eq ".git" -or $seg0 -eq "__pycache__") { continue }
        $targetSub = Join-Path $DestDir $rel
        if (-not (Test-Path -LiteralPath $targetSub)) {
            try { New-Item -ItemType Directory -Path $targetSub -Force | Out-Null } catch {}
        }
    }

    foreach ($f in $di.GetFiles("*", [System.IO.SearchOption]::AllDirectories)) {
        $ln = $f.Name.ToLowerInvariant()
        if ($ln -eq "thumbs.db" -or $ln -eq "desktop.ini" -or $ln.EndsWith(".tmp")) { continue }
        $rel = $f.FullName.Substring($srcRoot.Length).TrimStart('\', '/')
        $seg0 = ($rel -split '[\\/]')[0]
        if ($seg0 -eq ".git" -or $seg0 -eq "__pycache__") { continue }
        $destFile = Join-Path $DestDir $rel
        $destParent = Split-Path -Parent $destFile
        try {
            if ($destParent -and -not (Test-Path -LiteralPath $destParent)) {
                New-Item -ItemType Directory -Path $destParent -Force | Out-Null
            }
            [System.IO.File]::Copy($f.FullName, $destFile, $true)
            $copiedFiles++
            $copiedBytes += $f.Length
        } catch {
            $failedFiles.Add($rel)
        }
    }

    return [PSCustomObject]@{
        CopiedFiles = $copiedFiles
        CopiedBytes = $copiedBytes
        FailedFiles = @($failedFiles)
    }
}

function Get-ProfilePreviewInfo {
    param($Profile, [string]$ApiDir)

    $privObj = Read-JsonSafe $Profile.PrivatePrefPath
    $sharedObj = Read-JsonSafe $Profile.SharedPrefPath
    $tco = if ($privObj -and $privObj.PSObject.Properties["This Computer Only"]) { $privObj."This Computer Only" } else { $null }

    $tbCount = 0; $trayCount = 0; $pluginCount = 0
    if ($tco) {
        foreach ($k in (Get-JsonPropNames $tco)) {
            if ($k -match "^QtRubyWorkspace\\(ToolbarsUser-Bar|RubyToolBar-)") { $tbCount++ }
            elseif ($k -match "^Workspace\\Trays\\Tray-\d+$") { $trayCount++ }
            elseif (-not (Test-IsUiLayoutKey $k) -and -not (Test-IsSystemExcludedKey $k)) { $pluginCount++ }
        }
    }

    $skpInfo = $null
    if ($ApiDir -and $Profile.DefaultTemplatePath -and (Test-Path -LiteralPath $Profile.DefaultTemplatePath)) {
        if (Initialize-SkpApiBridge) {
            try {
                $skpInfo = [SkpApiBridge]::InspectSkp($ApiDir, $Profile.DefaultTemplatePath)
            }
            catch {}
        }
    }

    $threeDText = $null
    $genStr = "AutoSave / Chuột / Xuất ảnh"
    if ($sharedObj -and $sharedObj.PSObject.Properties["Shared for All Computers"]) {
        $sfc = $sharedObj."Shared for All Computers"
        if ($sfc.PSObject.Properties["ThreeDText"]) { $threeDText = $sfc.ThreeDText }
        if ($sfc.PSObject.Properties["Preferences"]) {
            $p = $sfc.Preferences
            $as = if ($p.PSObject.Properties["AutoSave"] -and $p.AutoSave) { "$($p.AutoSaveFreq) phút" } else { "Tắt" }
            $cs = if ($p.PSObject.Properties["ClickStyle"]) { $p.ClickStyle } else { "-" }
            $ch = if ($p.PSObject.Properties["DisplayCrosshairs"] -and $p.DisplayCrosshairs) { "Bật" } else { "Tắt" }
            $genStr = "AutoSave: $as | ClickStyle: $cs | Crosshairs: $ch"
        }
    }

    $dispText = $null
    if ($skpInfo -and $skpInfo["DimensionAndText"] -and $skpInfo["DimensionAndText"].ContainsKey("DisplayText")) {
        $dispText = $skpInfo["DimensionAndText"]["DisplayText"]
    }

    $tplSummary = if ($Profile.TemplateFiles.Count -gt 0) {
        $defName = if ($Profile.DefaultTemplateName) { $Profile.DefaultTemplateName } else { "(chưa đặt mặc định)" }
        "Mặc định: $defName ($($Profile.TemplateFiles.Count) file .skp)"
    }
    else {
        "Không có file .skp trong thư mục Templates"
    }

    $plugDirStats = Get-DirectoryStatsSafe $Profile.PluginsDir
    $plugFilesSummary = if ($plugDirStats.Exists -and $plugDirStats.FilesCount -gt 0) {
        "Roaming\Plugins: $($plugDirStats.TopItems) mục ($($plugDirStats.FilesCount) file, $($plugDirStats.SizeMB) MB) • có thể chọn thêm thư mục ngoài"
    } else {
        "Chưa có file trong Roaming\Plugins • có thể chọn thư mục plugin ngoài ở bên dưới"
    }

    return @{
        SkpInfo          = $skpInfo
        PluginsDirStats  = $plugDirStats
        Summaries = @{
            ui_layout     = if ($Profile.HasPrivatePref) { "$tbCount mục Toolbar + $trayCount khay Tray" } else { "Chưa có PrivatePreferences.json" }
            shortcuts     = if ($Profile.HasSharedPref) { "$($Profile.ShortcutsCount) phím tắt đã thiết lập" } else { "Chưa có SharedPreferences.json" }
            dimension     = if ($skpInfo) { Format-DimensionSummary $skpInfo["DimensionAndText"] } else { "Đọc từ Template: $($Profile.DefaultTemplateName)" }
            text          = Format-TextSummary $threeDText $dispText
            units         = if ($skpInfo) { Format-UnitsSummary $skpInfo["UnitsOptions"] } else { "Đọc từ Template + STL/Print Units" }
            template      = $tplSummary
            general_prefs = $genStr
            plugin_prefs  = "$pluginCount nhóm cấu hình Plugin & Extensions"
            plugins_files = $plugFilesSummary
        }
    }
}

# ------------------------------------------------------------------------------
# 4. ĐÓNG GÓI SAO LƯU (.ZIP)
# ------------------------------------------------------------------------------
function Save-SyncBackupPackage {
    param(
        $Profile,
        [string[]]$SelectedItems,
        [string]$DestZipPath,
        [string]$HistoryDir,
        [string]$ApiDir,
        [bool]$IncludeRoamingPlugins = $true,
        [string[]]$ExtraPluginDirs = @()
    )

    $privObj = Read-JsonSafe $Profile.PrivatePrefPath
    $sharedObj = Read-JsonSafe $Profile.SharedPrefPath
    $tco = if ($privObj -and $privObj.PSObject.Properties["This Computer Only"]) { $privObj."This Computer Only" } else { $null }
    $sfc = if ($sharedObj -and $sharedObj.PSObject.Properties["Shared for All Computers"]) { $sharedObj."Shared for All Computers" } else { $null }
    $winOnly = if ($sharedObj -and $sharedObj.PSObject.Properties["Windows Only"]) { $sharedObj."Windows Only" } else { $null }

    $preview = Get-ProfilePreviewInfo -Profile $Profile -ApiDir $ApiDir
    $skpInfo = $preview.SkpInfo

    $stageDir = Join-Path $env:TEMP ("su_sync_stage_" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null
    $savedSections = New-Object System.Collections.Generic.List[string]
    $sectionReports = New-Object System.Collections.Generic.List[PSObject]

    try {
        # 1. ui_layout
        if ($SelectedItems -contains "ui_layout") {
            $uiCount = 0
            if ($tco) {
                $uiObj = New-Object PSObject
                foreach ($k in (Get-JsonPropNames $tco)) {
                    if (Test-IsUiLayoutKey $k) {
                        Set-JsonProp $uiObj $k $tco.$k
                        $uiCount++
                    }
                }
                if ($uiCount -gt 0) {
                    Write-JsonNoBom (Join-Path $stageDir "ui_layout.json") $uiObj
                    $savedSections.Add("ui_layout")
                    $sectionReports.Add([PSCustomObject]@{ Id = "ui_layout"; Ok = $true; Detail = $preview.Summaries["ui_layout"] })
                }
                else {
                    $sectionReports.Add([PSCustomObject]@{ Id = "ui_layout"; Ok = $false; Detail = "Không tìm thấy khóa giao diện trong PrivatePreferences.json" })
                }
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "ui_layout"; Ok = $false; Detail = "Chưa có PrivatePreferences.json" })
            }
        }

        # 2. plugin_prefs
        if ($SelectedItems -contains "plugin_prefs") {
            $plugCount = 0
            if ($tco) {
                $plugObj = New-Object PSObject
                foreach ($k in (Get-JsonPropNames $tco)) {
                    if (-not (Test-IsUiLayoutKey $k) -and -not (Test-IsSystemExcludedKey $k)) {
                        Set-JsonProp $plugObj $k $tco.$k
                        $plugCount++
                    }
                }
                if ($plugCount -gt 0) {
                    Write-JsonNoBom (Join-Path $stageDir "plugin_prefs.json") $plugObj
                    $savedSections.Add("plugin_prefs")
                    $sectionReports.Add([PSCustomObject]@{ Id = "plugin_prefs"; Ok = $true; Detail = $preview.Summaries["plugin_prefs"] })
                }
                else {
                    $sectionReports.Add([PSCustomObject]@{ Id = "plugin_prefs"; Ok = $false; Detail = "Không có nhóm cấu hình plugin nào" })
                }
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "plugin_prefs"; Ok = $false; Detail = "Chưa có PrivatePreferences.json" })
            }
        }

        # 3. shortcuts
        if ($SelectedItems -contains "shortcuts") {
            if ($sharedObj) {
                $scData = New-Object PSObject
                if ($winOnly -and $winOnly.PSObject.Properties["Settings"]) {
                    Set-JsonProp $scData "Settings" $winOnly.Settings
                }
                if ($sfc) {
                    if ($sfc.PSObject.Properties["ExportPrefOptions"]) { Set-JsonProp $scData "ExportPrefOptions" $sfc.ExportPrefOptions }
                    if ($sfc.PSObject.Properties["ImportPrefOptions"]) { Set-JsonProp $scData "ImportPrefOptions" $sfc.ImportPrefOptions }
                }
                if ((Get-JsonPropNames $scData).Count -gt 0) {
                    Write-JsonNoBom (Join-Path $stageDir "shortcuts.json") $scData
                    $savedSections.Add("shortcuts")
                    $sectionReports.Add([PSCustomObject]@{ Id = "shortcuts"; Ok = $true; Detail = $preview.Summaries["shortcuts"] })
                }
                else {
                    $sectionReports.Add([PSCustomObject]@{ Id = "shortcuts"; Ok = $false; Detail = "Chưa có dữ liệu phím tắt trong SharedPreferences.json" })
                }
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "shortcuts"; Ok = $false; Detail = "Chưa có SharedPreferences.json" })
            }
        }

        # 4. units
        if ($SelectedItems -contains "units") {
            $unitsData = New-Object PSObject
            if ($skpInfo -and $skpInfo["UnitsOptions"]) {
                $uo = New-Object PSObject
                foreach ($kv in $skpInfo["UnitsOptions"].GetEnumerator()) {
                    Set-JsonProp $uo $kv.Key $kv.Value
                }
                if ((Get-JsonPropNames $uo).Count -gt 0) {
                    Set-JsonProp $unitsData "UnitsOptions" $uo
                }
            }
            if ($sfc) {
                if ($sfc.PSObject.Properties["STL Exporter"]) { Set-JsonProp $unitsData "STL Exporter" $sfc."STL Exporter" }
                if ($sfc.PSObject.Properties["STL Importer"]) { Set-JsonProp $unitsData "STL Importer" $sfc."STL Importer" }
            }
            if ($winOnly -and $winOnly.PSObject.Properties["PrintOptions"]) {
                $po = $winOnly.PrintOptions
                $pu = New-Object PSObject
                foreach ($pk in @("drawingUnits", "heightUnits", "modelUnits", "widthUnits")) {
                    if ($po.PSObject.Properties[$pk]) { Set-JsonProp $pu $pk $po.$pk }
                }
                if ((Get-JsonPropNames $pu).Count -gt 0) {
                    Set-JsonProp $unitsData "PrintUnits" $pu
                }
            }
            if ((Get-JsonPropNames $unitsData).Count -gt 0) {
                Write-JsonNoBom (Join-Path $stageDir "units_settings.json") $unitsData
                $savedSections.Add("units")
                $sectionReports.Add([PSCustomObject]@{ Id = "units"; Ok = $true; Detail = $preview.Summaries["units"] })
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "units"; Ok = $false; Detail = "Không đọc được thông số Units từ Template hoặc STL/Print" })
            }
        }

        # 5. dimension
        if ($SelectedItems -contains "dimension") {
            $dimData = New-Object PSObject
            if ($skpInfo -and $skpInfo["DimensionAndText"]) {
                $ds = New-Object PSObject
                foreach ($kv in $skpInfo["DimensionAndText"].GetEnumerator()) {
                    if ($kv.Key -ne "DisplayText") {
                        Set-JsonProp $ds $kv.Key $kv.Value
                    }
                }
                if ((Get-JsonPropNames $ds).Count -gt 0) {
                    Set-JsonProp $dimData "DimensionStyle" $ds
                }
                if ($skpInfo["DimensionAndText"].ContainsKey("DisplayDims")) {
                    Set-JsonProp $dimData "DisplayDims" $skpInfo["DimensionAndText"]["DisplayDims"]
                }
            }
            if ((Get-JsonPropNames $dimData).Count -gt 0) {
                Write-JsonNoBom (Join-Path $stageDir "dimension_settings.json") $dimData
                $savedSections.Add("dimension")
                $sectionReports.Add([PSCustomObject]@{ Id = "dimension"; Ok = $true; Detail = $preview.Summaries["dimension"] })
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "dimension"; Ok = $false; Detail = "Không đọc được thông số Dimension (thiếu Template mặc định hoặc SketchUpAPI.dll)" })
            }
        }

        # 6. text
        if ($SelectedItems -contains "text") {
            $txtData = New-Object PSObject
            if ($sfc -and $sfc.PSObject.Properties["ThreeDText"]) {
                Set-JsonProp $txtData "ThreeDText" $sfc.ThreeDText
            }
            if ($tco -and $tco.PSObject.Properties["ThreeDTextDlg"]) {
                Set-JsonProp $txtData "ThreeDTextDlg" $tco.ThreeDTextDlg
            }
            if ($skpInfo -and $skpInfo["DimensionAndText"] -and $skpInfo["DimensionAndText"].ContainsKey("DisplayText")) {
                Set-JsonProp $txtData "DisplayText" $skpInfo["DimensionAndText"]["DisplayText"]
            }
            if ((Get-JsonPropNames $txtData).Count -gt 0) {
                Write-JsonNoBom (Join-Path $stageDir "text_settings.json") $txtData
                $savedSections.Add("text")
                $sectionReports.Add([PSCustomObject]@{ Id = "text"; Ok = $true; Detail = $preview.Summaries["text"] })
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "text"; Ok = $false; Detail = "Không có thiết lập 3D Text hoặc DisplayText" })
            }
        }

        # 7. general_prefs
        if ($SelectedItems -contains "general_prefs") {
            $genData = New-Object PSObject
            $sharedGen = New-Object PSObject
            if ($sfc) {
                foreach ($gk in @("Preferences", "PageOptions", "SlideshowOptions", "PositionTexture", "LayerListCtrl", "StyleEditTab", "Tools", "Dae Exporter")) {
                    if ($sfc.PSObject.Properties[$gk]) {
                        Set-JsonProp $sharedGen $gk $sfc.$gk
                    }
                }
            }
            if ((Get-JsonPropNames $sharedGen).Count -gt 0) {
                Set-JsonProp $genData "Shared" $sharedGen
            }

            $privGen = New-Object PSObject
            if ($tco -and $tco.PSObject.Properties["Preferences"]) {
                foreach ($pk in (Get-JsonPropNames $tco.Preferences)) {
                    if ($pk -notmatch "^DefaultTemplate\d+$" -and $pk -notin @("ExportInitialDirectory", "ImportInitialDirectory", "NewModelCount", "LastUpdateCheck")) {
                        Set-JsonProp $privGen $pk $tco.Preferences.$pk
                    }
                }
            }
            if ((Get-JsonPropNames $privGen).Count -gt 0) {
                Set-JsonProp $genData "PrivatePreferences" $privGen
            }

            if ((Get-JsonPropNames $genData).Count -gt 0) {
                Write-JsonNoBom (Join-Path $stageDir "general_prefs.json") $genData
                $savedSections.Add("general_prefs")
                $sectionReports.Add([PSCustomObject]@{ Id = "general_prefs"; Ok = $true; Detail = $preview.Summaries["general_prefs"] })
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "general_prefs"; Ok = $false; Detail = "Không có cài đặt chung để lưu" })
            }
        }

        # 8. template
        $copiedTemplates = @()
        if ($SelectedItems -contains "template") {
            $tplStageDir = Join-Path $stageDir "templates"
            New-Item -ItemType Directory -Path $tplStageDir -Force | Out-Null
            if ($Profile.TemplatesDir -and (Test-Path -LiteralPath $Profile.TemplatesDir)) {
                Get-ChildItem -Path $Profile.TemplatesDir -Filter "*.skp" -File -ErrorAction SilentlyContinue | ForEach-Object {
                    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $tplStageDir $_.Name) -Force
                    $copiedTemplates += $_.Name
                }
            }
            if ($Profile.DefaultTemplatePath -and (Test-Path -LiteralPath $Profile.DefaultTemplatePath)) {
                $defName = [System.IO.Path]::GetFileName($Profile.DefaultTemplatePath)
                if ($copiedTemplates -notcontains $defName) {
                    Copy-Item -LiteralPath $Profile.DefaultTemplatePath -Destination (Join-Path $tplStageDir $defName) -Force
                    $copiedTemplates += $defName
                }
            }

            $recentNames = @()
            if ($tco -and $tco.PSObject.Properties["RecentTemplates"]) {
                $rt = $tco.RecentTemplates
                foreach ($rk in (Get-JsonPropNames $rt | Where-Object { $_ -match "^value\d+$" } | Sort-Object)) {
                    $fn = [System.IO.Path]::GetFileName(([string]$rt.$rk).Replace('/', '\'))
                    if ($fn) { $recentNames += $fn }
                }
            }

            if ($copiedTemplates.Count -gt 0) {
                $tplMeta = [PSCustomObject]@{
                    default_template_filename  = $Profile.DefaultTemplateName
                    template_files             = @($copiedTemplates)
                    recent_templates_filenames = @($recentNames)
                }
                Write-JsonNoBom (Join-Path $stageDir "template_meta.json") $tplMeta
                $savedSections.Add("template")
                $sectionReports.Add([PSCustomObject]@{ Id = "template"; Ok = $true; Detail = $preview.Summaries["template"] })
            }
            else {
                $sectionReports.Add([PSCustomObject]@{ Id = "template"; Ok = $false; Detail = "Không tìm thấy file Template .skp nào" })
            }
        }

        # 8b. plugins_files (Thư mục Plugins: Roaming\...\Plugins và/hoặc thư mục ngoài)
        [long]$totalPluginPackedBytes = 0
        $totalPluginPackedFiles = 0
        if ($SelectedItems -contains "plugins_files") {
            $roamingFiles = 0
            [long]$roamingBytes = 0
            $extEntries = New-Object System.Collections.Generic.List[PSObject]
            $extSourceDirs = New-Object System.Collections.Generic.List[string]
            $copyWarnings = New-Object System.Collections.Generic.List[string]

            if ($IncludeRoamingPlugins -and $Profile.PluginsDir -and (Test-Path -LiteralPath $Profile.PluginsDir)) {
                $roamStage = Join-Path $stageDir "plugins_roaming"
                $copyRes = Copy-DirectoryContentsSafe -SourceDir $Profile.PluginsDir -DestDir $roamStage
                $roamingFiles = $copyRes.CopiedFiles
                $roamingBytes = $copyRes.CopiedBytes
                $totalPluginPackedFiles += $roamingFiles
                $totalPluginPackedBytes += $roamingBytes
                foreach ($ff in $copyRes.FailedFiles) { $copyWarnings.Add("Roaming: $ff") }
            }

            $validExtraDirs = @($ExtraPluginDirs | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)
            $extIdx = 0
            foreach ($exPath in $validExtraDirs) {
                $cleanEx = $exPath.Trim().TrimEnd('\', '/')
                if ($cleanEx -and (Test-Path -LiteralPath $cleanEx)) {
                    $extKey = "ext_$extIdx"
                    $extStage = Join-Path (Join-Path $stageDir "plugins_external") $extKey
                    $copyRes = Copy-DirectoryContentsSafe -SourceDir $cleanEx -DestDir $extStage
                    if ($copyRes.CopiedFiles -gt 0) {
                        $extEntries.Add([PSCustomObject]@{
                            folder_key  = $extKey
                            folder_name = [System.IO.Path]::GetFileName($cleanEx)
                            source_path = $cleanEx
                            files_count = $copyRes.CopiedFiles
                            size_bytes  = $copyRes.CopiedBytes
                        })
                        $extSourceDirs.Add($cleanEx)
                        $totalPluginPackedFiles += $copyRes.CopiedFiles
                        $totalPluginPackedBytes += $copyRes.CopiedBytes
                    }
                    foreach ($ff in $copyRes.FailedFiles) { $copyWarnings.Add("${cleanEx}: $ff") }
                    $extIdx++
                }
            }

            if ($totalPluginPackedFiles -gt 0) {
                $plugMeta = [PSCustomObject]@{
                    include_roaming      = ($roamingFiles -gt 0)
                    roaming_source_dir   = [string]$Profile.PluginsDir
                    roaming_files_count  = $roamingFiles
                    roaming_size_bytes   = $roamingBytes
                    include_external     = ($extEntries.Count -gt 0)
                    external_source_dirs = @($extSourceDirs)
                    external_entries     = @($extEntries)
                    total_files_count    = $totalPluginPackedFiles
                    total_size_bytes     = $totalPluginPackedBytes
                }
                Write-JsonNoBom (Join-Path $stageDir "plugins_meta.json") $plugMeta

                $detailParts = @()
                if ($roamingFiles -gt 0) {
                    $detailParts += "Roaming\Plugins ($roamingFiles file, $([Math]::Round($roamingBytes / 1MB, 1)) MB)"
                }
                foreach ($ee in $extEntries) {
                    $detailParts += "Thư mục ngoài [$($ee.folder_name)] ($($ee.files_count) file, $([Math]::Round($ee.size_bytes / 1MB, 1)) MB)"
                }
                $plugSummaryText = ($detailParts -join " + ")
                if ($copyWarnings.Count -gt 0) {
                    $plugSummaryText += " (bỏ qua $($copyWarnings.Count) file đang bị khóa)"
                }
                $preview.Summaries["plugins_files"] = $plugSummaryText
                $savedSections.Add("plugins_files")
                $sectionReports.Add([PSCustomObject]@{ Id = "plugins_files"; Ok = $true; Detail = $plugSummaryText })
            } else {
                $sectionReports.Add([PSCustomObject]@{ Id = "plugins_files"; Ok = $false; Detail = "Không có file plugin nào trong nguồn đã chọn" })
            }
        }

        # 9. manifest.json
        $manifest = [PSCustomObject]@{
            schema_version    = "2.0"
            created_at        = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
            machine_name      = $env:COMPUTERNAME
            windows_user      = $env:USERNAME
            source_version    = $Profile.VersionName
            source_year_num   = $Profile.YearNum
            included_sections = @($savedSections)
            summaries         = [PSCustomObject]$preview.Summaries
            stats             = [PSCustomObject]@{
                shortcuts_count       = $Profile.ShortcutsCount
                default_template_name = $Profile.DefaultTemplateName
                templates_count       = $copiedTemplates.Count
                plugins_files_count   = $totalPluginPackedFiles
                plugins_size_mb       = [Math]::Round($totalPluginPackedBytes / 1MB, 1)
            }
        }
        Write-JsonNoBom (Join-Path $stageDir "manifest.json") $manifest

        $destParent = Split-Path -Parent $DestZipPath
        if ($destParent -and -not (Test-Path -LiteralPath $destParent)) {
            New-Item -ItemType Directory -Path $destParent -Force | Out-Null
        }
        $compLevel = if ($totalPluginPackedBytes -gt 20MB) {
            [System.IO.Compression.CompressionLevel]::Fastest
        } else {
            [System.IO.Compression.CompressionLevel]::Optimal
        }
        $tmpZip = Join-Path $env:TEMP ("su_sync_pkg_" + [Guid]::NewGuid().ToString("N") + ".zip")
        try {
            [System.IO.Compression.ZipFile]::CreateFromDirectory($stageDir, $tmpZip, $compLevel, $false)
            if (-not (Test-Path -LiteralPath $tmpZip) -or ((Get-Item -LiteralPath $tmpZip).Length -le 0)) {
                throw "Không tạo được file nén .zip tạm."
            }
            [System.IO.File]::Copy($tmpZip, $DestZipPath, $true)
        }
        finally {
            if (Test-Path -LiteralPath $tmpZip) {
                Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue
            }
        }

        $histPath = ""
        if ($HistoryDir) {
            if (-not (Test-Path -LiteralPath $HistoryDir)) {
                New-Item -ItemType Directory -Path $HistoryDir -Force | Out-Null
            }
            $histPath = Join-Path $HistoryDir ("sketchup_sync_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".zip")
            [System.IO.File]::Copy($DestZipPath, $histPath, $true)

            # Tự động dọn rác lịch sử cũ (chỉ giữ tối đa 10 bản sao lưu gần nhất)
            $oldHist = @(Get-ChildItem -Path $HistoryDir -Filter "sketchup_sync_*.zip" -File -ErrorAction SilentlyContinue | Sort-Object CreationTime -Descending)
            if ($oldHist.Count -gt 10) {
                $oldHist | Select-Object -Skip 10 | Remove-Item -Force -ErrorAction SilentlyContinue
            }
        }

        $zipSize = (Get-Item -LiteralPath $DestZipPath).Length

        return [PSCustomObject]@{
            Manifest        = $manifest
            DestZipPath     = $DestZipPath
            HistoryZipPath  = $histPath
            FileSizeBytes   = $zipSize
            CopiedTemplates = @($copiedTemplates)
            SectionReports  = @($sectionReports)
        }
    }
    finally {
        if (Test-Path -LiteralPath $stageDir) {
            Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# ------------------------------------------------------------------------------
# 5. ĐỌC GÓI SAO LƯU (.ZIP HOẶC .JSON CŨ)
# ------------------------------------------------------------------------------
function Read-BackupPackage {
    param([string]$FilePath)

    $ext = [System.IO.Path]::GetExtension($FilePath).ToLowerInvariant()
    $available = @{
        ui_layout     = $false
        shortcuts     = $false
        dimension     = $false
        text          = $false
        units         = $false
        template      = $false
        general_prefs = $false
        plugin_prefs  = $false
        plugins_files = $false
    }
    $summaries = @{
        ui_layout     = "Không có trong bản sao lưu"
        shortcuts     = "Không có trong bản sao lưu"
        dimension     = "Không có trong bản sao lưu"
        text          = "Không có trong bản sao lưu"
        units         = "Không có trong bản sao lưu"
        template      = "Không có trong bản sao lưu"
        general_prefs = "Không có trong bản sao lưu"
        plugin_prefs  = "Không có trong bản sao lưu"
        plugins_files = "Không có trong bản sao lưu"
    }

    if ($ext -eq ".json") {
        $jsonObj = Read-JsonSafe $FilePath
        if (-not $jsonObj -or -not $jsonObj.PSObject.Properties["This Computer Only"]) {
            throw "File JSON không đúng cấu trúc PrivatePreferences của SketchUp."
        }
        $tco = $jsonObj."This Computer Only"
        $tbCount = 0; $trayCount = 0; $pluginCount = 0
        foreach ($k in (Get-JsonPropNames $tco)) {
            if ($k -match "^QtRubyWorkspace\\(ToolbarsUser-Bar|RubyToolBar-)") { $tbCount++ }
            elseif ($k -match "^Workspace\\Trays\\Tray-\d+$") { $trayCount++ }
            elseif (-not (Test-IsUiLayoutKey $k) -and -not (Test-IsSystemExcludedKey $k)) { $pluginCount++ }
        }
        $available.ui_layout = $true
        $summaries.ui_layout = "$tbCount thanh Toolbar + $trayCount khay Tray (Bản sao lưu v1 .json)"
        if ($pluginCount -gt 0) {
            $available.plugin_prefs = $true
            $summaries.plugin_prefs = "$pluginCount nhóm cấu hình Plugin & Extensions"
        }

        $srcVer = "SketchUp (Bản cũ v1 .json)"
        if ($tco.PSObject.Properties["Preferences"]) {
            foreach ($pk in (Get-JsonPropNames $tco.Preferences)) {
                if ($pk -match "^DefaultTemplate(\d{2})$") { $srcVer = "SketchUp 20$($matches[1]) (v1 .json)" }
            }
        }
        $fi = Get-Item -LiteralPath $FilePath
        $manifest = [PSCustomObject]@{
            schema_version  = "1.0"
            created_at      = $fi.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
            machine_name    = "(Bản sao lưu v1)"
            windows_user    = "-"
            source_version  = $srcVer
            source_year_num = ""
        }
        return [PSCustomObject]@{
            IsLegacyJson     = $true
            FilePath         = $FilePath
            Manifest         = $manifest
            AvailableItems   = $available
            Summaries        = $summaries
            ExtractedTempDir = $null
            LegacyJsonObj    = $jsonObj
        }
    }

    # .zip package
    $extractDir = Join-Path $env:TEMP ("su_sync_read_" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $extractDir -Force | Out-Null
    try {
        [System.IO.Compression.ZipFile]::ExtractToDirectory($FilePath, $extractDir)
    }
    catch {
        Remove-Item -LiteralPath $extractDir -Recurse -Force -ErrorAction SilentlyContinue
        throw "Không giải nén được gói sao lưu .zip: $($_.Exception.Message)"
    }

    $manifestPath = Join-Path $extractDir "manifest.json"
    $manifest = Read-JsonSafe $manifestPath
    if (-not $manifest) {
        Remove-Item -LiteralPath $extractDir -Recurse -Force -ErrorAction SilentlyContinue
        throw "Gói .zip không phải bản sao lưu SketchUp hợp lệ (thiếu manifest.json)."
    }

    $sectionFiles = @{
        ui_layout     = "ui_layout.json"
        shortcuts     = "shortcuts.json"
        dimension     = "dimension_settings.json"
        text          = "text_settings.json"
        units         = "units_settings.json"
        template      = "template_meta.json"
        general_prefs = "general_prefs.json"
        plugin_prefs  = "plugin_prefs.json"
        plugins_files = "plugins_meta.json"
    }

    $pluginsMeta = $null
    foreach ($kv in $sectionFiles.GetEnumerator()) {
        $fp = Join-Path $extractDir $kv.Value
        if (Test-Path -LiteralPath $fp) {
            if ($kv.Key -eq "template") {
                $tMeta = Read-JsonSafe $fp
                $tplDir = Join-Path $extractDir "templates"
                $hasFiles = (Test-Path -LiteralPath $tplDir) -and ((Get-ChildItem -Path $tplDir -Filter "*.skp" -File -ErrorAction SilentlyContinue).Count -gt 0)
                if ($hasFiles -or ($tMeta -and $tMeta.default_template_filename)) {
                    $available.template = $true
                }
            } elseif ($kv.Key -eq "plugins_files") {
                $pluginsMeta = Read-JsonSafe $fp
                $roamDirEx = Join-Path $extractDir "plugins_roaming"
                $extDirEx = Join-Path $extractDir "plugins_external"
                $hasRoam = (Test-Path -LiteralPath $roamDirEx) -and ((Get-ChildItem -Path $roamDirEx -Force -ErrorAction SilentlyContinue).Count -gt 0)
                $hasExt = (Test-Path -LiteralPath $extDirEx) -and ((Get-ChildItem -Path $extDirEx -Force -ErrorAction SilentlyContinue).Count -gt 0)
                if ($hasRoam -or $hasExt) {
                    $available.plugins_files = $true
                }
            }
            else {
                $secObj = Read-JsonSafe $fp
                if ($secObj -and ((Get-JsonPropNames $secObj).Count -gt 0)) {
                    $available[$kv.Key] = $true
                }
            }
        }
    }

    if ($manifest.PSObject.Properties["summaries"]) {
        foreach ($sk in (Get-JsonPropNames $manifest.summaries)) {
            if ($available[$sk]) {
                $summaries[$sk] = [string]$manifest.summaries.$sk
            }
        }
    }

    return [PSCustomObject]@{
        IsLegacyJson     = $false
        FilePath         = $FilePath
        Manifest         = $manifest
        AvailableItems   = $available
        Summaries        = $summaries
        PluginsMeta      = $pluginsMeta
        ExtractedTempDir = $extractDir
        LegacyJsonObj    = $null
    }
}

# ------------------------------------------------------------------------------
# 6. KHÔI PHỤC TỪNG HẠNG MỤC ĐƯỢC CHỌN
# ------------------------------------------------------------------------------
function Restore-SyncBackupPackage {
    param(
        $BackupInfo,
        $TargetProfiles,
        [string[]]$SelectedItems,
        [bool]$CreateBackup,
        [string]$ApiDir,
        [bool]$RestoreRoamingPlugins = $true,
        [bool]$RestoreExternalPlugins = $true,
        [string]$ExternalPluginsDestDir = ""
    )

    $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $logs = New-Object System.Collections.Generic.List[string]
    $backupFilesCreated = New-Object System.Collections.Generic.List[string]
    $targetDirs = New-Object System.Collections.Generic.List[string]
    $backedUpDirs = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)
    $restoredExternalOnce = $false
    $successCount = 0
    $warningCount = 0
    $errorCount = 0
    $srcYear = if ($BackupInfo.Manifest -and $BackupInfo.Manifest.PSObject.Properties["source_year_num"]) { [string]$BackupInfo.Manifest.source_year_num } else { "" }

    foreach ($target in $TargetProfiles) {
        if (-not (Test-Path -LiteralPath $target.LocalDir)) {
            New-Item -ItemType Directory -Path $target.LocalDir -Force | Out-Null
        }
        if (-not (Test-Path -LiteralPath $target.RoamingDir)) {
            New-Item -ItemType Directory -Path $target.RoamingDir -Force | Out-Null
        }
        if (-not ($targetDirs.Contains($target.RoamingDir))) { $targetDirs.Add($target.RoamingDir) }

        if ($CreateBackup) {
            if (Test-Path -LiteralPath $target.PrivatePrefPath) {
                $bakPriv = $target.PrivatePrefPath + ".bak_$stamp"
                Copy-Item -LiteralPath $target.PrivatePrefPath -Destination $bakPriv -Force
                $backupFilesCreated.Add($bakPriv)
            }
            if (Test-Path -LiteralPath $target.SharedPrefPath) {
                $bakShared = $target.SharedPrefPath + ".bak_$stamp"
                Copy-Item -LiteralPath $target.SharedPrefPath -Destination $bakShared -Force
                $backupFilesCreated.Add($bakShared)
            }
        }

        # Đọc hoặc khởi tạo JSON đích
        $privObj = Read-JsonSafe $target.PrivatePrefPath
        if (-not $privObj) { $privObj = New-Object PSObject }
        $tco = Get-OrCreateJsonChild $privObj "This Computer Only"

        $sharedObj = Read-JsonSafe $target.SharedPrefPath
        if (-not $sharedObj) {
            $sharedObj = [PSCustomObject]@{
                "Shared for All Computers" = (New-Object PSObject)
                "Windows Only"             = (New-Object PSObject)
                "Mac Only"                 = (New-Object PSObject)
                "Web Only"                 = (New-Object PSObject)
                "iOS Only"                 = (New-Object PSObject)
                "Android Only"             = (New-Object PSObject)
                "Linux Only"               = (New-Object PSObject)
            }
        }
        $sfc = Get-OrCreateJsonChild $sharedObj "Shared for All Computers"
        $winOnly = Get-OrCreateJsonChild $sharedObj "Windows Only"

        $privDirty = $false
        $sharedDirty = $false

        if ($BackupInfo.IsLegacyJson) {
            $legacyTco = $BackupInfo.LegacyJsonObj."This Computer Only"
            if ($SelectedItems -contains "ui_layout") {
                foreach ($ek in (Get-JsonPropNames $tco)) {
                    if ($ek.StartsWith("QtRubyWorkspace\") -or $ek.StartsWith("Workspace\Trays\") -or $ek -eq "Workspace\Trays") {
                        Remove-JsonProp $tco $ek
                    }
                }
                $uiAdded = 0
                foreach ($lk in (Get-JsonPropNames $legacyTco)) {
                    if (Test-IsUiLayoutKey $lk) {
                        if ($lk -eq "MainFrame" -and $srcYear -and $srcYear -ne $target.YearNum) { continue }
                        Set-JsonProp $tco $lk $legacyTco.$lk
                        $uiAdded++
                    }
                }
                $privDirty = $true
                $successCount++
                $logs.Add("[$($target.VersionName)] ✓ Giao diện: đã áp dụng $uiAdded khóa Toolbar & Khay Tray")
            }
            if ($SelectedItems -contains "plugin_prefs") {
                $plugAdded = 0
                foreach ($lk in (Get-JsonPropNames $legacyTco)) {
                    if (-not (Test-IsUiLayoutKey $lk) -and -not (Test-IsSystemExcludedKey $lk)) {
                        Set-JsonProp $tco $lk $legacyTco.$lk
                        $plugAdded++
                    }
                }
                $privDirty = $true
                $successCount++
                $logs.Add("[$($target.VersionName)] ✓ Cài đặt Plugin & Extensions: đã khôi phục $plugAdded nhóm cấu hình")
            }
        }
        else {
            $exDir = $BackupInfo.ExtractedTempDir
            $templateJustRestored = $false

            # 1. Giao diện
            if (($SelectedItems -contains "ui_layout") -and (Test-Path -LiteralPath (Join-Path $exDir "ui_layout.json"))) {
                $uiData = Read-JsonSafe (Join-Path $exDir "ui_layout.json")
                foreach ($ek in (Get-JsonPropNames $tco)) {
                    if ($ek.StartsWith("QtRubyWorkspace\") -or $ek.StartsWith("Workspace\Trays\") -or $ek -eq "Workspace\Trays") {
                        Remove-JsonProp $tco $ek
                    }
                }
                $uiAdded = 0
                foreach ($uk in (Get-JsonPropNames $uiData)) {
                    if ($uk -eq "MainFrame" -and $srcYear -and $srcYear -ne $target.YearNum) { continue }
                    Set-JsonProp $tco $uk $uiData.$uk
                    $uiAdded++
                }
                $privDirty = $true
                $successCount++
                $logs.Add("[$($target.VersionName)] ✓ Giao diện: đã áp dụng $uiAdded khóa Toolbar, Khay Tray & Bố cục")
            }

            # 2. Cài đặt Plugin
            if (($SelectedItems -contains "plugin_prefs") -and (Test-Path -LiteralPath (Join-Path $exDir "plugin_prefs.json"))) {
                $plugData = Read-JsonSafe (Join-Path $exDir "plugin_prefs.json")
                $plugAdded = 0
                foreach ($pk in (Get-JsonPropNames $plugData)) {
                    Set-JsonProp $tco $pk $plugData.$pk
                    $plugAdded++
                }
                $privDirty = $true
                $successCount++
                $logs.Add("[$($target.VersionName)] ✓ Cài đặt Plugin & Extensions: đã khôi phục $plugAdded nhóm cấu hình")
            }

            # 3. Shortcuts
            if (($SelectedItems -contains "shortcuts") -and (Test-Path -LiteralPath (Join-Path $exDir "shortcuts.json"))) {
                $scData = Read-JsonSafe (Join-Path $exDir "shortcuts.json")
                if ($scData.PSObject.Properties["Settings"]) {
                    Set-JsonProp $winOnly "Settings" $scData.Settings
                }
                if ($scData.PSObject.Properties["ExportPrefOptions"]) {
                    Set-JsonProp $sfc "ExportPrefOptions" $scData.ExportPrefOptions
                }
                if ($scData.PSObject.Properties["ImportPrefOptions"]) {
                    Set-JsonProp $sfc "ImportPrefOptions" $scData.ImportPrefOptions
                }
                $sharedDirty = $true
                $scCnt = if ($scData.Settings -and $scData.Settings.PSObject.Properties["Num_Shortcuts"]) { $scData.Settings.Num_Shortcuts } else { "?" }
                $successCount++
                $logs.Add("[$($target.VersionName)] ✓ Shortcuts: đã áp dụng $scCnt phím tắt bàn phím")
            }

            # 4. Cài đặt chung
            if (($SelectedItems -contains "general_prefs") -and (Test-Path -LiteralPath (Join-Path $exDir "general_prefs.json"))) {
                $genData = Read-JsonSafe (Join-Path $exDir "general_prefs.json")
                if ($genData.PSObject.Properties["Shared"]) {
                    foreach ($gk in (Get-JsonPropNames $genData.Shared)) {
                        Set-JsonProp $sfc $gk $genData.Shared.$gk
                    }
                    $sharedDirty = $true
                }
                if ($genData.PSObject.Properties["PrivatePreferences"]) {
                    $tPrefs = Get-OrCreateJsonChild $tco "Preferences"
                    foreach ($pk in (Get-JsonPropNames $genData.PrivatePreferences)) {
                        Set-JsonProp $tPrefs $pk $genData.PrivatePreferences.$pk
                    }
                    $privDirty = $true
                }
                $successCount++
                $logs.Add("[$($target.VersionName)] ✓ Cài đặt chung SketchUp (Preferences, AutoSave, Chuột, Xuất ảnh)")
            }

            # 5. Template (.skp)
            $activeTargetTplPath = $target.DefaultTemplatePath
            if (($SelectedItems -contains "template") -and (Test-Path -LiteralPath (Join-Path $exDir "template_meta.json"))) {
                $tMeta = Read-JsonSafe (Join-Path $exDir "template_meta.json")
                $srcTplDir = Join-Path $exDir "templates"
                $destTplDir = $target.TemplatesDir
                if (-not $destTplDir) { $destTplDir = Join-Path $target.RoamingDir "Templates" }
                if (-not (Test-Path -LiteralPath $destTplDir)) {
                    New-Item -ItemType Directory -Path $destTplDir -Force | Out-Null
                }

                $copiedCnt = 0
                if (Test-Path -LiteralPath $srcTplDir) {
                    Get-ChildItem -Path $srcTplDir -Filter "*.skp" -File | ForEach-Object {
                        $destFile = Join-Path $destTplDir $_.Name
                        if ($CreateBackup -and (Test-Path -LiteralPath $destFile)) {
                            $bakTpl = $destFile + ".bak_$stamp"
                            Copy-Item -LiteralPath $destFile -Destination $bakTpl -Force
                            $backupFilesCreated.Add($bakTpl)
                        }
                        Copy-Item -LiteralPath $_.FullName -Destination $destFile -Force
                        $copiedCnt++
                    }
                }

                $fl = Get-OrCreateJsonChild $tco "File Locations"
                Set-JsonProp $fl "Templates" ($destTplDir.TrimEnd('\', '/') + "\")

                $tPrefs = Get-OrCreateJsonChild $tco "Preferences"
                $defName = if ($tMeta.default_template_filename) { [string]$tMeta.default_template_filename } else { "" }
                if ($defName -and (Test-Path -LiteralPath (Join-Path $destTplDir $defName))) {
                    $activeTargetTplPath = Join-Path $destTplDir $defName
                    $defKey = "DefaultTemplate$($target.YearNum)"
                    Set-JsonProp $tPrefs $defKey $activeTargetTplPath
                }

                if ($tMeta.PSObject.Properties["recent_templates_filenames"] -and @($tMeta.recent_templates_filenames).Count -gt 0) {
                    $rt = New-Object PSObject
                    $idx = 0
                    foreach ($rf in @($tMeta.recent_templates_filenames)) {
                        $rp = Join-Path $destTplDir $rf
                        if (Test-Path -LiteralPath $rp) {
                            Set-JsonProp $rt "value$idx" ($rp.Replace('\', '/'))
                            $idx++
                        }
                    }
                    if ($idx -gt 0) {
                        Set-JsonProp $rt "count" $idx
                        Set-JsonProp $tco "RecentTemplates" $rt
                    }
                }

                $privDirty = $true
                $templateJustRestored = ($copiedCnt -gt 0)
                $successCount++
                $logs.Add("[$($target.VersionName)] ✓ Template (.skp): đã chép $copiedCnt file (mặc định: $defName)")
            }

            # Chuẩn bị tham số sửa Template đích qua SketchUpAPI.dll cho Units / Dimension / Text
            $skpUnitsDict = $null
            $dispDimsFlag = -1
            $dispTextFlag = -1

            # 6. Units
            $hasStlOrPrintUnits = $false
            if (($SelectedItems -contains "units") -and (Test-Path -LiteralPath (Join-Path $exDir "units_settings.json"))) {
                $uData = Read-JsonSafe (Join-Path $exDir "units_settings.json")
                foreach ($sk in @("STL Exporter", "STL Importer")) {
                    if ($uData.PSObject.Properties[$sk]) {
                        Set-JsonProp $sfc $sk $uData.$sk
                        $sharedDirty = $true
                        $hasStlOrPrintUnits = $true
                    }
                }
                if ($uData.PSObject.Properties["PrintUnits"]) {
                    $po = Get-OrCreateJsonChild $winOnly "PrintOptions"
                    foreach ($pk in (Get-JsonPropNames $uData.PrintUnits)) {
                        Set-JsonProp $po $pk $uData.PrintUnits.$pk
                    }
                    $sharedDirty = $true
                    $hasStlOrPrintUnits = $true
                }
                if ($uData.PSObject.Properties["UnitsOptions"]) {
                    $skpUnitsDict = New-Object "System.Collections.Generic.Dictionary[string, object]"
                    foreach ($uk in (Get-JsonPropNames $uData.UnitsOptions)) {
                        $skpUnitsDict[$uk] = $uData.UnitsOptions.$uk
                    }
                }
            }

            # 7. Dimension
            if (($SelectedItems -contains "dimension") -and (Test-Path -LiteralPath (Join-Path $exDir "dimension_settings.json"))) {
                $dData = Read-JsonSafe (Join-Path $exDir "dimension_settings.json")
                if ($dData.PSObject.Properties["DisplayDims"]) {
                    $dispDimsFlag = if ([bool]$dData.DisplayDims) { 1 } else { 0 }
                }
            }

            # 8. Text
            $hasThreeDText = $false
            $hasDisplayText = $false
            if (($SelectedItems -contains "text") -and (Test-Path -LiteralPath (Join-Path $exDir "text_settings.json"))) {
                $txData = Read-JsonSafe (Join-Path $exDir "text_settings.json")
                if ($txData.PSObject.Properties["ThreeDText"]) {
                    Set-JsonProp $sfc "ThreeDText" $txData.ThreeDText
                    $sharedDirty = $true
                    $hasThreeDText = $true
                }
                if ($txData.PSObject.Properties["ThreeDTextDlg"]) {
                    Set-JsonProp $tco "ThreeDTextDlg" $txData.ThreeDTextDlg
                    $privDirty = $true
                    $hasThreeDText = $true
                }
                if ($txData.PSObject.Properties["DisplayText"]) {
                    $dispTextFlag = if ([bool]$txData.DisplayText) { 1 } else { 0 }
                    $hasDisplayText = $true
                }
            }

            # Chỉ gọi ApplySkpSettings nếu chưa vừa copy đè Template từ bản sao lưu
            $needSkpPatch = (-not $templateJustRestored) -and (($null -ne $skpUnitsDict -and $skpUnitsDict.Count -gt 0) -or ($dispDimsFlag -ge 0) -or ($dispTextFlag -ge 0))
            $didPatchSkp = $false
            $skpPatchError = ""
            if ($needSkpPatch) {
                if ($activeTargetTplPath -and (Test-Path -LiteralPath $activeTargetTplPath) -and $ApiDir -and (Initialize-SkpApiBridge)) {
                    try {
                        if ($CreateBackup) {
                            $bakActiveTpl = $activeTargetTplPath + ".bak_$stamp"
                            Copy-Item -LiteralPath $activeTargetTplPath -Destination $bakActiveTpl -Force
                            $backupFilesCreated.Add($bakActiveTpl)
                        }
                        [SkpApiBridge]::ApplySkpSettings($ApiDir, $activeTargetTplPath, $skpUnitsDict, $dispDimsFlag, $dispTextFlag)
                        $didPatchSkp = $true
                    }
                    catch {
                        $skpPatchError = $_.Exception.Message
                        $errorCount++
                        $logs.Add("[$($target.VersionName)] ✗ Lỗi ghi trực tiếp vào Template .skp: $skpPatchError")
                    }
                }
            }

            if ($SelectedItems -contains "units") {
                if ($templateJustRestored) {
                    $successCount++
                    $logs.Add("[$($target.VersionName)] ✓ Thiết lập Units: đã đồng bộ cùng Template .skp" + $(if ($hasStlOrPrintUnits) { " + STL/Print Units" } else { "" }))
                }
                elseif ($didPatchSkp) {
                    $successCount++
                    $logs.Add("[$($target.VersionName)] ✓ Thiết lập Units: đã ghi trực tiếp vào Template $([System.IO.Path]::GetFileName($activeTargetTplPath))" + $(if ($hasStlOrPrintUnits) { " + STL/Print Units" } else { "" }))
                }
                else {
                    $warningCount++
                    $logs.Add("[$($target.VersionName)] ⚠ Thiết lập Units: đã áp STL/Print; chưa ghi được UnitsOptions do chưa có Template mặc định hoặc thiếu SketchUpAPI.dll")
                }
            }

            if ($SelectedItems -contains "dimension") {
                if ($templateJustRestored) {
                    $successCount++
                    $logs.Add("[$($target.VersionName)] ✓ Thiết lập Dimension: đã đồng bộ 100% cùng Template .skp")
                }
                elseif ($didPatchSkp) {
                    $successCount++
                    $logs.Add("[$($target.VersionName)] ✓ Thiết lập Dimension: đã cập nhật DisplayDims vào Template (lưu ý Font/Mũi tên Model Info nằm trong file Template .skp)")
                }
                else {
                    $warningCount++
                    $logs.Add("[$($target.VersionName)] ⚠ Thiết lập Dimension: chưa cập nhật được Template đích (nên tích kèm mục [Template] để đồng bộ 100%)")
                }
            }

            if ($SelectedItems -contains "text") {
                if ($templateJustRestored -or $didPatchSkp -or $hasThreeDText) {
                    $txtParts = @()
                    if ($hasThreeDText) { $txtParts += "3D Text" }
                    if ($hasDisplayText -and ($templateJustRestored -or $didPatchSkp)) { $txtParts += "DisplayText trong Template" }
                    elseif ($templateJustRestored) { $txtParts += "Font Text trong Template" }
                    $successCount++
                    $logs.Add("[$($target.VersionName)] ✓ Thiết lập Text: đã áp dụng " + ($txtParts -join " + "))
                }
                else {
                    $warningCount++
                    $logs.Add("[$($target.VersionName)] ⚠ Thiết lập Text: chưa cập nhật được DisplayText vào Template đích (thiếu Template mặc định hoặc SketchUpAPI.dll)")
                }
            }

            # 9. Thư mục Plugins (.rb & dữ liệu cài đặt plugin)
            if (($SelectedItems -contains "plugins_files") -and (Test-Path -LiteralPath (Join-Path $exDir "plugins_meta.json"))) {
                $pMeta = Read-JsonSafe (Join-Path $exDir "plugins_meta.json")
                $roamSrcDir = Join-Path $exDir "plugins_roaming"
                $extRootDir = Join-Path $exDir "plugins_external"
                $destPluginsDir = if ($target.PluginsDir) { $target.PluginsDir } else { Join-Path $target.RoamingDir "Plugins" }

                if ($RestoreRoamingPlugins -and (Test-Path -LiteralPath $roamSrcDir) -and ((Get-ChildItem -LiteralPath $roamSrcDir -Force -ErrorAction SilentlyContinue).Count -gt 0)) {
                    if ($CreateBackup -and (Test-Path -LiteralPath $destPluginsDir) -and -not $backedUpDirs.Contains($destPluginsDir)) {
                        if ((Get-ChildItem -LiteralPath $destPluginsDir -Force -ErrorAction SilentlyContinue).Count -gt 0) {
                            $bakPlugDir = $destPluginsDir + ".bak_$stamp"
                            [void](Copy-DirectoryContentsSafe -SourceDir $destPluginsDir -DestDir $bakPlugDir)
                            $backupFilesCreated.Add($bakPlugDir)
                            [void]$backedUpDirs.Add($destPluginsDir)
                        }
                    }
                    $copyPlug = Copy-DirectoryContentsSafe -SourceDir $roamSrcDir -DestDir $destPluginsDir
                    $mb = [Math]::Round($copyPlug.CopiedBytes / 1MB, 1)
                    $successCount++
                    $logs.Add("[$($target.VersionName)] ✓ Thư mục Plugins (Roaming): đã chép $($copyPlug.CopiedFiles) file ($mb MB) vào $destPluginsDir")
                    if ($copyPlug.FailedFiles.Count -gt 0) {
                        $warningCount++
                        $logs.Add("[$($target.VersionName)] ⚠ Thư mục Plugins (Roaming): có $($copyPlug.FailedFiles.Count) file không ghi đè được (đang bị khóa)")
                    }
                }

                if ($RestoreExternalPlugins -and (Test-Path -LiteralPath $extRootDir) -and $pMeta -and $pMeta.PSObject.Properties["external_entries"]) {
                    $entries = @($pMeta.external_entries)
                    $cleanExtDest = if ($ExternalPluginsDestDir) { $ExternalPluginsDestDir.Trim().TrimEnd('\', '/') } else { "" }
                    if ($cleanExtDest) {
                        if (-not $restoredExternalOnce) {
                            foreach ($ee in $entries) {
                                $srcSub = Join-Path $extRootDir $ee.folder_key
                                if (-not (Test-Path -LiteralPath $srcSub)) { continue }
                                $finalDest = if ($entries.Count -gt 1) { Join-Path $cleanExtDest $ee.folder_name } else { $cleanExtDest }
                                if ($CreateBackup -and (Test-Path -LiteralPath $finalDest) -and -not $backedUpDirs.Contains($finalDest)) {
                                    if ((Get-ChildItem -LiteralPath $finalDest -Force -ErrorAction SilentlyContinue).Count -gt 0) {
                                        $bakExtDir = $finalDest + ".bak_$stamp"
                                        [void](Copy-DirectoryContentsSafe -SourceDir $finalDest -DestDir $bakExtDir)
                                        $backupFilesCreated.Add($bakExtDir)
                                        [void]$backedUpDirs.Add($finalDest)
                                    }
                                }
                                $copyExt = Copy-DirectoryContentsSafe -SourceDir $srcSub -DestDir $finalDest
                                $mbExt = [Math]::Round($copyExt.CopiedBytes / 1MB, 1)
                                $successCount++
                                $logs.Add("[Thư mục ngoài] ✓ Đã giải nén $($ee.folder_name) ($($copyExt.CopiedFiles) file, $mbExt MB) vào: $finalDest")
                                if ($copyExt.FailedFiles.Count -gt 0) {
                                    $warningCount++
                                    $logs.Add("[Thư mục ngoài] ⚠ Có $($copyExt.FailedFiles.Count) file không ghi đè được")
                                }
                            }
                            $restoredExternalOnce = $true
                        }
                    } else {
                        # Nếu để trống đường dẫn ngoài, tự động gộp vào Roaming\...\Plugins của từng phiên bản đích
                        foreach ($ee in $entries) {
                            $srcSub = Join-Path $extRootDir $ee.folder_key
                            if (-not (Test-Path -LiteralPath $srcSub)) { continue }
                            if ($CreateBackup -and (Test-Path -LiteralPath $destPluginsDir) -and -not $backedUpDirs.Contains($destPluginsDir)) {
                                if ((Get-ChildItem -LiteralPath $destPluginsDir -Force -ErrorAction SilentlyContinue).Count -gt 0) {
                                    $bakPlugDir = $destPluginsDir + ".bak_$stamp"
                                    [void](Copy-DirectoryContentsSafe -SourceDir $destPluginsDir -DestDir $bakPlugDir)
                                    $backupFilesCreated.Add($bakPlugDir)
                                    [void]$backedUpDirs.Add($destPluginsDir)
                                }
                            }
                            $copyExt = Copy-DirectoryContentsSafe -SourceDir $srcSub -DestDir $destPluginsDir
                            $mbExt = [Math]::Round($copyExt.CopiedBytes / 1MB, 1)
                            $successCount++
                            $logs.Add("[$($target.VersionName)] ✓ Thư mục Plugins ngoài ($($ee.folder_name)): đã gộp $($copyExt.CopiedFiles) file ($mbExt MB) vào $destPluginsDir")
                        }
                    }
                }
            }
        }

        if ($privDirty) {
            Write-JsonNoBom $target.PrivatePrefPath $privObj
        }
        if ($sharedDirty) {
            $epochMs = [long]([DateTime]::UtcNow - [datetime]"1970-01-01T00:00:00Z").TotalMilliseconds
            Set-JsonProp $sharedObj "timestamp" $epochMs
            Write-JsonNoBom $target.SharedPrefPath $sharedObj
        }
    }

    return [PSCustomObject]@{
        Logs               = @($logs)
        SuccessCount       = $successCount
        WarningCount       = $warningCount
        ErrorCount         = $errorCount
        BackupFilesCreated = @($backupFilesCreated | Select-Object -Unique)
        TargetDirs         = @($targetDirs)
        Stamp              = $stamp
    }
}


# ------------------------------------------------------------------------------
# 7. DANH MỤC LỰA CHỌN & UI HELPER DÙNG CHUNG
# ------------------------------------------------------------------------------
function Get-SyncCategoryDefinitions {
    return @(
        [PSCustomObject]@{ Id = "ui_layout"; Title = "Giao diện (Toolbar, Khay Tray & Bố cục cửa sổ)"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "shortcuts"; Title = "Shortcuts (Phím tắt bàn phím)"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "dimension"; Title = "Thiết lập Dimension (Font, Mũi tên, Màu Dim)"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "text"; Title = "Thiết lập Text (3D Text & Hiển thị chữ)"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "units"; Title = "Thiết lập Units (Đơn vị đo, Độ chính xác, Snap)"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "template"; Title = "Template (.skp) & Đường dẫn Template mặc định"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "general_prefs"; Title = "Cài đặt chung (AutoSave, Chuột, Đường gióng, Ảnh)"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "plugin_prefs";  Title = "Cài đặt Plugin & Extensions (ABF, ZSU, Curic...)"; DefaultChecked = $true },
        [PSCustomObject]@{ Id = "plugins_files"; Title = "Thư mục Plugins (.rb & dữ liệu cài đặt plugin)"; DefaultChecked = $false }
    )
}

function Add-SyncChecklistRows {
    param(
        [System.Windows.Forms.Panel]$ContainerPanel,
        [int]$RowWidth = 680
    )
    $cats = Get-SyncCategoryDefinitions
    $controls = @{}
    $y = 8
    $rowH = 48

    foreach ($cat in $cats) {
        $rowPanel = New-Object System.Windows.Forms.Panel
        $rowPanel.Location = New-Object System.Drawing.Point(8, $y)
        $rowPanel.Size = New-Object System.Drawing.Size($RowWidth, $rowH)
        $rowPanel.BackColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
        $rowPanel.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle

        $chk = New-Object System.Windows.Forms.CheckBox
        $chk.Location = New-Object System.Drawing.Point(10, 4)
        $chk.Size = New-Object System.Drawing.Size(($RowWidth - 20), 21)
        $chk.UseMnemonic = $false
        $chk.Text = $cat.Title
        $chk.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
        $chk.Checked = $cat.DefaultChecked
        $chk.Tag = $cat.Id

        $lblSub = New-Object System.Windows.Forms.Label
        $lblSub.Location = New-Object System.Drawing.Point(28, 25)
        $lblSub.Size = New-Object System.Drawing.Size(($RowWidth - 36), 18)
        $lblSub.UseMnemonic = $false
        $lblSub.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
        $lblSub.ForeColor = [System.Drawing.Color]::FromArgb(75, 85, 99)
        $lblSub.Text = "..."

        $rowPanel.Controls.Add($chk)
        $rowPanel.Controls.Add($lblSub)
        $ContainerPanel.Controls.Add($rowPanel)

        $controls[$cat.Id] = [PSCustomObject]@{
            Id       = $cat.Id
            Title    = $cat.Title
            RowPanel = $rowPanel
            CheckBox = $chk
            SubLabel = $lblSub
        }
        $y += ($rowH + 5)
    }
    return $controls
}

function New-TopMostOwner {
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $owner.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $owner.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $owner.Size = New-Object System.Drawing.Size(1, 1)
    $owner.Opacity = 0
    $owner.ShowInTaskbar = $false
    $owner.Show()
    $owner.Activate()
    return $owner
}

function Set-FormForeground {
    param([System.Windows.Forms.Form]$TargetForm)
    if ($null -eq $TargetForm) { return }
    try {
        if (-not ("WinFocusHelper" -as [type])) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class WinFocusHelper {
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hWnd);
}
"@
        }
        if ($TargetForm.WindowState -eq [System.Windows.Forms.FormWindowState]::Minimized) {
            $TargetForm.WindowState = [System.Windows.Forms.FormWindowState]::Normal
        }
        $TargetForm.TopMost = $true
        $TargetForm.BringToFront()
        $TargetForm.Activate()
        [void][WinFocusHelper]::ShowWindow($TargetForm.Handle, 9)
        [void][WinFocusHelper]::BringWindowToTop($TargetForm.Handle)
        [void][WinFocusHelper]::SetForegroundWindow($TargetForm.Handle)
        $TargetForm.TopMost = $false
    }
    catch {}
}

function Open-ClvAuthorZalo {
    $zaloUrl = "https://zalo.me/0394096677"
    try {
        Start-Process $zaloUrl
    }
    catch {
        [void](Show-SyncMessageBox -Text "Zalo / Hotline: 0394096677 (CLV)`nLiên kết: $zaloUrl" -Caption "Liên hệ tác giả CLV" -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) -Icon ([System.Windows.Forms.MessageBoxIcon]::Information))
    }
}

function Add-ClvAuthorBox {
    param(
        [System.Windows.Forms.Form]$ParentForm,
        [string]$AssetsDir,
        [int]$X = 594,
        [int]$Y = 500
    )
    $grpAuthor = New-Object System.Windows.Forms.GroupBox
    $grpAuthor.Location = New-Object System.Drawing.Point($X, $Y)
    $grpAuthor.Size = New-Object System.Drawing.Size(134, 134)
    $grpAuthor.Text = " Tác Giả "
    $grpAuthor.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $grpAuthor.ForeColor = [System.Drawing.Color]::FromArgb(102, 102, 102)
    $grpAuthor.Cursor = [System.Windows.Forms.Cursors]::Hand
    $grpAuthor.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right

    $tip = New-Object System.Windows.Forms.ToolTip
    $tip.SetToolTip($grpAuthor, "Click để liên hệ Zalo CLV (0394096677)")

    $logoFile = if ($AssetsDir) { Join-Path $AssetsDir "logo_clv.png" } else { "" }
    $script:clvBmp = $null
    if ($logoFile -and (Test-Path -LiteralPath $logoFile)) {
        try {
            $bytes = [System.IO.File]::ReadAllBytes($logoFile)
            $ms = New-Object System.IO.MemoryStream(, $bytes)
            $rawImg = [System.Drawing.Image]::FromStream($ms)
            $script:clvBmp = New-Object System.Drawing.Bitmap($rawImg)
            $rawImg.Dispose()
            $ms.Dispose()

            $pic = New-Object System.Windows.Forms.PictureBox
            $pic.Location = New-Object System.Drawing.Point(29, 20)
            $pic.Size = New-Object System.Drawing.Size(76, 76)
            $pic.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
            $pic.BackColor = [System.Drawing.Color]::White
            $pic.Image = $script:clvBmp
            $pic.Cursor = [System.Windows.Forms.Cursors]::Hand
            $pic.Add_Click({ Open-ClvAuthorZalo })
            $tip.SetToolTip($pic, "Click để liên hệ Zalo CLV (0394096677)")
            $grpAuthor.Controls.Add($pic)
        }
        catch {}
    }

    $lblClv = New-Object System.Windows.Forms.Label
    $lblClv.Location = New-Object System.Drawing.Point(4, 100)
    $lblClv.Size = New-Object System.Drawing.Size(126, 26)
    $lblClv.Text = "Tạo bởi CLV"
    $lblClv.Font = New-Object System.Drawing.Font("Segoe UI", 10.5, [System.Drawing.FontStyle]::Bold)
    $lblClv.ForeColor = [System.Drawing.Color]::FromArgb(179, 0, 0)
    $lblClv.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $lblClv.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblClv.Add_Click({ Open-ClvAuthorZalo })
    $tip.SetToolTip($lblClv, "Click để liên hệ Zalo CLV (0394096677)")
    $grpAuthor.Controls.Add($lblClv)

    $grpAuthor.Add_Click({ Open-ClvAuthorZalo })
    $ParentForm.Add_FormClosed({
            if ($script:clvBmp) {
                try { $script:clvBmp.Dispose() } catch {}
                $script:clvBmp = $null
            }
        })
    $ParentForm.Controls.Add($grpAuthor)
    return $grpAuthor
}

function Show-SyncMessageBox {
    param(
        [string]$Text,
        [string]$Caption,
        [System.Windows.Forms.MessageBoxButtons]$Buttons = [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]$Icon = [System.Windows.Forms.MessageBoxIcon]::Information
    )
    $owner = New-TopMostOwner
    try {
        return [System.Windows.Forms.MessageBox]::Show($owner, $Text, $Caption, $Buttons, $Icon)
    }
    finally {
        $owner.Dispose()
    }
}

function Set-FormIconSafe {
    param(
        [System.Windows.Forms.Form]$TargetForm,
        [string]$IconPath
    )
    if ($null -eq $TargetForm -or -not $IconPath -or -not (Test-Path -LiteralPath $IconPath)) { return }
    try {
        $ico = New-Object System.Drawing.Icon($IconPath)
        $TargetForm.Icon = $ico
        $TargetForm.Add_FormClosed({
            try { if ($ico) { $ico.Dispose() } } catch {}
        }.GetNewClosure())
    } catch {}
}

function Show-SyncReportDialog {
    param(
        [string]$WindowTitle,
        [string]$HeaderTitle,
        [string]$HeaderSubTitle,
        [System.Drawing.Color]$HeaderColor,
        [string]$ReportBody,
        [string]$SelectFilePath = "",
        [string]$OpenFolderPath = "",
        [string]$OpenButtonText = "Mở thư mục chứa file",
        [string]$IconPath = ""
    )
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $workArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $dlgH = [Math]::Min(580, [Math]::Max(420, $workArea.Height - 60))

    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = $WindowTitle
    $dlg.Size = New-Object System.Drawing.Size(720, $dlgH)
    $dlg.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $dlg.BackColor = [System.Drawing.Color]::White
    $dlg.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
    if ($IconPath) { Set-FormIconSafe -TargetForm $dlg -IconPath $IconPath }

    $pnlHead = New-Object System.Windows.Forms.Panel
    $pnlHead.Dock = [System.Windows.Forms.DockStyle]::Top
    $pnlHead.Height = 56
    $pnlHead.BackColor = $HeaderColor

    $lblH = New-Object System.Windows.Forms.Label
    $lblH.Location = New-Object System.Drawing.Point(16, 8)
    $lblH.Size = New-Object System.Drawing.Size(670, 22)
    $lblH.UseMnemonic = $false
    $lblH.ForeColor = [System.Drawing.Color]::White
    $lblH.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
    $lblH.Text = $HeaderTitle

    $lblS = New-Object System.Windows.Forms.Label
    $lblS.Location = New-Object System.Drawing.Point(16, 31)
    $lblS.Size = New-Object System.Drawing.Size(670, 18)
    $lblS.UseMnemonic = $false
    $lblS.ForeColor = [System.Drawing.Color]::FromArgb(240, 249, 255)
    $lblS.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblS.Text = $HeaderSubTitle
    $pnlHead.Controls.AddRange(@($lblH, $lblS))

    $pnlFoot = New-Object System.Windows.Forms.Panel
    $pnlFoot.Dock = [System.Windows.Forms.DockStyle]::Bottom
    $pnlFoot.Height = 52
    $pnlFoot.BackColor = [System.Drawing.Color]::FromArgb(248, 250, 252)

    $btnClose = New-Object System.Windows.Forms.Button
    $btnClose.Size = New-Object System.Drawing.Size(110, 32)
    $btnClose.Location = New-Object System.Drawing.Point(580, 10)
    $btnClose.Text = "Đóng"
    $btnClose.BackColor = $HeaderColor
    $btnClose.ForeColor = [System.Drawing.Color]::White
    $btnClose.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnClose.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $btnClose.Add_Click({ $dlg.Close() })
    $pnlFoot.Controls.Add($btnClose)

    if ($SelectFilePath -or $OpenFolderPath) {
        $btnOpen = New-Object System.Windows.Forms.Button
        $btnOpen.Size = New-Object System.Drawing.Size(190, 32)
        $btnOpen.Location = New-Object System.Drawing.Point(16, 10)
        $btnOpen.Text = $OpenButtonText
        $btnOpen.Add_Click({
                try {
                    if ($SelectFilePath -and (Test-Path -LiteralPath $SelectFilePath)) {
                        Start-Process "explorer.exe" -ArgumentList ('/select,"' + $SelectFilePath + '"')
                    }
                    elseif ($OpenFolderPath -and (Test-Path -LiteralPath $OpenFolderPath)) {
                        Start-Process "explorer.exe" -ArgumentList ('"' + $OpenFolderPath + '"')
                    }
                }
                catch {}
            })
        $pnlFoot.Controls.Add($btnOpen)
    }

    $lblFootClv = New-Object System.Windows.Forms.Label
    $lblFootClv.Location = New-Object System.Drawing.Point(220, 16)
    $lblFootClv.Size = New-Object System.Drawing.Size(340, 20)
    $lblFootClv.Text = "Tạo bởi CLV • Zalo hỗ trợ: 0394096677"
    $lblFootClv.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lblFootClv.ForeColor = [System.Drawing.Color]::FromArgb(179, 0, 0)
    $lblFootClv.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $lblFootClv.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblFootClv.Add_Click({ Open-ClvAuthorZalo })
    $pnlFoot.Controls.Add($lblFootClv)

    $txtReport = New-Object System.Windows.Forms.TextBox
    $txtReport.Multiline = $true
    $txtReport.ReadOnly = $true
    $txtReport.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
    $txtReport.WordWrap = $true
    $txtReport.BackColor = [System.Drawing.Color]::FromArgb(250, 251, 252)
    $txtReport.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $txtReport.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
    $txtReport.Location = New-Object System.Drawing.Point(16, 68)
    $txtReport.Size = New-Object System.Drawing.Size(674, ($dlg.ClientSize.Height - 56 - 52 - 24))
    $txtReport.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $txtReport.Text = ($ReportBody -replace "`r?`n", "`r`n")
    $txtReport.SelectionStart = 0
    $txtReport.SelectionLength = 0

    $dlg.Controls.AddRange(@($txtReport, $pnlHead, $pnlFoot))
    $dlg.AcceptButton = $btnClose
    $dlg.CancelButton = $btnClose
    $dlg.Add_Shown({
            Set-FormForeground $dlg
            $btnClose.Focus()
        })

    [void]$dlg.ShowDialog()
    $dlg.Dispose()
}

function Show-UserGuideDialog {
    param([string]$ToolDir)
    $docFile = Join-Path $ToolDir "HUONG_DAN_SU_DUNG.txt"
    $icoFile = Join-Path $ToolDir "assets\app_icon.ico"
    if (-not (Test-Path -LiteralPath $docFile)) {
        [void](Show-SyncMessageBox -Text "Không tìm thấy file hướng dẫn:`n$docFile" -Caption "Thiếu file hướng dẫn" -Buttons ([System.Windows.Forms.MessageBoxButtons]::OK) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning))
        return
    }
    $docText = [System.IO.File]::ReadAllText($docFile, [System.Text.Encoding]::UTF8)
    Show-SyncReportDialog `
        -WindowTitle "Hướng Dẫn Sử Dụng - SketchUp Sync v2.0" `
        -HeaderTitle "HƯỚNG DẪN SỬ DỤNG CÔNG CỤ SKETCHUP SYNC v2.0" `
        -HeaderSubTitle "Sao Lưu & Khôi Phục Giao Diện, Shortcuts, Template, Plugins" `
        -HeaderColor ([System.Drawing.Color]::FromArgb(24, 90, 157)) `
        -ReportBody $docText `
        -SelectFilePath $docFile `
        -OpenButtonText "Mở thư mục chứa file" `
        -IconPath $icoFile
}

# ------------------------------------------------------------------------------
# 8. PHÁT HIỆN NHIỀU CỬA SỔ SKETCHUP & ĐÓNG AN TOÀN (KHÔNG LÀM MẤT CẤU HÌNH)
# ------------------------------------------------------------------------------
function Get-RunningSketchUpWindows {
    $list = @()
    Get-Process -Name "SketchUp" -ErrorAction SilentlyContinue | ForEach-Object {
        $p = $_
        $ver = "SketchUp"
        try {
            $exePath = $p.Path
            if (-not $exePath) { $exePath = $p.MainModule.FileName }
            if ($exePath -match "SketchUp\s*(20\d{2})") {
                $ver = "SketchUp $($matches[1])"
            }
            else {
                $pv = $p.MainModule.FileVersionInfo.ProductVersion
                if ($pv -match "^(\d{2})\.") {
                    $ver = "SketchUp 20$($matches[1])"
                }
            }
        }
        catch {}

        $title = [string]$p.MainWindowTitle
        if ([string]::IsNullOrWhiteSpace($title)) {
            $title = "(Chưa có tên file / Đang mở hộp thoại)"
        }
        $list += [PSCustomObject]@{
            Id          = $p.Id
            VersionName = $ver
            Title       = $title.Trim()
            StartTime   = $(try { $p.StartTime } catch { [datetime]::MinValue })
            Process     = $p
        }
    }
    return $list
}

function Close-SketchUpGracefully {
    param(
        [string]$VersionFilter = "",
        [int]$TimeoutSeconds = 12
    )
    $procs = @(Get-RunningSketchUpWindows)
    if ($VersionFilter) {
        $procs = @($procs | Where-Object { $_.VersionName -eq $VersionFilter })
    }
    if ($procs.Count -eq 0) { return $true }

    foreach ($item in $procs) {
        try {
            if (-not $item.Process.HasExited) {
                [void]$item.Process.CloseMainWindow()
            }
        }
        catch {}
    }

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $alive = @()
        foreach ($item in $procs) {
            try {
                if (-not $item.Process.HasExited) { $alive += $item }
            }
            catch {}
        }
        if ($alive.Count -eq 0) {
            Start-Sleep -Milliseconds 700
            return $true
        }
        Start-Sleep -Milliseconds 300
    }
    return $false
}
