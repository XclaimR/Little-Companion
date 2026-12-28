; The Windows installer, built by package.ps1 with Inno Setup 6. For this user only, so it needs no administrator.
; Saved pets (%LOCALAPPDATA%\LittleCompanion) are left alone, by updates and by uninstalling.
#define App "Little Companion"
#define RunKey "Software\Microsoft\Windows\CurrentVersion\Run"

[Setup]
AppId={{0B0C1C0E-6C0B-4E57-9B63-2D7B7C6E51A4}
AppName={#App}
AppVersion={#Version}
AppPublisher=Nishanth Korupolu
AppPublisherURL=https://github.com/XclaimR/Little-Companion
DefaultDirName={autopf}\{#App}
PrivilegesRequired=lowest
MinVersion=10.0.22000
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
OutputBaseFilename=LittleCompanion-Setup-arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputBaseFilename=LittleCompanion-Setup
#endif
SourceDir=..
OutputDir=dist
SetupIconFile=scripts\LittleCompanion.ico
UninstallDisplayIcon={app}\LittleCompanion.ico
WizardStyle=modern
DisableProgramGroupPage=yes
DisableDirPage=auto
UsePreviousTasks=no
Compression=lzma2
SolidCompression=yes
CloseApplications=force
RestartApplications=no

[Files]
Source: "dist\{#App}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "scripts\LittleCompanion.ico"; DestDir: "{app}"

[Icons]
Name: "{autoprograms}\{#App}"; Filename: "{app}\LittleCompanion.exe"; IconFilename: "{app}\LittleCompanion.ico"

[Tasks]
; Already on: nothing to ask, the app keeps the path up to date itself.
Name: openatlogin; Description: "Open at login, so your pet is there every morning"; Flags: unchecked; Check: not OpensAtLogin

[Registry]
; The same entry as "Open at login" in the app's menu.
Root: HKCU; Subkey: "{#RunKey}"; ValueType: string; ValueName: "{#App}"; ValueData: """{app}\LittleCompanion.exe"""; Tasks: openatlogin
Root: HKCU; Subkey: "{#RunKey}"; ValueType: none; ValueName: "{#App}"; Flags: dontcreatekey uninsdeletevalue

[Run]
Filename: "{app}\LittleCompanion.exe"; Description: "Meet your pet"; Flags: nowait postinstall skipifsilent

[Code]
function OpensAtLogin: Boolean;
begin
  Result := RegValueExists(HKCU, '{#RunKey}', '{#App}');
end;

{ Chooses Quit in a running pet's menu, so it saves first. This finds a copy from the zip too. }
procedure QuitPet;
var
  Pet: HWND;
  Tries: Integer;
begin
  Tries := 0;
  Pet := FindWindowByClassName('LCTray');
  if Pet = 0 then Exit;
  PostMessage(Pet, $0111, 3, 0);   { WM_COMMAND, Tray.choose(3) }
  while CheckForMutexes('LittleCompanion') and (Tries < 50) do begin
    Sleep(100);
    Tries := Tries + 1;
  end;
  Sleep(300);   { its files are let go just after }
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  QuitPet;
  Result := '';
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if Step = usUninstall then QuitPet;   { after "are you sure?" }
end;
