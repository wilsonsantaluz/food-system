unit RhemAliceFood.Desktop.Cash.Gateway;

// Contrato HTTP/JSON do caixa. Os objetos devolvidos pertencem ao chamador.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  TCashMovementInput = record
    Withdrawal: Boolean;
    AmountCents: Int64;
    Reason: string;
  end;

  TCountedMethod = record
    MethodId: string;
    AmountCents: Int64;
  end;

  TCashCloseInput = record
    Counted: TArray<TCountedMethod>;
    Note: string;
  end;

  ICashGateway = interface
    ['{8B21D5E0-3A74-4C69-B2F8-6E9A04C17D53}']
    // Nil quando não há caixa aberto.
    function Current: TJSONObject;
    function PaymentMethods: TJSONObject;
    function Open(const AOpeningCents: Int64; const ANote: string): TJSONObject;
    function AddMovement(const ASessionId: string; const AInput: TCashMovementInput): TJSONObject;
    function Close(const ASessionId: string; const AVersion: Integer; const AInput: TCashCloseInput): TJSONObject;
  end;

  THttpCashGateway = class(TInterfacedObject, ICashGateway)
  private
    FClient: TApiClient;
    FToken, FCompanyId, FSessions: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
    function Current: TJSONObject;
    function PaymentMethods: TJSONObject;
    function Open(const AOpeningCents: Int64; const ANote: string): TJSONObject;
    function AddMovement(const ASessionId: string; const AInput: TCashMovementInput): TJSONObject;
    function Close(const ASessionId: string; const AVersion: Integer; const AInput: TCashCloseInput): TJSONObject;
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewCashGateway(const ASession: TDesktopSession): ICashGateway;

implementation

function NewCashGateway(const ASession: TDesktopSession): ICashGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpCashGateway.Create(ASession.Client, ASession.Token, ASession.CompanyId, ASession.EstablishmentId);
end;

function Take(const ABody: TJSONObject): string;
begin
  try
    Result := ABody.ToJSON;
  finally
    ABody.Free;
  end;
end;

constructor THttpCashGateway.Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FCompanyId := ACompanyId;
  FSessions := '/v1/establishments/' + AEstablishmentId + '/cash-sessions';
end;

function THttpCashGateway.Current: TJSONObject;
begin
  Result := FClient.TryGet(FToken, FSessions + '/current');
end;

function THttpCashGateway.PaymentMethods: TJSONObject;
begin
  Result := FClient.Get(FToken, '/v1/companies/' + FCompanyId + '/payment-methods?page_size=100&active=true');
end;

function THttpCashGateway.Open(const AOpeningCents: Int64; const ANote: string): TJSONObject;
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  Body.AddPair('opening_cents', TJSONNumber.Create(AOpeningCents));
  if Trim(ANote) <> '' then
    Body.AddPair('note', Trim(ANote));
  Result := FClient.Post(FToken, FSessions, Take(Body));
end;

function THttpCashGateway.AddMovement(const ASessionId: string; const AInput: TCashMovementInput): TJSONObject;
const
  Kinds: array[Boolean] of string = ('supply', 'withdrawal');
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  Body.AddPair('kind', Kinds[AInput.Withdrawal]);
  Body.AddPair('amount_cents', TJSONNumber.Create(AInput.AmountCents));
  Body.AddPair('reason', Trim(AInput.Reason));
  Result := FClient.Post(FToken, FSessions + '/' + ASessionId + '/movements', Take(Body));
end;

function THttpCashGateway.Close(const ASessionId: string; const AVersion: Integer;
  const AInput: TCashCloseInput): TJSONObject;
var
  Body: TJSONObject;
  Counted: TJSONArray;
  Item: TCountedMethod;
begin
  Body := TJSONObject.Create;
  Counted := TJSONArray.Create;
  Body.AddPair('counted', Counted);
  for Item in AInput.Counted do
    Counted.AddElement(TJSONObject.Create.AddPair('payment_method_id', Item.MethodId)
      .AddPair('amount_cents', TJSONNumber.Create(Item.AmountCents)));
  if Trim(AInput.Note) <> '' then
    Body.AddPair('note', Trim(AInput.Note));
  Result := FClient.PostAction(FToken, FSessions + '/' + ASessionId + '/close', Take(Body), AVersion);
end;

end.
