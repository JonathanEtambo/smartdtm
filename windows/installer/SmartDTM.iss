#ifndef AppVersion
  #error Pass /DAppVersion=1.0.1 to ISCC.
#endif
#ifndef BuildNumber
  #error Pass /DBuildNumber=2 to ISCC.
#endif
#define AppName "SmartDTM"
#define ReleaseRoot AddBackslash(SourcePath) + "..\\..\\build\\windows\\x64\\runner\\Release"

[Setup]
AppId={{E3282657-91F6-47A2-B269-6B482179D814}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Église DTM
AppPublisherURL=https://eglisedtm.org
AppSupportURL=https://eglisedtm.org
AppUpdatesURL=https://eglisedtm.org/telecharger
DefaultDirName={localappdata}\Programs\SmartDTM
DefaultGroupName=SmartDTM
PrivilegesRequired=lowest
UsePreviousAppDir=yes
OutputDir={#SourcePath}..\..\release
OutputBaseFilename=SmartDTM-{#AppVersion}+{#BuildNumber}-setup
SetupIconFile={#SourcePath}..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\smartdtm.exe
Compression=lzma2
SolidCompression=yes
CloseApplications=yes
RestartApplications=no
MinVersion=10.0

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le bureau"; GroupDescription: "Raccourcis :"; Flags: unchecked

[Files]
Source: "{#ReleaseRoot}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\SmartDTM"; Filename: "{app}\smartdtm.exe"
Name: "{userdesktop}\SmartDTM"; Filename: "{app}\smartdtm.exe"; Tasks: desktopicon
