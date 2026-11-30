unit RhemAliceFood.Infrastructure.Repositories.FiscalSettings;

// Persistência dos parâmetros fiscais da filial em SQL parametrizado (os segredos são BLOBs
// cifrados, fora do mapeamento do ORM). Nunca lê os segredos de volta para a API: só informa se
// existem. A leitura cifrada fica para o provider de emissão.

interface

uses
  System.SysUtils, FireDAC.Comp.Client,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Services.FiscalSettings;

type
  TFiscalSettingsRepository = class(TInterfacedObject, IFiscalSettingsRepository)
  private
    FConnection: TFDConnection;
    procedure Bind(const AQuery: TFDQuery; const ASettings: TFiscalSettings);
  public
    constructor Create(const AConnection: TFDConnection);
    function EstablishmentCnpj(const AEstablishmentId: string): string;
    function Find(const AEstablishmentId: string; out ASettings: TFiscalSettings): Boolean;
    procedure Insert(const ASettings: TFiscalSettings);
    function Update(const ASettings: TFiscalSettings; const AExpectedVersion: Integer): Boolean;
    procedure SaveCscToken(const AEstablishmentId: string; const AProtectedToken: TBytes; const AClear: Boolean);
    procedure SaveCertificate(const AEstablishmentId: string; const AProtectedPfx, AProtectedPassword: TBytes;
      const AInfo: TCertificateInfo);
    function ReadSecrets(const AEstablishmentId: string; out AProtectedPfx, AProtectedPassword,
      AProtectedCsc: TBytes): Boolean;
  end;

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param;

const
  Columns = 'legal_name, trade_name, state_registration, municipal_registration, tax_regime, zip_code, street, ' +
    'street_number, complement, district, city, city_code, state, phone, environment, nfce_enabled, ' +
    'nfce_series, nfce_next_number, csc_id';

function Nullable(const AText: string): Variant;
begin
  if AText = '' then
    Result := Null
  else
    Result := AText;
end;

constructor TFiscalSettingsRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TFiscalSettingsRepository.EstablishmentCnpj(const AEstablishmentId: string): string;
begin
  Result := VarToStr(FConnection.ExecSQLScalar('SELECT cnpj FROM establishments WHERE id = :id', [AEstablishmentId]));
end;

function TFiscalSettingsRepository.Find(const AEstablishmentId: string; out ASettings: TFiscalSettings): Boolean;
var
  Q: TFDQuery;
begin
  ASettings := Default(TFiscalSettings);
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.Open('SELECT establishment_id, company_id, ' + Columns + ', ' +
      'IIF(csc_token IS NULL, 0, 1) AS has_csc, IIF(certificate IS NULL, 0, 1) AS has_certificate, ' +
      'certificate_subject, certificate_document, certificate_expires_at, version, created_at, updated_at ' +
      'FROM establishment_fiscal WHERE establishment_id = :id', [AEstablishmentId]);
    Result := not Q.Eof;
    if not Result then
      Exit;
    ASettings.EstablishmentId := Q.FieldByName('establishment_id').AsString;
    ASettings.CompanyId := Q.FieldByName('company_id').AsString;
    ASettings.LegalName := Q.FieldByName('legal_name').AsString;
    ASettings.TradeName := Q.FieldByName('trade_name').AsString;
    ASettings.StateRegistration := Q.FieldByName('state_registration').AsString;
    ASettings.MunicipalRegistration := Q.FieldByName('municipal_registration').AsString;
    ASettings.TaxRegime := Q.FieldByName('tax_regime').AsInteger;
    ASettings.ZipCode := Q.FieldByName('zip_code').AsString;
    ASettings.Street := Q.FieldByName('street').AsString;
    ASettings.StreetNumber := Q.FieldByName('street_number').AsString;
    ASettings.Complement := Q.FieldByName('complement').AsString;
    ASettings.District := Q.FieldByName('district').AsString;
    ASettings.City := Q.FieldByName('city').AsString;
    ASettings.CityCode := Q.FieldByName('city_code').AsString;
    ASettings.State := Q.FieldByName('state').AsString;
    ASettings.Phone := Q.FieldByName('phone').AsString;
    ASettings.Production := Q.FieldByName('environment').AsInteger = 1;
    ASettings.NfceEnabled := Q.FieldByName('nfce_enabled').AsInteger = 1;
    ASettings.NfceSeries := Q.FieldByName('nfce_series').AsInteger;
    ASettings.NfceNextNumber := Q.FieldByName('nfce_next_number').AsInteger;
    ASettings.CscId := Q.FieldByName('csc_id').AsString;
    ASettings.CscConfigured := Q.FieldByName('has_csc').AsInteger = 1;
    ASettings.CertificateConfigured := Q.FieldByName('has_certificate').AsInteger = 1;
    ASettings.CertificateSubject := Q.FieldByName('certificate_subject').AsString;
    ASettings.CertificateDocument := Q.FieldByName('certificate_document').AsString;
    ASettings.CertificateExpiresAt := Q.FieldByName('certificate_expires_at').AsString;
    ASettings.Version := Q.FieldByName('version').AsInteger;
    ASettings.CreatedAt := Q.FieldByName('created_at').AsString;
    ASettings.UpdatedAt := Q.FieldByName('updated_at').AsString;
  finally
    Q.Free;
  end;
end;

procedure TFiscalSettingsRepository.Bind(const AQuery: TFDQuery; const ASettings: TFiscalSettings);
begin
  AQuery.ParamByName('legal_name').Value := Nullable(ASettings.LegalName);
  AQuery.ParamByName('trade_name').Value := Nullable(ASettings.TradeName);
  AQuery.ParamByName('state_registration').Value := Nullable(ASettings.StateRegistration);
  AQuery.ParamByName('municipal_registration').Value := Nullable(ASettings.MunicipalRegistration);
  if ASettings.TaxRegime = 0 then
    AQuery.ParamByName('tax_regime').Value := Null
  else
    AQuery.ParamByName('tax_regime').Value := ASettings.TaxRegime;
  AQuery.ParamByName('zip_code').Value := Nullable(ASettings.ZipCode);
  AQuery.ParamByName('street').Value := Nullable(ASettings.Street);
  AQuery.ParamByName('street_number').Value := Nullable(ASettings.StreetNumber);
  AQuery.ParamByName('complement').Value := Nullable(ASettings.Complement);
  AQuery.ParamByName('district').Value := Nullable(ASettings.District);
  AQuery.ParamByName('city').Value := Nullable(ASettings.City);
  AQuery.ParamByName('city_code').Value := Nullable(ASettings.CityCode);
  AQuery.ParamByName('state').Value := Nullable(ASettings.State);
  AQuery.ParamByName('phone').Value := Nullable(ASettings.Phone);
  AQuery.ParamByName('environment').Value := 2 - Ord(ASettings.Production);
  AQuery.ParamByName('nfce_enabled').Value := Ord(ASettings.NfceEnabled);
  AQuery.ParamByName('nfce_series').Value := ASettings.NfceSeries;
  AQuery.ParamByName('nfce_next_number').Value := ASettings.NfceNextNumber;
  AQuery.ParamByName('csc_id').Value := Nullable(ASettings.CscId);
end;

procedure TFiscalSettingsRepository.Insert(const ASettings: TFiscalSettings);
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'INSERT INTO establishment_fiscal (establishment_id, company_id, ' + Columns + ', version) ' +
      'VALUES (:establishment_id, :company_id, :legal_name, :trade_name, :state_registration, ' +
      ':municipal_registration, :tax_regime, :zip_code, :street, :street_number, :complement, :district, ' +
      ':city, :city_code, :state, :phone, :environment, :nfce_enabled, :nfce_series, :nfce_next_number, ' +
      ':csc_id, 1)';
    Q.Prepare; // tipos dos parâmetros descritos pelo Firebird (NULL sem tipo explícito)
    Q.ParamByName('establishment_id').AsString := ASettings.EstablishmentId;
    Q.ParamByName('company_id').AsString := ASettings.CompanyId;
    Bind(Q, ASettings);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TFiscalSettingsRepository.Update(const ASettings: TFiscalSettings; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'UPDATE establishment_fiscal SET legal_name = :legal_name, trade_name = :trade_name, ' +
      'state_registration = :state_registration, municipal_registration = :municipal_registration, ' +
      'tax_regime = :tax_regime, zip_code = :zip_code, street = :street, street_number = :street_number, ' +
      'complement = :complement, district = :district, city = :city, city_code = :city_code, state = :state, ' +
      'phone = :phone, environment = :environment, nfce_enabled = :nfce_enabled, nfce_series = :nfce_series, ' +
      'nfce_next_number = :nfce_next_number, csc_id = :csc_id, version = version + 1, updated_at = utc_now() ' +
      'WHERE establishment_id = :establishment_id AND version = :expected';
    Q.Prepare;
    Bind(Q, ASettings);
    Q.ParamByName('establishment_id').AsString := ASettings.EstablishmentId;
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Q.ExecSQL;
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

procedure TFiscalSettingsRepository.SaveCscToken(const AEstablishmentId: string; const AProtectedToken: TBytes;
  const AClear: Boolean);
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'UPDATE establishment_fiscal SET csc_token = :token WHERE establishment_id = :id';
    Q.ParamByName('id').AsString := AEstablishmentId;
    Q.ParamByName('token').DataType := ftBlob;
    if AClear then
      Q.ParamByName('token').Clear
    else
      Q.ParamByName('token').SetBlobRawData(Length(AProtectedToken), PByte(AProtectedToken));
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TFiscalSettingsRepository.SaveCertificate(const AEstablishmentId: string;
  const AProtectedPfx, AProtectedPassword: TBytes; const AInfo: TCertificateInfo);
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'UPDATE establishment_fiscal SET certificate = :pfx, certificate_password = :password, ' +
      'certificate_subject = :subject, certificate_document = :document, certificate_expires_at = :expires, ' +
      'version = version + 1, updated_at = utc_now() WHERE establishment_id = :id';
    Q.ParamByName('pfx').DataType := ftBlob;
    Q.ParamByName('pfx').SetBlobRawData(Length(AProtectedPfx), PByte(AProtectedPfx));
    Q.ParamByName('password').DataType := ftBlob;
    Q.ParamByName('password').SetBlobRawData(Length(AProtectedPassword), PByte(AProtectedPassword));
    Q.ParamByName('subject').AsString := Copy(AInfo.Subject, 1, 255);
    Q.ParamByName('document').AsString := AInfo.Document;
    Q.ParamByName('expires').AsString := AInfo.ExpiresAt;
    Q.ParamByName('id').AsString := AEstablishmentId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TFiscalSettingsRepository.ReadSecrets(const AEstablishmentId: string; out AProtectedPfx,
  AProtectedPassword, AProtectedCsc: TBytes): Boolean;
var
  Q: TFDQuery;
begin
  AProtectedPfx := nil; AProtectedPassword := nil; AProtectedCsc := nil;
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.Open('SELECT certificate, certificate_password, csc_token FROM establishment_fiscal ' +
      'WHERE establishment_id = :id', [AEstablishmentId]);
    Result := not Q.Eof and not Q.FieldByName('certificate').IsNull;
    if not Result then
      Exit;
    AProtectedPfx := Q.FieldByName('certificate').AsBytes;
    AProtectedPassword := Q.FieldByName('certificate_password').AsBytes;
    if not Q.FieldByName('csc_token').IsNull then
      AProtectedCsc := Q.FieldByName('csc_token').AsBytes;
  finally
    Q.Free;
  end;
end;

end.
