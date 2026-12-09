program RhemAliceFood.Setup;

// Assistente de instalação e atualização (Fase 9.6+). Elevado pelo manifest. Parâmetros:
//   --source <url|pasta>        origem das versões (padrão: pasta do próprio Setup, se tiver
//                               latest.json; senão DefaultReleaseSource)
//   --verify-only <pasta>       sem tela: confere manifesto, baixa e confere o pacote e extrai em
//                               <pasta>; código de saída 0 = ok (diagnóstico e testes)
// Modos: Servidor (padrão) ou Terminal (só o Desktop; escolhido na tela).
// Aberto de dentro da pasta instalada (servidor ou terminal), copia-se para %TEMP% e reabre de lá (para poder trocar os
// programas da pasta, inclusive ele mesmo).

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.IOUtils,
  Vcl.Forms,
  RhemAliceFood.UI.Theme in 'components\RhemAliceFood.UI.Theme.pas',
  RhemAliceFood.UI.Controls in 'components\RhemAliceFood.UI.Controls.pas',
  RhemAliceFood.UI.DataGrid in 'components\RhemAliceFood.UI.DataGrid.pas',
  RhemAliceFood.Application.Operations.Ports in 'Application\Operations\RhemAliceFood.Application.Operations.Ports.pas',
  RhemAliceFood.Infrastructure.Windows.Deployment in 'Infrastructure\Windows\RhemAliceFood.Infrastructure.Windows.Deployment.pas',
  RhemAliceFood.Setup.Release in 'setup\RhemAliceFood.Setup.Release.pas',
  RhemAliceFood.Setup.Terminal in 'setup\RhemAliceFood.Setup.Terminal.pas',
  RhemAliceFood.Setup.Engine in 'setup\RhemAliceFood.Setup.Engine.pas',
  RhemAliceFood.Setup.QrCode in 'setup\RhemAliceFood.Setup.QrCode.pas',
  RhemAliceFood.Setup.Completion in 'setup\RhemAliceFood.Setup.Completion.pas',
  RhemAliceFood.Setup.Main in 'setup\RhemAliceFood.Setup.Main.pas' {SetupForm},
  Vcl.Themes,
  Vcl.Styles;

{$IFDEF RHEMALICE_SETUP_SCRIPT_BUILD}
// Nome exclusivo: o .res da IDE nao substitui o manifesto do build oficial.
{$R 'RhemAliceFood.Setup.Manifest.res'}
{$ELSE}
{$R 'RhemAliceFood.Setup.res'}
{$ENDIF}

function Argument(const AName: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ParamCount - 1 do
    if SameText(ParamStr(I), AName) then
      Exit(ParamStr(I + 1));
end;

function HasSwitch(const AName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), AName) then
      Exit(True);
end;

function Quoted(const AText: string): string;
begin
  Result := '"' + AText + '"';
end;

function RelaunchFromTemp: Boolean;
var
  Installed, Terminal, Own, Copy_, Parameters: string;
  I: Integer;
begin
  Result := False;
  Own := ExtractFilePath(ParamStr(0));
  Installed := IncludeTrailingPathDelimiter(TSetupEngine.InstalledFolder);
  Terminal := TSetupEngine.TerminalFolder;
  if Terminal <> '' then
    Terminal := IncludeTrailingPathDelimiter(Terminal);
  // Servidor ou terminal: o Setup instalado na pasta dos programas troca os arquivos, inclusive ele mesmo.
  if not SameText(IncludeTrailingPathDelimiter(Own), Installed) and
    not ((Terminal <> '') and SameText(IncludeTrailingPathDelimiter(Own), Terminal)) then
    Exit;
  Copy_ := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Setup.exe');
  TFile.Copy(ParamStr(0), Copy_, True);
  Parameters := '';
  for I := 1 to ParamCount do
    Parameters := Parameters + ' ' + Quoted(ParamStr(I));
  Result := ShellExecute(0, 'open', PChar(Copy_), PChar(Parameters), nil, SW_SHOWNORMAL) > 32;
end;

function DefaultSource: string;
begin
  Result := Argument('--source');
  if (Result = '') and TFile.Exists(TPath.Combine(ExtractFilePath(ParamStr(0)), 'latest.json')) then
    Result := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  if Result = '' then
    Result := DefaultReleaseSource;
end;

procedure VerifyOnly(const ATarget: string);
var
  Engine: TSetupEngine;
  Manifest: TReleaseManifest;
  Log: TStringBuilder;
begin
  Log := TStringBuilder.Create;
  Engine := TSetupEngine.Create(
    procedure(const AText: string) begin Log.AppendLine(AText); end, nil);
  try
    try
      Manifest := TSetupEngine.FetchManifest(DefaultSource);
      Log.AppendLine('version=' + Manifest.Version);
      Engine.Fetch(DefaultSource, Manifest.Package, TPath.Combine(ATarget, Manifest.Package.FileName));
      Engine.Fetch(DefaultSource, Manifest.Setup, TPath.Combine(ATarget, Manifest.Setup.FileName));
      TSetupEngine.Extract(TPath.Combine(ATarget, Manifest.Package.FileName), TPath.Combine(ATarget, 'package'));
      Log.AppendLine('result=ok');
      ExitCode := 0;
    except
      on E: Exception do
      begin
        Log.AppendLine('result=error ' + E.ClassName + ': ' + E.Message);
        ExitCode := 2;
      end;
    end;
    ForceDirectories(ATarget);
    TFile.WriteAllText(TPath.Combine(ATarget, 'verify.log'), Log.ToString, TEncoding.UTF8);
  finally
    Engine.Free;
    Log.Free;
  end;
end;

begin
  if Argument('--verify-only') <> '' then
  begin
    VerifyOnly(Argument('--verify-only'));
    Exit;
  end;
  if RelaunchFromTemp then
    Exit;
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  // Estilo opcional: sem o recurso, conserva o tema nativo sem abrir erro modal.
  TStyleManager.TrySetStyle('Glow', False);
  Application.Title := 'RhemAlice-Food - Instala' + #231 + #227 + 'o';
  Application.CreateForm(TSetupForm, SetupForm);
  SetupForm.Source := DefaultSource;
  SetupForm.Preview := HasSwitch('--preview-finish');
  Application.Run;
end.
