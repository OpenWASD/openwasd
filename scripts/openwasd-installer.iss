; OpenWASD Windows-only executable installer (Inno Setup 6.1+)
; Prompts the user to download & install required/optional Windows dependencies
; (ViGEmBus, HidHide, Visual C++ x64 Runtime) before installing OpenWASD itself.

#define MyAppName "OpenWASD"
#define MyAppVersion "0.1.0"
#define MyAppPublisher "OpenWASD Contributors"
#define MyAppURL "https://www.openwasd.com"
#define MyAppExeName "openwasd_app.exe"

#define ViGEmUrl "https://github.com/nefarius/ViGEmBus/releases/download/v1.22.0/ViGEmBus_1.22.0_x64_x86_arm64.exe"
#define ViGEmFile "ViGEmBus_1.22.0_x64_x86_arm64.exe"
#define HidHideUrl "https://github.com/nefarius/HidHide/releases/download/v1.5.230.0/HidHide_1.5.230.0_x64.exe"
#define HidHideFile "HidHide_1.5.230.0_x64.exe"
#define VCRedistUrl "https://aka.ms/vs/17/release/vc_redist.x64.exe"
#define VCRedistFile "vc_redist.x64.exe"

[Setup]
AppId={{8F9E4A12-3D2C-4E7A-9C55-71B0D9F4A201}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL=https://github.com/OpenWASD/openwasd/issues
AppUpdatesURL=https://github.com/OpenWASD/openwasd/releases
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
AllowNoIcons=yes
LicenseFile=..\LICENSE
OutputDir=..
OutputBaseFilename=OpenWASD-Setup-x64
SetupIconFile=..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\app\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent runasoriginaluser

[Code]
var
  DependenciesPage: TInputOptionWizardPage;
  DownloadPage: TDownloadWizardPage;
  ViGEmIndex: Integer;
  HidHideIndex: Integer;
  VCRedistIndex: Integer;

function IsViGEmInstalled: Boolean;
begin
  Result := RegKeyExists(HKEY_LOCAL_MACHINE, 'SYSTEM\CurrentControlSet\Services\ViGEmBus');
end;

function IsHidHideInstalled: Boolean;
begin
  Result := RegKeyExists(HKEY_LOCAL_MACHINE, 'SYSTEM\CurrentControlSet\Services\HidHide');
end;

function IsVCRedistInstalled: Boolean;
var
  InstalledVal: Cardinal;
begin
  Result :=
    RegQueryDWordValue(
      HKEY_LOCAL_MACHINE,
      'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64',
      'Installed',
      InstalledVal
    ) and (InstalledVal = 1);
end;

function OnDownloadProgress(const Url, FileName: String; const Progress, ProgressMax: Int64): Boolean;
begin
  if Progress = ProgressMax then
    Log(Format('Successfully downloaded %s to %s', [Url, FileName]));
  Result := True;
end;

procedure InitializeWizard;
var
  ViGEmInstalled: Boolean;
  HidHideInstalled: Boolean;
  VCRedistInstalled: Boolean;
begin
  ViGEmInstalled := IsViGEmInstalled;
  HidHideInstalled := IsHidHideInstalled;
  VCRedistInstalled := IsVCRedistInstalled;

  DependenciesPage := CreateInputOptionPage(
    wpSelectTasks,
    'Windows Controller Dependencies',
    'Select dependencies to download and install before OpenWASD.',
    'OpenWASD can download official Windows drivers and runtimes directly from their publishers before installing the app. Uncheck any item you want to skip.',
    False,
    False
  );

  if ViGEmInstalled then
    ViGEmIndex := DependenciesPage.Add('ViGEmBus Virtual Controller Driver v1.22.0 (Already installed)')
  else
    ViGEmIndex := DependenciesPage.Add('ViGEmBus Virtual Controller Driver v1.22.0 (Required for Xbox 360 output)');

  if HidHideInstalled then
    HidHideIndex := DependenciesPage.Add('HidHide Device Hiding Driver v1.5.230 (Already installed)')
  else
    HidHideIndex := DependenciesPage.Add('HidHide Device Hiding Driver v1.5.230 (Optional - prevents double input)');

  if VCRedistInstalled then
    VCRedistIndex := DependenciesPage.Add('Microsoft Visual C++ x64 Runtime (Already installed)')
  else
    VCRedistIndex := DependenciesPage.Add('Microsoft Visual C++ x64 Runtime (Required on fresh Windows PCs)');

  // Pre-check missing required dependencies; leave optional HidHide opt-in
  DependenciesPage.Values[ViGEmIndex] := not ViGEmInstalled;
  DependenciesPage.Values[HidHideIndex] := False;
  DependenciesPage.Values[VCRedistIndex] := not VCRedistInstalled;

  DownloadPage := CreateDownloadPage(
    'Downloading Dependencies',
    'Downloading selected Windows dependencies from their official releases...',
    @OnDownloadProgress
  );
end;

function UpdateReadyMemo(
  Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String
): String;
var
  Deps: String;
begin
  Result := '';
  if MemoDirInfo <> '' then
    Result := Result + MemoDirInfo + NewLine + NewLine;
  if MemoTasksInfo <> '' then
    Result := Result + MemoTasksInfo + NewLine + NewLine;

  Deps := '';
  if DependenciesPage.Values[VCRedistIndex] then
    Deps := Deps + Space + 'Microsoft Visual C++ x64 Runtime' + NewLine;
  if DependenciesPage.Values[ViGEmIndex] then
    Deps := Deps + Space + 'ViGEmBus Virtual Controller Driver (v1.22.0)' + NewLine;
  if DependenciesPage.Values[HidHideIndex] then
    Deps := Deps + Space + 'HidHide Device Hiding Driver (v1.5.230)' + NewLine;

  Result := Result + 'Dependencies to download and install first:' + NewLine;
  if Deps = '' then
    Result := Result + Space + '(None selected)' + NewLine
  else
    Result := Result + Deps;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  HasDownloads: Boolean;
begin
  Result := True;

  if CurPageID = wpReady then
  begin
    DownloadPage.Clear;
    HasDownloads := False;

    if DependenciesPage.Values[VCRedistIndex] then
    begin
      DownloadPage.Add('{#VCRedistUrl}', '{#VCRedistFile}', '');
      HasDownloads := True;
    end;

    if DependenciesPage.Values[ViGEmIndex] then
    begin
      DownloadPage.Add('{#ViGEmUrl}', '{#ViGEmFile}', '');
      HasDownloads := True;
    end;

    if DependenciesPage.Values[HidHideIndex] then
    begin
      DownloadPage.Add('{#HidHideUrl}', '{#HidHideFile}', '');
      HasDownloads := True;
    end;

    if HasDownloads then
    begin
      DownloadPage.Show;
      try
        try
          DownloadPage.Download;
        except
          if DownloadPage.AbortedByUser then
          begin
            Log('Dependency download cancelled by user.');
            Result := False;
          end
          else
          begin
            Result :=
              MsgBox(
                'Failed to download one or more dependencies:' + #13#10 +
                GetExceptionMessage + #13#10#13#10 +
                'Do you want to continue installing OpenWASD anyway? (You can install ViGEmBus/HidHide manually later.)',
                mbConfirmation,
                MB_YESNO
              ) = IDYES;
          end;
        end;
      finally
        DownloadPage.Hide;
      end;
    end;
  end;
end;

procedure RunDownloadedInstaller(const FileName, Params, LabelText: String; var NeedsRestart: Boolean);
var
  FullPath: String;
  ResultCode: Integer;
begin
  FullPath := ExpandConstant('{tmp}\' + FileName);
  if not FileExists(FullPath) then
    Exit;

  WizardForm.StatusLabel.Caption := LabelText;
  if Exec(FullPath, Params, '', SW_SHOWNORMAL, ewWaitUntilTerminated, ResultCode) then
  begin
    Log(Format('%s exited with code %d', [FileName, ResultCode]));
    if ResultCode = 3010 then
      NeedsRestart := True;
  end
  else
  begin
    Log(Format('Failed to launch %s (error %d)', [FileName, ResultCode]));
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  // Install selected dependencies first, before extracting OpenWASD files
  if DependenciesPage.Values[VCRedistIndex] then
    RunDownloadedInstaller('{#VCRedistFile}', '/install /passive /norestart', 'Installing Microsoft Visual C++ x64 Runtime...', NeedsRestart);

  if DependenciesPage.Values[ViGEmIndex] then
    RunDownloadedInstaller('{#ViGEmFile}', '/passive /norestart', 'Installing ViGEmBus virtual controller driver...', NeedsRestart);

  if DependenciesPage.Values[HidHideIndex] then
    RunDownloadedInstaller('{#HidHideFile}', '/passive /norestart', 'Installing HidHide device hiding driver...', NeedsRestart);

  Result := '';
end;
