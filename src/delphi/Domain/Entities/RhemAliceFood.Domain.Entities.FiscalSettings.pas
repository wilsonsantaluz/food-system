unit RhemAliceFood.Domain.Entities.FiscalSettings;

// Parâmetros fiscais de uma filial (emitente da NFC-e). Regras:
// - formatos sempre validados (UF, CEP, código IBGE, IE, CSC, série e número);
// - com a NFC-e ativada, os dados do emitente, o CSC e um certificado A1 válido, do mesmo CNPJ
//   da filial e dentro da validade, são obrigatórios (legislação: o CSC é exigido).
// Segredos (token do CSC, certificado e senha) não fazem parte desta entidade: ficam cifrados
// na Infrastructure; aqui só aparecem os indicadores e os dados públicos do certificado.

interface

type
  TFiscalSettings = record
    EstablishmentId, CompanyId: string;
    LegalName, TradeName, StateRegistration, MunicipalRegistration: string;
    TaxRegime: Integer; // 0 = não informado; 1 Simples; 2 Simples (excesso); 3 Normal; 4 MEI
    ZipCode, Street, StreetNumber, Complement, District, City, CityCode, State, Phone: string;
    Production: Boolean; // False = homologação
    NfceEnabled: Boolean;
    NfceSeries, NfceNextNumber: Integer;
    CscId: string;
    CscConfigured: Boolean;
    CertificateConfigured: Boolean;
    CertificateSubject, CertificateDocument, CertificateExpiresAt: string;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
    // AEstablishmentCnpj: CNPJ cadastrado na filial; ANowUtc: instante ISO-8601 UTC atual.
    procedure Validate(const AEstablishmentCnpj, ANowUtc: string);
  end;

implementation

uses
  System.SysUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions;

const
  States: array[0..26] of string = ('AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MG', 'MS',
    'MT', 'PA', 'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO', 'RR', 'RS', 'SC', 'SE', 'SP', 'TO');

function Digits(const AText: string; const AMin, AMax: Integer): Boolean;
var
  C: Char;
begin
  Result := (Length(AText) >= AMin) and (Length(AText) <= AMax);
  for C in AText do
    Result := Result and CharInSet(C, ['0'..'9']);
end;

procedure Fail(const ACode: string);
begin
  raise EDomainValidation.Create(ACode);
end;

procedure Text(const AValue, AField: string; const AMax: Integer);
begin
  if (AValue <> '') and ((Length(AValue) > AMax) or (Trim(AValue) <> AValue)) then
    Fail('invalid_field:' + AField);
end;

procedure Require(const AValue, AField: string);
begin
  if AValue = '' then
    Fail('fiscal_required:' + AField);
end;

procedure TFiscalSettings.Validate(const AEstablishmentCnpj, ANowUtc: string);
begin
  Text(LegalName, 'legal_name', 160);
  Text(TradeName, 'trade_name', 160);
  Text(Street, 'street', 120);
  Text(StreetNumber, 'street_number', 20);
  Text(Complement, 'complement', 60);
  Text(District, 'district', 60);
  Text(City, 'city', 60);
  if (StateRegistration <> '') and not Digits(StateRegistration, 2, 14) and (StateRegistration <> 'ISENTO') then
    Fail('invalid_field:state_registration');
  Text(MunicipalRegistration, 'municipal_registration', 20);
  if (TaxRegime < 0) or (TaxRegime > 4) then
    Fail('invalid_field:tax_regime');
  if (ZipCode <> '') and not Digits(ZipCode, 8, 8) then
    Fail('invalid_field:zip_code');
  if (CityCode <> '') and not Digits(CityCode, 7, 7) then
    Fail('invalid_field:city_code');
  if (State <> '') and not MatchStr(State, States) then
    Fail('invalid_field:state');
  if (Phone <> '') and not Digits(Phone, 10, 11) then
    Fail('invalid_field:phone');
  if (CscId <> '') and not Digits(CscId, 1, 6) then
    Fail('invalid_field:csc_id');
  if (NfceSeries < 0) or (NfceSeries > 999) then
    Fail('invalid_field:nfce_series');
  if (NfceNextNumber < 1) or (NfceNextNumber > 999999999) then
    Fail('invalid_field:nfce_next_number');
  if not NfceEnabled then
    Exit;
  // NFC-e ativa: emitente completo, CSC e certificado válido da própria filial.
  if AEstablishmentCnpj = '' then
    Fail('fiscal_required:establishment_cnpj');
  Require(LegalName, 'legal_name');
  Require(StateRegistration, 'state_registration');
  if StateRegistration = 'ISENTO' then
    Fail('invalid_field:state_registration');
  if TaxRegime = 0 then
    Fail('fiscal_required:tax_regime');
  Require(ZipCode, 'zip_code');
  Require(Street, 'street');
  Require(StreetNumber, 'street_number');
  Require(District, 'district');
  Require(City, 'city');
  Require(CityCode, 'city_code');
  Require(State, 'state');
  Require(CscId, 'csc_id');
  if not CscConfigured then
    Fail('fiscal_required:csc_token');
  if not CertificateConfigured then
    Fail('fiscal_required:certificate');
  if CertificateDocument <> AEstablishmentCnpj then
    Fail('certificate_document_mismatch');
  if CertificateExpiresAt <= ANowUtc then
    Fail('certificate_expired');
end;

end.
