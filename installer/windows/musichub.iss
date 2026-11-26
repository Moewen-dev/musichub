; Inno-Setup-Skript für MusicHub (Pflichtenheft Kap. 11).
; Aufruf über tool/release_windows.ps1, das AppVersion und SourceDir setzt:
;   ISCC.exe /DAppVersion=0.1.0 /DSourceDir=...\Release /DOutputDir=...\dist musichub.iss
;
; Installation ohne Administratorrechte nach %LOCALAPPDATA%\Programs\MusicHub.
; Die Daten (Datenbank, Backups, Protokoll) liegen getrennt im App-Datenordner
; und bleiben bei Updates und Deinstallation erhalten.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\dist"
#endif

[Setup]
AppId={{EDB260E4-F872-4E3C-8008-2A88DBF008E8}
AppName=MusicHub
AppVersion={#AppVersion}
AppVerName=MusicHub {#AppVersion}
AppPublisher=MusicHub
DefaultDirName={localappdata}\Programs\MusicHub
DefaultGroupName=MusicHub
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir={#OutputDir}
OutputBaseFilename=MusicHub-{#AppVersion}-Setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\musichub.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Laufende App vor dem Update schließen lassen.
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "german"; MessagesFile: "compiler:Languages\German.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\MusicHub"; Filename: "{app}\musichub.exe"
Name: "{autodesktop}\MusicHub"; Filename: "{app}\musichub.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\musichub.exe"; Description: "{cm:LaunchProgram,MusicHub}"; Flags: nowait postinstall skipifsilent
