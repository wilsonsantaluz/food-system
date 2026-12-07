unit RhemAliceFood.Desktop.Users.AccessController;

// Central de acesso e convite: o endereço dos módulos Web vem da implantação informada pela API.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Users.Gateway;

type
  TAccessController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IUsersGateway>;
    FBusy: Boolean;
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    // Endereço base ('https://host:porta') para montar os cartões.
    OnOrigin: TProc<string>;
    // Convite criado com sucesso.
    OnInvited: TProc;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IUsersGateway>);
    destructor Destroy; override;
    procedure LoadAddresses(const AEstablishmentId: string);
    procedure Invite(const ALogin, ADisplayName, AEmail: string);
  end;

// '' quando a implantação não oferece endereço de rede.
function DeploymentOrigin(const AReport: TJSONObject): string;

implementation

uses
  System.StrUtils, System.Generics.Collections, RhemAliceFood.Desktop.Core.Api;

function Strip(const AUrl, ASuffix: string): string;
begin
  Result := '';
  if EndsText(ASuffix, AUrl) then
    Result := Copy(AUrl, 1, Length(AUrl) - Length(ASuffix));
end;

function DeploymentOrigin(const AReport: TJSONObject): string;
var
  Https: TJSONObject;
  Addresses: TJSONArray;
  Port: Integer;
begin
  Result := Strip(JsonText(AReport, 'tablet_url'), '/tablet');
  if Result = '' then
    Result := Strip(JsonText(AReport, 'setup_url'), '/setup');
  if (Result <> '') or not (AReport.GetValue('https') is TJSONObject) then
    Exit;
  Https := TJSONObject(AReport.GetValue('https'));
  if not JsonBool(Https, 'enabled') or not (AReport.GetValue('addresses') is TJSONArray) then
    Exit;
  Addresses := TJSONArray(AReport.GetValue('addresses'));
  if Addresses.Count = 0 then
    Exit;
  Port := JsonInt(Https, 'port');
  Result := 'https://' + Addresses.Items[0].Value;
  if Port <> 443 then
    Result := Result + ':' + IntToStr(Port);
end;

constructor TAccessController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IUsersGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TAccessController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TAccessController.LoadAddresses(const AEstablishmentId: string);
var
  Gateway: IUsersGateway;
  Id: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if (Gateway = nil) or (AEstablishmentId = '') then
  begin
    OnStatus('Entre e selecione o estabelecimento para ver os endereços.');
    Exit;
  end;
  if FBusy then
    Exit;
  FBusy := True;
  Id := AEstablishmentId;
  Data := nil;
  OnBusy(True);
  OnStatus('Consultando os endereços do servidor...');
  FTasks.Run(
    procedure
    begin
      Data := Gateway.Deployment(Id);
    end,
    procedure(AError: string)
    var
      Origin: string;
    begin
      try
        FBusy := False;
        OnBusy(False);
        if AError <> '' then
        begin
          OnStatus('Não foi possível consultar os endereços: ' + AError);
          Exit;
        end;
        Origin := DeploymentOrigin(Data);
        if Origin = '' then
        begin
          OnStatus('Nenhum endereço de rede disponível. Confira a conexão e as portas do servidor.');
          Exit;
        end;
        OnOrigin(Origin);
        if JsonText(Data, 'tablet_url') = '' then
          OnStatus('Endereços do servidor. O tablet ainda não foi publicado; use Rede e tablets.')
        else
          OnStatus('Endereços reais deste servidor. Abra, copie ou escaneie o QR no dispositivo.');
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TAccessController.Invite(const ALogin, ADisplayName, AEmail: string);
var
  Gateway: IUsersGateway;
  Login, DisplayName, Email: string;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusy then
    Exit;
  Login := Trim(ALogin);
  DisplayName := Trim(ADisplayName);
  Email := Trim(AEmail);
  if (Login = '') or (DisplayName = '') or (Pos('@', Email) = 0) then
  begin
    OnStatus('Informe login, nome e um e-mail válido.');
    Exit;
  end;
  FBusy := True;
  OnBusy(True);
  OnStatus('Criando o convite...');
  FTasks.Run(
    procedure
    begin
      Gateway.Invite(Login, DisplayName, Email);
    end,
    procedure(AError: string)
    begin
      FBusy := False;
      OnBusy(False);
      if AError <> '' then
      begin
        OnStatus('Não foi possível convidar: ' + AError);
        Exit;
      end;
      OnStatus('Convite criado. O código foi colocado na fila de e-mail; confira o SMTP se não chegar.');
      OnInvited();
    end);
end;

end.
