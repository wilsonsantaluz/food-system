unit RhemAliceFood.Desktop.Customers.Controller;

// Estado, validação e comandos da tela Clientes. Não conhece controles nem HTTP.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Customers.Gateway;

type
  TCustomerField = (cfName, cfDocument, cfCredit, cfStreet, cfCity, cfState, cfZip);

  // Erro de validação ligado ao campo que o usuário precisa corrigir.
  ECustomerField = class(Exception)
  private
    FField: TCustomerField;
    FHint: string;
  public
    constructor Create(const AField: TCustomerField; const AHint, AMessage: string);
    property Field: TCustomerField read FField;
    property Hint: string read FHint;
  end;

  // Textos como aparecem nos campos.
  TCustomerForm = record
    Name, Document, Phone, Phone2, Email, Credit: string;
    Active: Boolean;
  end;

  TCustomersController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<ICustomersGateway>;
    FCustomer: TCustomerRow;
    FAddress: TAddressRow;
    FListingFor: string;
  public
    OnStatus: TProc<string>;
    OnAddressesLoading: TProc;
    // Linhas para o grid (válidas só durante a chamada) e o Id a selecionar.
    OnAddresses: TProc<TJSONArray, string>;
    OnAddressesFailed: TProc<string>;
    OnAddressCleared: TProc;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<ICustomersGateway>);

    procedure NewCustomer;
    function LoadCustomer(const AJson: TJSONObject): TCustomerForm;
    function BuildBody(const AForm: TCustomerForm): TJSONObject;

    procedure LoadAddresses(const ASelectId: string = '');
    procedure NewAddress;
    function SelectAddress(const AJson: TJSONObject): TAddressRow;
    // Campos de texto do endereço; Id, versão e cliente vêm do estado.
    function ValidateAddress(const AForm: TAddressRow): TAddressRow;
    procedure SaveAddress(const AForm: TAddressRow);
    procedure RemoveAddress(const AId: string; const AVersion: Integer);

    function HasCustomer: Boolean;
    property Customer: TCustomerRow read FCustomer;
    property Address: TAddressRow read FAddress;
  end;

function OnlyDigits(const AText: string): string;
function FormatDocument(const ADigits: string): string;
function FormatPhone(const ADigits: string): string;
function ParseReais(const AText: string; out ACents: Int64): Boolean;
function ReaisText(const ACents: Int64): string;
// Estado do limite normalizado, para detectar alteração sem diferenças de formatação.
function CreditState(const AText: string): string;

implementation

function OnlyDigits(const AText: string): string;
var
  C: Char;
begin
  Result := '';
  for C in AText do
    if CharInSet(C, ['0'..'9']) then
      Result := Result + C;
end;

function FormatDocument(const ADigits: string): string;
begin
  Result := ADigits;
  if Length(ADigits) = 11 then
    Result := Copy(ADigits, 1, 3) + '.' + Copy(ADigits, 4, 3) + '.' + Copy(ADigits, 7, 3) + '-' +
      Copy(ADigits, 10, 2)
  else if Length(ADigits) = 14 then
    Result := Copy(ADigits, 1, 2) + '.' + Copy(ADigits, 3, 3) + '.' + Copy(ADigits, 6, 3) + '/' +
      Copy(ADigits, 9, 4) + '-' + Copy(ADigits, 13, 2);
end;

function FormatPhone(const ADigits: string): string;
begin
  Result := ADigits;
  if Length(ADigits) = 10 then
    Result := '(' + Copy(ADigits, 1, 2) + ') ' + Copy(ADigits, 3, 4) + '-' + Copy(ADigits, 7, 4)
  else if Length(ADigits) = 11 then
    Result := '(' + Copy(ADigits, 1, 2) + ') ' + Copy(ADigits, 3, 5) + '-' + Copy(ADigits, 7, 4);
end;

function ParseReais(const AText: string; out ACents: Int64): Boolean;
var
  S: string;
  Value: Double;
  DotPos, I: Integer;
begin
  ACents := 0;
  S := StringReplace(Trim(AText), 'R$', '', [rfReplaceAll, rfIgnoreCase]);
  S := StringReplace(S, ' ', '', [rfReplaceAll]);
  if Pos(',', S) > 0 then
    S := StringReplace(S, '.', '', [rfReplaceAll])
  else
  begin
    // "1.000" (milhar sem centavos) não deve virar R$ 1,00.
    DotPos := LastDelimiter('.', S);
    if (DotPos > 0) and (Length(S) - DotPos = 3) then
      for I := Length(S) downto 1 do
        if S[I] = '.' then
          Delete(S, I, 1);
  end;
  S := StringReplace(S, ',', '.', [rfReplaceAll]);
  Result := TryStrToFloat(S, Value, TFormatSettings.Invariant) and (Value >= 0);
  if Result then
    ACents := Round(Value * 100);
end;

function ReaisText(const ACents: Int64): string;
var
  Format_: TFormatSettings;
begin
  Format_ := TFormatSettings.Create('pt_BR');
  Format_.ThousandSeparator := '.';
  Format_.DecimalSeparator := ',';
  Result := FormatFloat('#,##0.00', ACents / 100, Format_);
end;

function CreditState(const AText: string): string;
var
  Cents: Int64;
begin
  if Trim(AText) = '' then
    Result := '0'
  else if ParseReais(AText, Cents) then
    Result := IntToStr(Cents)
  else
    Result := Trim(AText);
end;

constructor ECustomerField.Create(const AField: TCustomerField; const AHint, AMessage: string);
begin
  inherited Create(AMessage);
  FField := AField;
  FHint := AHint;
end;

constructor TCustomersController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<ICustomersGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

function TCustomersController.HasCustomer: Boolean;
begin
  Result := FCustomer.Id <> '';
end;

procedure TCustomersController.NewCustomer;
begin
  FCustomer := Default(TCustomerRow);
  FAddress := Default(TAddressRow);
end;

function TCustomersController.LoadCustomer(const AJson: TJSONObject): TCustomerForm;
begin
  FCustomer := ParseCustomer(AJson);
  FAddress := Default(TAddressRow);
  Result.Name := FCustomer.Name;
  Result.Document := FormatDocument(FCustomer.Document);
  Result.Phone := FormatPhone(FCustomer.Phone);
  Result.Phone2 := FormatPhone(FCustomer.Phone2);
  Result.Email := FCustomer.Email;
  Result.Credit := ReaisText(FCustomer.CreditLimitCents);
  Result.Active := FCustomer.Active;
end;

function TCustomersController.BuildBody(const AForm: TCustomerForm): TJSONObject;
var
  Row: TCustomerRow;
begin
  Row := FCustomer;
  Row.Name := Trim(AForm.Name);
  if Row.Name = '' then
    raise ECustomerField.Create(cfName, 'Informe o nome do cliente.', 'Informe o nome do cliente.');
  Row.Document := OnlyDigits(AForm.Document);
  if (Row.Document <> '') and not (Length(Row.Document) in [11, 14]) then
    raise ECustomerField.Create(cfDocument, 'CPF (11 d'#237'gitos) ou CNPJ (14 d'#237'gitos).',
      'CPF/CNPJ inv'#225'lido.');
  Row.CreditLimitCents := 0;
  if (Trim(AForm.Credit) <> '') and not ParseReais(AForm.Credit, Row.CreditLimitCents) then
    raise ECustomerField.Create(cfCredit, 'Valor em reais inv'#225'lido.',
      'Limite de fiado inv'#225'lido. Informe o valor em reais, por exemplo 250,00.');
  Row.Phone := OnlyDigits(AForm.Phone);
  Row.Phone2 := OnlyDigits(AForm.Phone2);
  Row.Email := AForm.Email;
  Row.Active := AForm.Active or (Row.Id = '');
  Result := CustomerBody(Row);
end;

procedure TCustomersController.LoadAddresses(const ASelectId: string);
var
  Gateway: ICustomersGateway;
  Requested, Selected: string;
  Data: TJSONObject;
begin
  if not HasCustomer then
    Exit;
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Requested := FCustomer.Id;
  Selected := ASelectId;
  if Selected = '' then
    Selected := FAddress.Id;
  FListingFor := Requested;
  OnAddressesLoading();
  Data := nil;
  FTasks.Run(
    procedure
    begin
      Data := Gateway.ListAddresses(Requested);
    end,
    procedure(AError: string)
    begin
      try
        // O usuário pode ter trocado de cliente enquanto a consulta rodava.
        if (Requested <> FCustomer.Id) or (Requested <> FListingFor) then
          Exit;
        if AError <> '' then
          OnAddressesFailed(AError)
        else
          OnAddresses(Data.GetValue('data') as TJSONArray, Selected);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TCustomersController.NewAddress;
begin
  FAddress := Default(TAddressRow);
end;

function TCustomersController.SelectAddress(const AJson: TJSONObject): TAddressRow;
begin
  FAddress := ParseAddress(AJson);
  Result := FAddress;
end;

function TCustomersController.ValidateAddress(const AForm: TAddressRow): TAddressRow;
begin
  Result := AForm;
  Result.Id := FAddress.Id;
  Result.Version := FAddress.Version;
  Result.CustomerId := FCustomer.Id;
  Result.ZipCode := OnlyDigits(AForm.ZipCode);
  if Trim(Result.Street) = '' then
    raise ECustomerField.Create(cfStreet, 'Informe a rua/avenida.', 'Informe a rua/avenida do endere'#231'o.');
  if Trim(Result.City) = '' then
    raise ECustomerField.Create(cfCity, 'Informe a cidade.', 'Informe a cidade do endere'#231'o.');
  if Result.State = '' then
    raise ECustomerField.Create(cfState, 'Selecione a UF.', 'Selecione a UF do endere'#231'o.');
  if (Result.ZipCode <> '') and (Length(Result.ZipCode) <> 8) then
    raise ECustomerField.Create(cfZip, 'CEP com 8 d'#237'gitos.', 'CEP inv'#225'lido.');
end;

procedure TCustomersController.SaveAddress(const AForm: TAddressRow);
var
  Gateway: ICustomersGateway;
  Row: TAddressRow;
  SavedId: string;
begin
  if not HasCustomer then
  begin
    OnStatus('Salve o cliente antes de incluir endere'#231'os.');
    Exit;
  end;
  Row := ValidateAddress(AForm);
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  if not FTasks.Run(
    procedure
    begin
      SavedId := Gateway.SaveAddress(Row);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus('Endere'#231'o n'#227'o salvo: ' + AError);
        Exit;
      end;
      OnStatus('Endere'#231'o salvo.');
      NewAddress;
      OnAddressCleared();
      LoadAddresses(SavedId);
    end) then
    OnStatus('Aguarde a opera'#231#227'o em andamento.');
end;

procedure TCustomersController.RemoveAddress(const AId: string; const AVersion: Integer);
var
  Gateway: ICustomersGateway;
  Id: string;
  Version: Integer;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := AId;
  Version := AVersion;
  if not FTasks.Run(
    procedure
    begin
      Gateway.DeleteAddress(Id, Version);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus('Endere'#231'o n'#227'o removido: ' + AError);
        Exit;
      end;
      OnStatus('Endere'#231'o removido.');
      NewAddress;
      OnAddressCleared();
      LoadAddresses;
    end) then
    OnStatus('Aguarde a opera'#231#227'o em andamento.');
end;

end.
