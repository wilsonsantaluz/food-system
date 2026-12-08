unit RhemAliceFood.Api.Fiscal.Controller;

// Parâmetros fiscais da filial (emitente da NFC-e):
//   GET /v1/establishments/{id}/fiscal-settings              leitura (ETag); 404 se não configurado
//   PUT /v1/establishments/{id}/fiscal-settings              cria (sem If-Match) ou altera (If-Match)
//   PUT /v1/establishments/{id}/fiscal-settings/certificate  {pfx_base64, password}: certificado A1
//   GET /v1/establishments/{id}/fiscal/status                status do serviço da SEFAZ (502 se fora)
// Segredos são só de escrita: csc_token (ausente mantém; null limpa), certificado e senha nunca voltam.
// Dados fiscais do produto: recurso product-fiscal do motor de cadastros (Controllers.Records).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TFiscalController = class(TApiController)
  private
    procedure ReadSettings(Req: THorseRequest; Res: THorseResponse);
    procedure SaveSettings(Req: THorseRequest; Res: THorseResponse);
    procedure SaveCertificate(Req: THorseRequest; Res: THorseResponse);
    procedure ServiceStatus(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

const
  MaxCertificateUploadBytes = 65536;

implementation

uses
  RhemAliceFood.Application.Fiscal.GetFiscalSettings,
  RhemAliceFood.Application.Fiscal.SaveFiscalSettings,
  RhemAliceFood.Application.Fiscal.SaveFiscalCertificate,
  RhemAliceFood.Application.Fiscal.CheckFiscalService,
  System.SysUtils, System.JSON, System.NetEncoding,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Fiscal.SettingsPorts, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext;

function Text(const AValue: string): TJSONValue;
begin
  if AValue = '' then
    Result := TJSONNull.Create
  else
    Result := TJSONString.Create(AValue);
end;

function SettingsJson(const S: TFiscalSettings): TJSONObject;
var
  Certificate: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('establishment_id', S.EstablishmentId);
  Result.AddPair('company_id', S.CompanyId);
  Result.AddPair('legal_name', Text(S.LegalName));
  Result.AddPair('trade_name', Text(S.TradeName));
  Result.AddPair('state_registration', Text(S.StateRegistration));
  Result.AddPair('municipal_registration', Text(S.MunicipalRegistration));
  if S.TaxRegime = 0 then
    Result.AddPair('tax_regime', TJSONNull.Create)
  else
    Result.AddPair('tax_regime', TJSONNumber.Create(S.TaxRegime));
  Result.AddPair('zip_code', Text(S.ZipCode));
  Result.AddPair('street', Text(S.Street));
  Result.AddPair('street_number', Text(S.StreetNumber));
  Result.AddPair('complement', Text(S.Complement));
  Result.AddPair('district', Text(S.District));
  Result.AddPair('city', Text(S.City));
  Result.AddPair('city_code', Text(S.CityCode));
  Result.AddPair('state', Text(S.State));
  Result.AddPair('phone', Text(S.Phone));
  if S.Production then
    Result.AddPair('environment', 'production')
  else
    Result.AddPair('environment', 'homologation');
  Result.AddPair('nfce_enabled', TJSONBool.Create(S.NfceEnabled));
  Result.AddPair('nfce_series', TJSONNumber.Create(S.NfceSeries));
  Result.AddPair('nfce_next_number', TJSONNumber.Create(S.NfceNextNumber));
  Result.AddPair('csc_id', Text(S.CscId));
  Result.AddPair('csc_configured', TJSONBool.Create(S.CscConfigured));
  if S.CertificateConfigured then
  begin
    Certificate := TJSONObject.Create;
    Certificate.AddPair('subject', S.CertificateSubject);
    Certificate.AddPair('document', S.CertificateDocument);
    Certificate.AddPair('expires_at', S.CertificateExpiresAt);
    Result.AddPair('certificate', Certificate);
  end
  else
    Result.AddPair('certificate', TJSONNull.Create);
  Result.AddPair('version', TJSONNumber.Create(S.Version));
  Result.AddPair('created_at', S.CreatedAt);
  Result.AddPair('updated_at', S.UpdatedAt);
end;

function Optional(const ABody: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit('');
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
end;

function IntegerField(const ABody: TJSONObject; const AName: string; const ADefault: Integer): Integer;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit(ADefault);
  if not (Value is TJSONNumber) or not TryStrToInt(Value.ToString, Result) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;

procedure WriteSettings(const AResponse: THorseResponse; const ASettings: TFiscalSettings);
begin
  WriteEtag(AResponse, ASettings.Version);
  WriteJson(AResponse, 200, SettingsJson(ASettings));
end;

procedure TFiscalController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/fiscal-settings', ReadSettings);
  THorse.Put('/v1/establishments/:establishment_id/fiscal-settings', SaveSettings);
  THorse.Put('/v1/establishments/:establishment_id/fiscal-settings/certificate', SaveCertificate);
  THorse.Get('/v1/establishments/:establishment_id/fiscal/status', ServiceStatus);
end;

procedure TFiscalController.ReadSettings(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteSettings(Res, TApiScope.Resolve<TGetFiscalSettings>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Context.RequestId,
    Context.RemoteIp));
end;

procedure TFiscalController.SaveSettings(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Settings: TFiscalSettings;
  Expected: Integer;
  Environment, CscToken: string;
  Value: TJSONValue;
  ClearCsc: Boolean;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := 0;
  if Header(Req, 'If-Match') <> '' then
    Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['legal_name', 'trade_name', 'state_registration', 'municipal_registration',
      'tax_regime', 'zip_code', 'street', 'street_number', 'complement', 'district', 'city', 'city_code',
      'state', 'phone', 'environment', 'nfce_enabled', 'nfce_series', 'nfce_next_number', 'csc_id', 'csc_token']);
    Settings := Default(TFiscalSettings);
    Settings.EstablishmentId := Req.Params['establishment_id'];
    Settings.LegalName := Optional(Body, 'legal_name');
    Settings.TradeName := Optional(Body, 'trade_name');
    Settings.StateRegistration := UpperCase(Optional(Body, 'state_registration'));
    Settings.MunicipalRegistration := Optional(Body, 'municipal_registration');
    Settings.TaxRegime := IntegerField(Body, 'tax_regime', 0);
    Settings.ZipCode := Optional(Body, 'zip_code');
    Settings.Street := Optional(Body, 'street');
    Settings.StreetNumber := Optional(Body, 'street_number');
    Settings.Complement := Optional(Body, 'complement');
    Settings.District := Optional(Body, 'district');
    Settings.City := Optional(Body, 'city');
    Settings.CityCode := Optional(Body, 'city_code');
    Settings.State := UpperCase(Optional(Body, 'state'));
    Settings.Phone := Optional(Body, 'phone');
    Environment := TextField(Body, 'environment');
    if Environment = 'production' then
      Settings.Production := True
    else if Environment <> 'homologation' then
      raise EResourceValidation.Create('invalid_field:environment');
    Settings.NfceEnabled := BoolField(Body, 'nfce_enabled');
    Settings.NfceSeries := IntegerField(Body, 'nfce_series', 1);
    Settings.NfceNextNumber := IntegerField(Body, 'nfce_next_number', 1);
    Settings.CscId := Optional(Body, 'csc_id');
    Value := Body.GetValue('csc_token');
    ClearCsc := Value is TJSONNull;
    CscToken := '';
    if (Value <> nil) and not ClearCsc then
    begin
      if not (Value is TJSONString) or (Value.Value = '') then
        raise EResourceValidation.Create('invalid_field:csc_token');
      CscToken := Value.Value;
    end;
    Settings := TApiScope.Resolve<TSaveFiscalSettings>(Req).Execute(BearerToken(Req), Settings, CscToken, ClearCsc, Expected,
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteSettings(Res, Settings);
end;

procedure TFiscalController.SaveCertificate(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Data, Password: string;
  Pfx: TBytes;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req, MaxCertificateUploadBytes);
  try
    RequireOnlyFields(Body, ['pfx_base64', 'password']);
    Data := TextField(Body, 'pfx_base64');
    Password := TextField(Body, 'password');
    try
      Pfx := TNetEncoding.Base64.DecodeStringToBytes(Data);
    except
      raise EResourceValidation.Create('invalid_field:pfx_base64');
    end;
    if Length(Pfx) = 0 then
      raise EResourceValidation.Create('invalid_field:pfx_base64');
    WriteSettings(Res, TApiScope.Resolve<TSaveFiscalCertificate>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Pfx,
      Password, Context.RequestId, Context.RemoteIp));
  finally
    Body.Free;
    Password := '';
  end;
end;

procedure TFiscalController.ServiceStatus(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Status: TFiscalServiceStatus;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Status := TApiScope.Resolve<TCheckFiscalService>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Context.RequestId,
    Context.RemoteIp);
  Body := TJSONObject.Create;
  Body.AddPair('code', TJSONNumber.Create(Status.Code));
  Body.AddPair('reason', Status.Reason);
  Body.AddPair('in_operation', TJSONBool.Create(Status.Code = 107));
  Body.AddPair('state', Status.State);
  if Status.Production then
    Body.AddPair('environment', 'production')
  else
    Body.AddPair('environment', 'homologation');
  Body.AddPair('received_at', Text(Status.ReceivedAt));
  Body.AddPair('average_seconds', TJSONNumber.Create(Status.AverageSeconds));
  WriteJson(Res, 200, Body);
end;

end.
