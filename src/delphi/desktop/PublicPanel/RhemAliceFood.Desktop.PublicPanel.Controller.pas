unit RhemAliceFood.Desktop.PublicPanel.Controller;

// Configuração do painel público. A projeção pública é decidida no servidor.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.PublicPanel.Gateway;

type
  TPanelSettings = record
    DisplayName, Mode, Theme, InstitutionalMessage: string;
    ShowCounter, ShowPickup, ShowDelivery, AudioEnabled: Boolean;
    // Texto digitado.
    Refresh, Highlight, Remain, Credential, After, Absolute: string;
  end;

  TDisplayTerminal = record
    Id, Name, Status: string;
    Version: Integer;
  end;

  TPanelAddress = record
    Url: string;
    LocalOnly: Boolean;
  end;

  TPublicPanelController = class
  private
    FLoadTasks, FActionTasks: ITaskRunner;
    FGateway: TFunc<IPublicPanelGateway>;
    FVersion: Integer;
    FLoaded, FBusy: Boolean;
    procedure SetBusy(const ABusy: Boolean; const AMessage: string);
    procedure Command(const ABusyText, AFailed, ADone: string; const ACall: TProc<IPublicPanelGateway>);
  public
    OnStatus: TProc<string>;
    OnSettings: TProc<TPanelSettings>;
    OnDisplays: TProc<TArray<TDisplayTerminal>>;
    // Logotipo em base64 ('' = sem logotipo).
    OnLogo: TProc<string>;
    OnAddress: TProc<TPanelAddress>;
    // A configuração na tela passou a ser a gravada.
    OnClean: TProc;
    // Ocupado ou carregado mudou: reavaliar os botões.
    OnState: TProc;
    constructor Create(const ALoadTasks, AActionTasks: ITaskRunner; const AGateway: TFunc<IPublicPanelGateway>);
    destructor Destroy; override;
    procedure Load;
    // False quando os campos são inválidos (mensagem no status).
    function Save(const ASettings: TPanelSettings): Boolean;
    procedure CreateDisplay(const AName: string);
    procedure ToggleDisplay(const ADisplay: TDisplayTerminal);
    procedure Revoke(const AId: string);
    property Loaded: Boolean read FLoaded;
    property Busy: Boolean read FBusy;
  end;

const
  PanelModeCodes: array[0..1] of string = ('pickup', 'tracking');
  PanelModeLabels: array[0..1] of string = ('Retirada e acompanhamento', 'Acompanhamento do pedido');
  PanelThemeCodes: array[0..1] of string = ('dark', 'light');
  PanelThemeLabels: array[0..1] of string = ('Escuro', 'Claro');

// Índice do código; 0 quando desconhecido.
function PanelCodeIndex(const ACodes: array of string; const ACode: string): Integer;
function DisplayStatusText(const AStatus: string): string;
// Mensagem de erro, ou '' com o corpo em ABody.
function PanelBody(const ASettings: TPanelSettings; out ABody: string): string;
// Endereço /painel a partir da implantação (nil = desconhecida).
function PanelAddressOf(const ADeployment: TJSONObject): TPanelAddress;
function DisplayTerminals(const ATerminals: TJSONArray): TArray<TDisplayTerminal>;

implementation

uses
  System.Generics.Collections, RhemAliceFood.Desktop.Core.Api;

function PanelCodeIndex(const ACodes: array of string; const ACode: string): Integer;
var
  I: Integer;
begin
  for I := Low(ACodes) to High(ACodes) do
    if SameText(ACodes[I], ACode) then
      Exit(I);
  Result := 0;
end;

function DisplayStatusText(const AStatus: string): string;
begin
  if AStatus = 'paired' then Result := 'Pareado'
  else if AStatus = 'pending' then Result := 'Aguardando pareamento'
  else if AStatus = 'inactive' then Result := 'Inativo'
  else Result := 'Não pareado';
end;

function PanelBody(const ASettings: TPanelSettings; out ABody: string): string;
var
  Refresh, Highlight, Remain, Credential, After, Absolute: Integer;
  Json: TJSONObject;

  function Within(const AText: string; const AMin, AMax: Integer; out AValue: Integer): Boolean;
  begin
    Result := TryStrToInt(Trim(AText), AValue) and (AValue >= AMin) and (AValue <= AMax);
  end;

begin
  ABody := '';
  if Trim(ASettings.DisplayName) = '' then
    Exit('Informe o nome de exibição do painel.');
  if not (ASettings.ShowCounter or ASettings.ShowPickup or ASettings.ShowDelivery) then
    Exit('Selecione ao menos um canal exibido no painel.');
  if not Within(ASettings.Refresh, 2, 60, Refresh) then
    Exit('A atualização deve estar entre 2 e 60 segundos.');
  if not Within(ASettings.Highlight, 0, 300, Highlight) then
    Exit('O destaque deve estar entre 0 e 300 segundos.');
  if not Within(ASettings.Remain, 0, 600, Remain) then
    Exit('A permanência após a entrega deve estar entre 0 e 600 segundos.');
  if not Within(ASettings.Credential, 1, 365, Credential) then
    Exit('A validade da credencial deve estar entre 1 e 365 dias.');
  if not Within(ASettings.After, 1, 168, After) then
    Exit('A janela após a entrega deve estar entre 1 e 168 horas.');
  if not Within(ASettings.Absolute, 1, 720, Absolute) then
    Exit('A validade do link deve estar entre 1 e 720 horas.');
  Json := TJSONObject.Create;
  try
    Json.AddPair('display_name', Trim(ASettings.DisplayName))
      .AddPair('mode', ASettings.Mode)
      .AddPair('theme', ASettings.Theme)
      .AddPair('show_counter', TJSONBool.Create(ASettings.ShowCounter))
      .AddPair('show_pickup', TJSONBool.Create(ASettings.ShowPickup))
      .AddPair('show_delivery', TJSONBool.Create(ASettings.ShowDelivery))
      .AddPair('refresh_seconds', Refresh)
      .AddPair('highlight_seconds', Highlight)
      .AddPair('remain_seconds', Remain)
      .AddPair('credential_days', Credential)
      .AddPair('tracking_after_hours', After)
      .AddPair('tracking_absolute_hours', Absolute)
      .AddPair('audio_enabled', TJSONBool.Create(ASettings.AudioEnabled))
      .AddPair('institutional_message', Trim(ASettings.InstitutionalMessage));
    ABody := Json.ToJSON;
  finally
    Json.Free;
  end;
  Result := '';
end;

function SettingsOf(const AData: TJSONObject): TPanelSettings;

  function Number(const AName: string): string;
  begin
    Result := IntToStr(JsonInt(AData, AName));
  end;

begin
  Result.DisplayName := JsonText(AData, 'display_name');
  Result.Mode := JsonText(AData, 'mode');
  Result.Theme := JsonText(AData, 'theme');
  Result.InstitutionalMessage := JsonText(AData, 'institutional_message');
  Result.ShowCounter := JsonBool(AData, 'show_counter');
  Result.ShowPickup := JsonBool(AData, 'show_pickup');
  Result.ShowDelivery := JsonBool(AData, 'show_delivery');
  Result.AudioEnabled := JsonBool(AData, 'audio_enabled');
  Result.Refresh := Number('refresh_seconds');
  Result.Highlight := Number('highlight_seconds');
  Result.Remain := Number('remain_seconds');
  Result.Credential := Number('credential_days');
  Result.After := Number('tracking_after_hours');
  Result.Absolute := Number('tracking_absolute_hours');
end;

// Reduz "http://host:porta/setup" a "http://host:porta".
function UrlOrigin(const AUrl: string): string;
var
  I: Integer;
begin
  Result := Trim(AUrl);
  I := Pos('://', Result);
  if I = 0 then
    Exit('');
  I := Pos('/', Result, I + 3);
  if I > 0 then
    Result := Copy(Result, 1, I - 1);
end;

function FirstOrigin(const AObject: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Result := '';
  if AObject = nil then
    Exit;
  Value := AObject.GetValue(AName);
  if (Value is TJSONArray) and (TJSONArray(Value).Count > 0) then
    Result := UrlOrigin(TJSONArray(Value).Items[0].Value);
end;

function PanelAddressOf(const ADeployment: TJSONObject): TPanelAddress;
var
  Url: string;
  Port: Integer;
begin
  Url := FirstOrigin(ADeployment, 'setup_urls');
  if Url = '' then
    Url := FirstOrigin(ADeployment, 'tablet_urls');
  Result.LocalOnly := Url = '';
  if Result.LocalOnly then
  begin
    Port := 0;
    if (ADeployment <> nil) and (ADeployment.GetValue('http') is TJSONObject) then
      Port := JsonInt(TJSONObject(ADeployment.GetValue('http')), 'port');
    if Port = 0 then
      Port := 8090;
    Url := 'http://127.0.0.1:' + IntToStr(Port);
  end;
  Result.Url := Url + '/painel';
end;

function DisplayTerminals(const ATerminals: TJSONArray): TArray<TDisplayTerminal>;
var
  Value: TJSONValue;
  Row: TJSONObject;
  Terminal: TDisplayTerminal;
begin
  Result := [];
  if ATerminals = nil then
    Exit;
  for Value in ATerminals do
    if Value is TJSONObject then
    begin
      Row := TJSONObject(Value);
      if (JsonText(Row, 'kind') <> '') and (JsonText(Row, 'kind') <> 'display') then
        Continue;
      Terminal.Id := JsonText(Row, 'id');
      if Terminal.Id = '' then
        Continue;
      Terminal.Name := JsonText(Row, 'name');
      Terminal.Status := JsonText(Row, 'status');
      Terminal.Version := JsonInt(Row, 'version');
      Result := Result + [Terminal];
    end;
end;

constructor TPublicPanelController.Create(const ALoadTasks, AActionTasks: ITaskRunner;
  const AGateway: TFunc<IPublicPanelGateway>);
begin
  inherited Create;
  FLoadTasks := ALoadTasks;
  FActionTasks := AActionTasks;
  FGateway := AGateway;
end;

destructor TPublicPanelController.Destroy;
begin
  FLoadTasks := nil;
  FActionTasks := nil;
  inherited;
end;

procedure TPublicPanelController.SetBusy(const ABusy: Boolean; const AMessage: string);
begin
  FBusy := ABusy;
  OnStatus(AMessage);
  OnState();
end;

procedure TPublicPanelController.Load;
var
  Gateway: IPublicPanelGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  OnStatus('Consultando a configuração...');
  FLoadTasks.Run(
    procedure
    begin
      Data := Gateway.Load;
    end,
    procedure(AError: string)
    var
      Deployment: TJSONObject;
    begin
      try
        if AError <> '' then
        begin
          OnStatus('Configuração indisponível: ' + AError);
          Exit;
        end;
        FLoaded := False;
        FVersion := JsonInt(Data.GetValue('settings') as TJSONObject, 'version');
        OnSettings(SettingsOf(Data.GetValue('settings') as TJSONObject));
        OnDisplays(DisplayTerminals(Data.GetValue('terminals') as TJSONArray));
        OnLogo(JsonText(Data, 'logo'));
        Deployment := nil;
        if Data.GetValue('deployment') is TJSONObject then
          Deployment := TJSONObject(Data.GetValue('deployment'));
        OnAddress(PanelAddressOf(Deployment));
        OnClean();
        FLoaded := True;
        OnStatus('Configuração carregada.');
        OnState();
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TPublicPanelController.Save(const ASettings: TPanelSettings): Boolean;
var
  Gateway: IPublicPanelGateway;
  Body, Error: string;
  Version: Integer;
  Conflict: Boolean;
  Data: TJSONObject;
begin
  Result := True;
  Gateway := FGateway();
  if (Gateway = nil) or not FLoaded or FBusy then
    Exit;
  Error := PanelBody(ASettings, Body);
  if Error <> '' then
  begin
    OnStatus(Error);
    Exit(False);
  end;
  Version := FVersion;
  Conflict := False;
  Data := nil;
  SetBusy(True, 'Gravando a configuração...');
  FActionTasks.Run(
    procedure
    begin
      try
        Data := Gateway.SaveSettings(Body, Version);
      except
        on E: EApiError do
        begin
          Conflict := E.StatusCode = 412;
          raise;
        end;
      end;
    end,
    procedure(AError: string)
    begin
      try
        SetBusy(False, '');
        if Conflict then
          OnStatus('Configuração alterada por outra pessoa. Recarregue antes de salvar.')
        else if AError <> '' then
          OnStatus('Configuração não gravada: ' + AError)
        else
        begin
          FVersion := JsonInt(Data, 'version');
          OnSettings(SettingsOf(Data));
          OnClean();
          OnStatus('Configuração do painel salva.');
          OnState();
        end;
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TPublicPanelController.Command(const ABusyText, AFailed, ADone: string;
  const ACall: TProc<IPublicPanelGateway>);
var
  Gateway: IPublicPanelGateway;
  Failed, Done: string;
  Call: TProc<IPublicPanelGateway>;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusy then
    Exit;
  Failed := AFailed;
  Done := ADone;
  Call := ACall;
  SetBusy(True, ABusyText);
  FActionTasks.Run(
    procedure
    begin
      Call(Gateway);
    end,
    procedure(AError: string)
    begin
      SetBusy(False, '');
      if AError <> '' then
      begin
        OnStatus(Failed + AError);
        Exit;
      end;
      Load;
      OnStatus(Done);
    end);
end;

procedure TPublicPanelController.CreateDisplay(const AName: string);
var
  Body: string;
  Json: TJSONObject;
begin
  if Trim(AName) = '' then
  begin
    OnStatus('Informe o nome do painel.');
    Exit;
  end;
  Json := TJSONObject.Create;
  try
    Json.AddPair('name', Trim(AName)).AddPair('kind', 'display');
    Body := Json.ToJSON;
  finally
    Json.Free;
  end;
  Command('Criando o terminal de exibição...', 'Painel não criado: ',
    'Terminal de exibição criado. Gere o código para parear a TV.',
    procedure(AGateway: IPublicPanelGateway)
    begin
      AGateway.CreateTerminal(Body);
    end);
end;

procedure TPublicPanelController.ToggleDisplay(const ADisplay: TDisplayTerminal);
var
  Id, Body, Done: string;
  Version: Integer;
  Activate: Boolean;
  Json: TJSONObject;
begin
  if ADisplay.Id = '' then
    Exit;
  Id := ADisplay.Id;
  Version := ADisplay.Version;
  Activate := ADisplay.Status = 'inactive';
  Json := TJSONObject.Create;
  try
    Json.AddPair('name', ADisplay.Name).AddPair('active', TJSONBool.Create(Activate));
    Body := Json.ToJSON;
  finally
    Json.Free;
  end;
  if Activate then
    Done := 'Terminal ativado.'
  else
    Done := 'Terminal inativado.';
  Command('Atualizando o terminal...', 'Terminal não atualizado: ', Done,
    procedure(AGateway: IPublicPanelGateway)
    begin
      AGateway.UpdateTerminal(Id, Body, Version);
    end);
end;

procedure TPublicPanelController.Revoke(const AId: string);
var
  Id: string;
begin
  Id := AId;
  Command('Revogando a credencial...', 'Credencial não revogada: ',
    'Credencial revogada. Gere um novo código para parear a TV.',
    procedure(AGateway: IPublicPanelGateway)
    begin
      AGateway.Revoke(Id);
    end);
end;

end.
