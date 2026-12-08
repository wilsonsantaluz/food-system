unit RhemAliceFood.Desktop.Organization.FiscalController;

// Parâmetros fiscais (NFC-e) da filial selecionada e envio do certificado A1.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Organization.Gateway;

const
  // Ordem dos campos de texto da aba Fiscal = nomes JSON da API.
  FiscalTextFields: array[0..13] of string = ('legal_name', 'trade_name', 'state_registration',
    'municipal_registration', 'zip_code', 'street', 'street_number', 'complement', 'district', 'city',
    'city_code', 'state', 'phone', 'csc_id');

type
  TFiscalForm = record
    Texts: array[0..13] of string;
    TaxRegime: Integer; // 1..3; 0 sem escolha
    Production, NfceEnabled: Boolean;
    Series, NextNumber, CscToken: string;
  end;

  TFiscalController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IOrganizationGateway>;
    FEstablishmentId: string;
    FVersion: Integer;
    procedure Loaded(const AData: TJSONObject);
    procedure Send(const ACall: TFunc<IOrganizationGateway, TJSONObject>; const ADone: string);
  public
    OnStatus: TProc<string>;
    // Nil = filial sem parâmetros (formulário vazio).
    OnData: TProc<TJSONObject>;
    // Se os parâmetros podem ser consultados e se há certificado possível (já salvos).
    OnState: TProc<Boolean, Boolean>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOrganizationGateway>);
    destructor Destroy; override;
    // AEstablishmentId = '' ou sem permissão: formulário desabilitado, com o motivo.
    procedure Load(const AEstablishmentId: string; const ACanRead: Boolean);
    function BuildBody(const AForm: TFiscalForm): TJSONObject;
    procedure Save(const AForm: TFiscalForm);
    procedure SendCertificate(const APfx: TBytes; const APassword: string);
  end;

function CertificateText(const AData: TJSONObject): string;

implementation

uses
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

function CertificateText(const AData: TJSONObject): string;
var
  Info: TJSONObject;
begin
  if AData = nil then
    Exit('Certificado: salve os parâmetros e depois envie o arquivo .pfx.');
  if not (AData.GetValue('certificate') is TJSONObject) then
    Exit('Certificado: não enviado.');
  Info := TJSONObject(AData.GetValue('certificate'));
  Result := Format('Certificado: %s · CNPJ %s · válido até %s',
    [JsonText(Info, 'subject'), JsonText(Info, 'document'), Copy(JsonText(Info, 'expires_at'), 1, 10)]);
end;

constructor TFiscalController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOrganizationGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TFiscalController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TFiscalController.Loaded(const AData: TJSONObject);
begin
  FVersion := 0;
  if AData <> nil then
    FVersion := JsonInt(AData, 'version');
  OnData(AData);
  OnState(True, FVersion > 0);
end;

procedure TFiscalController.Load(const AEstablishmentId: string; const ACanRead: Boolean);
var
  Gateway: IOrganizationGateway;
  Id: string;
  Data: TJSONObject;
begin
  FVersion := 0;
  Gateway := FGateway();
  if (Gateway = nil) or (AEstablishmentId = '') or not ACanRead then
  begin
    FEstablishmentId := '';
    OnData(nil);
    OnState(False, False);
    if (Gateway <> nil) and (AEstablishmentId = '') then
      OnStatus('Selecione uma filial no cabeçalho para configurar a NFC-e.')
    else if Gateway <> nil then
      OnStatus('Seu perfil não tem permissão para consultar os parâmetros fiscais.');
    Exit;
  end;
  FEstablishmentId := AEstablishmentId;
  Id := AEstablishmentId;
  Data := nil;
  OnState(False, False);
  OnStatus('Carregando parâmetros fiscais...');
  FTasks.Run(
    procedure
    begin
      Data := Gateway.FiscalSettings(Id);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Loaded(Data);
        if Data = nil then
          OnStatus('Filial ainda sem parâmetros fiscais: preencha e salve.')
        else
          OnStatus('Parâmetros fiscais carregados.');
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TFiscalController.BuildBody(const AForm: TFiscalForm): TJSONObject;
var
  I, Series, Next: Integer;
begin
  if not TryStrToInt(Trim(AForm.Series), Series) or not TryStrToInt(Trim(AForm.NextNumber), Next) then
    raise EFieldError.Create('Série e próximo número da NFC-e devem ser numéricos.', []);
  Result := TJSONObject.Create;
  for I := Low(FiscalTextFields) to High(FiscalTextFields) do
    if Trim(AForm.Texts[I]) = '' then
      Result.AddPair(FiscalTextFields[I], TJSONNull.Create)
    else
      Result.AddPair(FiscalTextFields[I], Trim(AForm.Texts[I]));
  if AForm.TaxRegime <= 0 then
    Result.AddPair('tax_regime', TJSONNull.Create)
  else
    Result.AddPair('tax_regime', TJSONNumber.Create(AForm.TaxRegime));
  if AForm.Production then
    Result.AddPair('environment', 'production')
  else
    Result.AddPair('environment', 'homologation');
  Result.AddPair('nfce_enabled', TJSONBool.Create(AForm.NfceEnabled));
  Result.AddPair('nfce_series', TJSONNumber.Create(Series));
  Result.AddPair('nfce_next_number', TJSONNumber.Create(Next));
  // Ausente mantém o CSC gravado; só é enviado quando digitado.
  if AForm.CscToken <> '' then
    Result.AddPair('csc_token', AForm.CscToken);
end;

procedure TFiscalController.Send(const ACall: TFunc<IOrganizationGateway, TJSONObject>; const ADone: string);
var
  Gateway: IOrganizationGateway;
  Call: TFunc<IOrganizationGateway, TJSONObject>;
  Done: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if (Gateway = nil) or (FEstablishmentId = '') then
    Exit;
  Call := ACall;
  Done := ADone;
  Data := nil;
  if not FTasks.Run(
    procedure
    begin
      Data := Call(Gateway);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Loaded(Data);
        OnStatus(Done);
      finally
        FreeAndNil(Data);
      end;
    end) then
    OnStatus('Aguarde a operação em andamento.');
end;

procedure TFiscalController.Save(const AForm: TFiscalForm);
var
  Body: TJSONObject;
  Json, Id: string;
  Version: Integer;
begin
  try
    Body := BuildBody(AForm);
  except
    on E: EFieldError do
    begin
      OnStatus(E.Message);
      Exit;
    end;
  end;
  try
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  Id := FEstablishmentId;
  Version := FVersion;
  Send(
    function(AGateway: IOrganizationGateway): TJSONObject
    begin
      Result := AGateway.SaveFiscalSettings(Id, Json, Version);
    end, 'Parâmetros fiscais salvos.');
end;

procedure TFiscalController.SendCertificate(const APfx: TBytes; const APassword: string);
const
  MaxPfxBytes = 48 * 1024; // em base64 precisa caber no limite de 64 KB da API
var
  Id, Password: string;
  Pfx: TBytes;
begin
  if APassword = '' then
  begin
    OnStatus('Informe a senha do certificado.');
    Exit;
  end;
  if Length(APfx) > MaxPfxBytes then
  begin
    OnStatus('Arquivo grande demais para um certificado A1.');
    Exit;
  end;
  Id := FEstablishmentId;
  Pfx := APfx;
  Password := APassword;
  Send(
    function(AGateway: IOrganizationGateway): TJSONObject
    begin
      Result := AGateway.SaveCertificate(Id, Pfx, Password);
    end, 'Certificado validado e gravado cifrado.');
end;

end.
