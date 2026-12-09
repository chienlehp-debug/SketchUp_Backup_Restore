; Inno Setup Script cho Bo Cong Cu Sao Luu & Khoi Phuc Giao Dien SketchUp v2.0
; Tac gia: CLV Design (Zalo: 0394096677)

#define MyAppName "Backup Sketchup V2.0"
#define MyAppVersion "2.0"
#define MyAppPublisher "CLV Design"
#define MyAppBatName "CONG_CU_GIAO_DIEN_SKETCHUP.bat"

[Setup]
AppId={{9F570A21-D274-4F93-8E1A-7A7D7E9F44E2}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\SaoLuu_KhoiPhuc_GiaoDien_SketchUp
DefaultGroupName={#MyAppName}
AllowNoIcons=yes
OutputDir=dist
OutputBaseFilename=Backup_Sketchup_V2.0_Setup
SetupIconFile=assets\app_icon.ico
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
CloseApplications=yes
RestartApplications=no
DisableWelcomePage=no

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "CONG_CU_GIAO_DIEN_SKETCHUP.bat"; DestDir: "{app}"; Flags: ignoreversion
Source: "1_SAO_LUU_GIAO_DIEN.bat"; DestDir: "{app}"; Flags: ignoreversion
Source: "2_KHOI_PHUC_GIAO_DIEN.bat"; DestDir: "{app}"; Flags: ignoreversion
Source: "sao_luu.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "khoi_phuc.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "lib_sketchup_sync.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "HUONG_DAN_SU_DUNG.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "assets\*"; DestDir: "{app}\assets"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppBatName}"; IconFilename: "{app}\assets\app_icon.ico"
Name: "{group}\Sao Luu Giao Dien SketchUp v2.0"; Filename: "{app}\1_SAO_LUU_GIAO_DIEN.bat"; IconFilename: "{app}\assets\backup_icon.ico"
Name: "{group}\Khoi Phuc Giao Dien SketchUp v2.0"; Filename: "{app}\2_KHOI_PHUC_GIAO_DIEN.bat"; IconFilename: "{app}\assets\restore_icon.ico"
Name: "{group}\Huong Dan Su Dung"; Filename: "{app}\HUONG_DAN_SU_DUNG.txt"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppBatName}"; IconFilename: "{app}\assets\app_icon.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppBatName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent shellexec
