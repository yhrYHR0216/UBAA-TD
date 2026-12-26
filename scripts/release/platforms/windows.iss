; 安装器身份固定，后续版本覆盖安装到同一目录。
#ifndef AppVersion
  #error AppVersion 必须由发布工作流提供
#endif
[Setup]
AppId={{CB455221-F68B-43DD-9A9F-044308BB5386}
AppName=UBAA-TD
AppVersion={#AppVersion}
AppPublisher=UBAA-TD
DefaultDirName={localappdata}\Programs\UBAA-TD
DefaultGroupName=UBAA-TD
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=../../../dist/release/public
OutputBaseFilename=UBAA-TD-{#AppVersion}-windows-x64
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\UBAA.exe
[Files]
Source: "../../../apps/ubaa_flutter/build/windows/x64/runner/Release/*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\UBAA-TD"; Filename: "{app}\UBAA.exe"
Name: "{autodesktop}\UBAA-TD"; Filename: "{app}\UBAA.exe"; Tasks: desktopicon
[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; Flags: unchecked
[Run]
Filename: "{app}\UBAA.exe"; Description: "启动 UBAA-TD"; Flags: nowait postinstall skipifsilent
