unit RhemAliceFood.Setup.Completion;

interface

uses System.SysUtils;

type
  TSetupCompletion = class
  public
    class function TabletUrls(const APublicHost: string; const AHttpsPort: Integer;
      const AAddresses: TArray<string>; const AComputerName: string): TArray<string>; static;
    // Uses the interactive Explorer session, rather than inheriting the Setup's elevated token.
    class procedure OpenInUserSession(const ATarget, ADirectory: string); static;
    // Atalho "RhemAlice-Food" na Área de Trabalho pública (todos os usuários do computador).
    class function CreateDesktopShortcut(const ATarget, ADirectory: string): string; static;
    // Remove o atalho "RhemAlice-Food" só se ele apontar para dentro de AFolder (nunca o de outra instalação).
    class function RemoveDesktopShortcut(const AFolder: string): Boolean; static;
  end;

implementation

uses Winapi.Windows, Winapi.ActiveX, Winapi.ShlObj, System.Win.ComObj, System.Variants,
  System.StrUtils, SHDocVw;

class function TSetupCompletion.TabletUrls(const APublicHost: string; const AHttpsPort: Integer;
  const AAddresses: TArray<string>; const AComputerName: string): TArray<string>;
var
  Candidate, Host, Url: string;
  Hosts: TArray<string>;
begin
  Result := nil;
  if Trim(APublicHost) <> '' then
    Hosts := [Trim(APublicHost)]
  else
    Hosts := AAddresses;
  if Length(Hosts) = 0 then
    Hosts := [AComputerName];
  for Candidate in Hosts do
  begin
    Host := Trim(Candidate);
    if (Host = '') or SameText(Host, 'localhost') or Host.StartsWith('127.') or
       Host.StartsWith('169.254.') or (Host = '0.0.0.0') or (Host = '::1') then
      Continue;
    if Host.Contains(':') and not Host.StartsWith('[') then
      Host := '[' + Host + ']';
    Url := Format('https://%s:%d/tablet', [Host, AHttpsPort]);
    if not MatchText(Url, Result) then
      Result := Result + [Url];
  end;
  if (Length(Result) = 0) and (APublicHost = '') and (AComputerName <> '') then
    Result := TabletUrls(AComputerName, AHttpsPort, [], '');
end;

procedure OpenFromExplorer(const ATarget, ADirectory: string);
var
  Windows: IShellWindows;
  Desktop: IDispatch;
  Provider: Winapi.ActiveX.IServiceProvider;
  Browser: IShellBrowser;
  View: IShellView;
  Background: IDispatch;
  FolderView: IShellFolderViewDual;
  ShellApplication: IDispatch;
  Shell: IShellDispatch2;
  Handle: Integer;
begin
  // Microsoft Execute In Explorer pattern: ask the original user's Explorer to launch.
  Windows := CoShellWindows.Create;
  Desktop := Windows.FindWindowSW(CSIDL_DESKTOP, Unassigned, SWC_DESKTOP, Handle, SWFO_NEEDDISPATCH);
  if Desktop = nil then
    raise EInvalidOpException.Create('A sessão do Windows Explorer não está disponível.');
  Provider := Desktop as Winapi.ActiveX.IServiceProvider;
  OleCheck(Provider.QueryService(SID_STopLevelBrowser, IShellBrowser, Browser));
  OleCheck(Browser.QueryActiveShellView(View));
  OleCheck(View.GetItemObject(SVGIO_BACKGROUND, IDispatch, Pointer(Background)));
  FolderView := Background as IShellFolderViewDual;
  OleCheck(FolderView.get_Application(ShellApplication));
  Shell := ShellApplication as IShellDispatch2;
  OleCheck(Shell.ShellExecute(ATarget, '', ADirectory, 'open', SW_SHOWNORMAL));
end;

class function TSetupCompletion.CreateDesktopShortcut(const ATarget, ADirectory: string): string;
var
  Folder: array[0..MAX_PATH] of Char;
  Link: IShellLink;
begin
  if SHGetFolderPath(0, CSIDL_COMMON_DESKTOPDIRECTORY, 0, SHGFP_TYPE_CURRENT, Folder) <> S_OK then
    raise EInvalidOpException.Create('A Área de Trabalho pública não foi encontrada.');
  Result := IncludeTrailingPathDelimiter(string(Folder)) + 'RhemAlice-Food.lnk';
  OleCheck(CoInitializeEx(nil, COINIT_APARTMENTTHREADED));
  try
    Link := CreateComObject(CLSID_ShellLink) as IShellLink;
    OleCheck(Link.SetPath(PChar(ATarget)));
    OleCheck(Link.SetWorkingDirectory(PChar(ADirectory)));
    OleCheck(Link.SetIconLocation(PChar(ATarget), 0));
    OleCheck(Link.SetDescription('RhemAlice-Food'));
    OleCheck((Link as IPersistFile).Save(PChar(Result), True));
  finally
    CoUninitialize;
  end;
end;

class function TSetupCompletion.RemoveDesktopShortcut(const AFolder: string): Boolean;
var
  Folder, Target: array[0..MAX_PATH] of Char;
  Link: IShellLink;
  Data: TWin32FindData;
  FileName: string;
begin
  Result := False;
  if SHGetFolderPath(0, CSIDL_COMMON_DESKTOPDIRECTORY, 0, SHGFP_TYPE_CURRENT, Folder) <> S_OK then
    Exit;
  FileName := IncludeTrailingPathDelimiter(string(Folder)) + 'RhemAlice-Food.lnk';
  if not FileExists(FileName) then
    Exit;
  OleCheck(CoInitializeEx(nil, COINIT_APARTMENTTHREADED));
  try
    Link := CreateComObject(CLSID_ShellLink) as IShellLink;
    OleCheck((Link as IPersistFile).Load(PChar(FileName), STGM_READ));
    OleCheck(Link.GetPath(Target, MAX_PATH, Data, 0));
    if StartsText(IncludeTrailingPathDelimiter(AFolder), string(Target)) then
      Result := Winapi.Windows.DeleteFile(PChar(FileName));
  finally
    Link := nil;
    CoUninitialize;
  end;
end;

class procedure TSetupCompletion.OpenInUserSession(const ATarget, ADirectory: string);
begin
  OleCheck(CoInitializeEx(nil, COINIT_APARTMENTTHREADED));
  try
    OpenFromExplorer(ATarget, ADirectory);
  finally
    CoUninitialize;
  end;
end;

end.
