unit RhemAliceFood.Desktop.Shell.UpdateController;

// Aviso de versão nova: consulta a API depois do login, uma vez por execução do Desktop.
// Falha na consulta não interrompe o trabalho.

interface

uses
  System.SysUtils, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Tasks;

type
  TUpdateInfo = record
    Available: Boolean;
    CurrentVersion, LatestVersion, PublishedAt, Notes: string;
  end;

  IUpdateGateway = interface
    ['{5B1D7E20-6A94-4C3F-8D52-0E7A1F9C4B36}']
    function Check(const AToken: string): TUpdateInfo;
  end;

  TUpdateController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IUpdateGateway>;
    FChecked: Boolean;
  public
    OnAvailable: TProc<TUpdateInfo>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IUpdateGateway>);
    procedure Check(const AToken: string);
  end;

// nil sem cliente.
function NewUpdateGateway(const AClient: TApiClient): IUpdateGateway;

// O Setup fica ao lado do Desktop no computador onde o servidor está instalado.
function InstalledSetup: string;
// Falso quando o Windows não abriu o Setup (permissão negada, por exemplo).
function StartSetup(const AFileName: string): Boolean;

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, System.JSON, RhemAliceFood.Desktop.Core.Http;

type
  THttpUpdateGateway = class(TInterfacedObject, IUpdateGateway)
  private
    FClient: TApiClient;
  public
    constructor Create(const AClient: TApiClient);
    function Check(const AToken: string): TUpdateInfo;
  end;

function NewUpdateGateway(const AClient: TApiClient): IUpdateGateway;
begin
  if AClient = nil then
    Exit(nil);
  Result := THttpUpdateGateway.Create(AClient);
end;

constructor THttpUpdateGateway.Create(const AClient: TApiClient);
begin
  inherited Create;
  FClient := AClient;
end;

function THttpUpdateGateway.Check(const AToken: string): TUpdateInfo;
var
  Data: TJSONObject;
begin
  Data := FClient.Get(AToken, '/v1/system/update');
  try
    Result.Available := Data.GetValue<Boolean>('available', False);
    Result.CurrentVersion := Data.GetValue<string>('current_version', '');
    Result.LatestVersion := Data.GetValue<string>('latest_version', '');
    Result.PublishedAt := Data.GetValue<string>('published_at', '');
    Result.Notes := Data.GetValue<string>('notes', '');
  finally
    Data.Free;
  end;
end;

constructor TUpdateController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IUpdateGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

procedure TUpdateController.Check(const AToken: string);
var
  Gateway: IUpdateGateway;
  Token: string;
  Info: TUpdateInfo;
begin
  if FChecked then
    Exit;
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  FChecked := True;
  Token := AToken;
  Info := Default(TUpdateInfo);
  FTasks.Run(
    procedure
    begin
      Info := Gateway.Check(Token);
    end,
    procedure(AError: string)
    begin
      if (AError = '') and Info.Available and Assigned(OnAvailable) then
        OnAvailable(Info);
    end);
end;

function InstalledSetup: string;
var
  Url: string;
begin
  Result := '';
  Url := LowerCase(ApiBaseUrl(0));
  if (Pos('//127.0.0.1', Url) = 0) and (Pos('//localhost', Url) = 0) then
    Exit;
  Result := ExtractFilePath(ParamStr(0)) + 'RhemAliceFood.Setup.exe';
  if not FileExists(Result) then
    Result := '';
end;

function StartSetup(const AFileName: string): Boolean;
begin
  Result := ShellExecute(0, 'open', PChar(AFileName), nil, PChar(ExtractFileDir(AFileName)), SW_SHOWNORMAL) > 32;
end;

end.
