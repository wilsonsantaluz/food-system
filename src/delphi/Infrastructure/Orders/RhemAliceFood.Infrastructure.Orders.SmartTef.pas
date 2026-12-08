unit RhemAliceFood.Infrastructure.Orders.SmartTef;

// Smart TEF (POS Controle), API REST de https://docs.smarttef.com.br. Valores vão em reais com duas
// casas; a identificação da nossa cobrança é o charge_id; o acompanhamento é por consulta (sem IP
// público). Homologação e produção usam o mesmo endereço e se distinguem pelas credenciais da loja.
// Nada é reenviado: sem resposta clara o resultado é EGatewayUnknown.
// RHEMALICE_FOOD_SMARTTEF_URL substitui o endereço (testes).

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Application.Orders.CardPorts;

type
  TSmartTefGateway = class(TInterfacedObject, IPaymentGateway)
  private
    function Post(const AAccount: TGatewayAccount; const APath: string; const ABody: TJSONObject;
      out AStatus: Integer): TJSONValue;
    function Command(const AAccount: TGatewayAccount; const APath: string; const ACharge: TCardCharge;
      const AState: TGatewayState; const ARefusal: string): TCardResult;
  public
    function CreateCharge(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Query(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Cancel(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Refund(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    // Conversão de payment_status e de um item da consulta (públicas para teste).
    class function StateOf(const AStatus: string): TGatewayState; static;
    class function Parse(const AItem: TJSONObject): TCardResult; static;
  end;

implementation

uses
  System.Classes, System.Generics.Collections, System.Net.HttpClient, System.Net.URLClient;

const
  DefaultUrl = 'https://api.smarttef.mobi';
  TimeoutMs = 15000;

function Reais(const ACents: Int64): string;
begin
  Result := Format('%d.%.2d', [ACents div 100, ACents mod 100]);
end;

function Cents(const AText: string): Int64;
var
  Value: Currency;
begin
  if not TryStrToCurr(AText, Value, TFormatSettings.Invariant) then
    Exit(0);
  Result := Round(Value * 100);
end;

function Text(const AObject: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Result := ''
  else
    Result := Value.Value;
end;

class function TSmartTefGateway.StateOf(const AStatus: string): TGatewayState;
begin
  if AStatus = 'PDT' then Result := gsPending
  else if AStatus = 'PROC_PAG' then Result := gsProcessing
  else if AStatus = 'CNC' then Result := gsApproved
  else if AStatus = 'REJ_PAG' then Result := gsDeclined
  else if AStatus = 'CAN_ERP' then Result := gsCancelled
  else if (AStatus = 'SOL_EST') or (AStatus = 'PROC_EST') then Result := gsRefundPending
  else if AStatus = 'EST' then Result := gsRefunded
  else if AStatus = 'REJ_EST' then Result := gsRefundRejected
  else Result := gsUnrecognized; // PARTIAL_*: multipagamento não é usado por este sistema
end;

class function TSmartTefGateway.Parse(const AItem: TJSONObject): TCardResult;
begin
  Result := Default(TCardResult);
  Result.State := StateOf(Text(AItem, 'payment_status'));
  Result.ExternalId := Text(AItem, 'payment_identifier');
  Result.Nsu := Text(AItem, 'nsu_host');
  if Result.Nsu = '' then
    Result.Nsu := Text(AItem, 'nsu_sitef');
  Result.AuthorizationCode := Text(AItem, 'autorization_code'); // grafia da API
  Result.Brand := Text(AItem, 'card_brand');
  Result.Acquirer := Text(AItem, 'acquirer');
  Result.AcquirerDocument := Text(AItem, 'acquirer_cnpj');
  Result.AmountCents := Cents(Text(AItem, 'value'));
  Result.Reason := Text(AItem, 'reason');
end;

function TSmartTefGateway.Post(const AAccount: TGatewayAccount; const APath: string; const ABody: TJSONObject;
  out AStatus: Integer): TJSONValue;
var
  Client: THTTPClient;
  Content: TStringStream;
  Response: IHTTPResponse;
  Base: string;
begin
  Base := GetEnvironmentVariable('RHEMALICE_FOOD_SMARTTEF_URL');
  if Base = '' then
    Base := DefaultUrl;
  Client := THTTPClient.Create;
  Content := TStringStream.Create(ABody.ToJSON, TEncoding.UTF8);
  try
    Client.ConnectionTimeout := TimeoutMs;
    Client.ResponseTimeout := TimeoutMs;
    Client.HandleRedirects := False;
    try
      Response := Client.Post(Base + APath, Content, nil, [
        TNetHeader.Create('Authorization', 'Bearer ' + AAccount.StoreToken),
        TNetHeader.Create('ocp-apim-subscription-key', AAccount.GatewayKey),
        TNetHeader.Create('Content-Type', 'application/json')]);
      AStatus := Response.StatusCode;
      Result := TJSONObject.ParseJSONValue(Response.ContentAsString(TEncoding.UTF8));
    except
      on E: Exception do
        raise EGatewayUnknown.Create('card_no_answer');
    end;
  finally
    Content.Free;
    Client.Free;
  end;
  if (AStatus = 401) or (AStatus = 403) then
  begin
    Result.Free;
    raise EGatewayRejected.Create('card_provider_denied');
  end;
  // Conflito, tempo esgotado, limite e erro interno não dizem se o comando foi aceito.
  if (AStatus = 408) or (AStatus = 409) or (AStatus = 429) or (AStatus >= 500) or
    ((AStatus < 300) and (Result = nil)) then
  begin
    Result.Free;
    raise EGatewayUnknown.Create('card_no_answer');
  end;
end;

// Envelope {"status":..,"data":..} ou o conteúdo direto.
function Payload(const AValue: TJSONValue): TJSONValue;
begin
  Result := AValue;
  if (AValue is TJSONObject) and (TJSONObject(AValue).GetValue('data') <> nil) then
    Result := TJSONObject(AValue).GetValue('data');
end;

function TSmartTefGateway.CreateCharge(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
var
  Body: TJSONObject;
  Response: TJSONValue;
  Status: Integer;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('value', TJSONNumber.Create(Reais(ACharge.AmountCents)));
    Body.AddPair('payment_type', ACharge.Kind);
    Body.AddPair('installments', TJSONNumber.Create(ACharge.Installments));
    Body.AddPair('charge_id', ACharge.IntentId);
    Body.AddPair('order_type', 'CRD_UNICO');
    Body.AddPair('serial_pos', ACharge.TerminalSerial);
    Body.AddPair('has_details', TJSONBool.Create(True));
    Response := Post(AAccount, '/commands/order/create', Body, Status);
  finally
    Body.Free;
  end;
  try
    if Status >= 300 then
      raise EGatewayRejected.Create('card_provider_refused');
    if not (Payload(Response) is TJSONObject) then
      raise EGatewayUnknown.Create('card_no_answer');
    Result := Parse(TJSONObject(Payload(Response)));
    Result.AmountCents := 0;
    if Result.ExternalId = '' then
      raise EGatewayUnknown.Create('card_no_answer');
  finally
    Response.Free;
  end;
end;

function TSmartTefGateway.Query(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
var
  Body: TJSONObject;
  Response, Data: TJSONValue;
  Status: Integer;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('charge_id', ACharge.IntentId);
    Response := Post(AAccount, '/pooling/order/get', Body, Status);
  finally
    Body.Free;
  end;
  try
    if Status >= 300 then
    begin
      if (Status = 400) and (Response <> nil) and Response.ToJSON.Contains('payment order not found') then
      begin
        Result := Default(TCardResult);
        Result.State := gsNotFound;
        Exit;
      end;
      raise EGatewayUnknown.Create('card_no_answer');
    end;
    Data := Payload(Response);
    if not (Data is TJSONArray) or (TJSONArray(Data).Count <> 1) or not (TJSONArray(Data).Items[0] is TJSONObject) then
      raise EGatewayUnknown.Create('card_no_answer');
    Result := Parse(TJSONObject(TJSONArray(Data).Items[0]));
  finally
    Response.Free;
  end;
end;

function TSmartTefGateway.Command(const AAccount: TGatewayAccount; const APath: string; const ACharge: TCardCharge;
  const AState: TGatewayState; const ARefusal: string): TCardResult;
var
  Body: TJSONObject;
  Response: TJSONValue;
  Status: Integer;
  Refusal: string;
begin
  if ACharge.ExternalId = '' then
    raise EGatewayRejected.Create(ARefusal);
  Body := TJSONObject.Create;
  try
    Body.AddPair('payment_identifier', ACharge.ExternalId);
    Response := Post(AAccount, APath, Body, Status);
  finally
    Body.Free;
  end;
  try
    if Status >= 300 then
    begin
      Refusal := ARefusal;
      if (Response <> nil) and Response.ToJSON.Contains('PIX_REFUND_NOT_SUPPORTED') then
        Refusal := 'card_pix_refund_unsupported';
      raise EGatewayRejected.Create(Refusal);
    end;
    Result := Default(TCardResult);
    Result.State := AState;
    Result.ExternalId := ACharge.ExternalId;
  finally
    Response.Free;
  end;
end;

function TSmartTefGateway.Cancel(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
begin
  Result := Command(AAccount, '/commands/order/status/cancelar', ACharge, gsCancelled, 'card_cancel_unavailable');
end;

function TSmartTefGateway.Refund(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
begin
  Result := Command(AAccount, '/commands/order/status/estornar', ACharge, gsRefundPending,
    'card_refund_unavailable');
end;

end.
