unit RhemAliceFood.Desktop.Cash.Grid;

// Linhas dos grids do caixa e o cupom do resumo (48 colunas). Sem controles.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections;

// Movimentos com descrição, hora local e coluna de entrada ou saída. O chamador é dono.
function CashMovementRows(const ASession: TJSONObject): TJSONArray;
// Resumo: saldo inicial, entradas por forma, saídas e saldo final. O chamador é dono.
function CashSummaryRows(const ASession: TJSONObject): TJSONArray;
function CashSummaryText(const ASession: TJSONObject; const ACompany, AEstablishment: string;
  const APrintedAt: TDateTime): string;
function CashResultText(const AClosedSession: TJSONObject): string;

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

function KindLabel(const AKind: string): string;
begin
  if AKind = 'supply' then Result := 'Suprimento'
  else if AKind = 'withdrawal' then Result := 'Sangria'
  else if AKind = 'payment' then Result := 'Recebimento'
  else if AKind = 'change' then Result := 'Troco'
  else Result := AKind;
end;

function ChannelText(const AChannel, ATable: string): string;
begin
  if ATable <> '' then Result := 'Mesa ' + ATable
  else if AChannel = 'counter' then Result := 'Balcão'
  else if AChannel = 'pickup' then Result := 'Retirada'
  else if AChannel = 'delivery' then Result := 'Entrega'
  else Result := AChannel;
end;

// Descrição do movimento como no Consumer: "Pedido nº 6 (Mesa Z01)", "Sangria: motivo"...
function MovementText(const AMovement: TJSONObject): string;
var
  Kind, Order: string;
begin
  Kind := JsonText(AMovement, 'kind');
  Order := '';
  if JsonInt(AMovement, 'order_number') > 0 then
    Order := Format('nº %d (%s)', [JsonInt(AMovement, 'order_number'),
      ChannelText(JsonText(AMovement, 'order_channel'), JsonText(AMovement, 'table_identification'))]);
  if Kind = 'payment' then
  begin
    if Order <> '' then Result := 'Pedido ' + Order
    else if JsonText(AMovement, 'customer_id') <> '' then Result := 'Recebimento de fiado'
    else Result := 'Recebimento';
  end
  else if Kind = 'change' then
    Result := 'Troco do pedido ' + Order
  else
    Result := KindLabel(Kind) + ': ' + JsonText(AMovement, 'reason');
end;

function IsEntry(const AKind: string): Boolean;
begin
  Result := (AKind = 'payment') or (AKind = 'supply');
end;

function CashMovementRows(const ASession: TJSONObject): TJSONArray;
var
  Item: TJSONValue;
  Movement, Row: TJSONObject;
  Column: string;
begin
  Result := TJSONArray.Create;
  for Item in ASession.GetValue('movements') as TJSONArray do
  begin
    Movement := Item as TJSONObject;
    Row := TJSONObject(Movement.Clone);
    Row.AddPair('description', MovementText(Movement));
    Row.AddPair('created_local', LocalDateTimeText(JsonText(Movement, 'created_at')));
    if IsEntry(JsonText(Movement, 'kind')) then Column := 'in_cents' else Column := 'out_cents';
    Row.AddPair(Column, TJSONNumber.Create(JsonInt(Movement, 'amount_cents')));
    Result.AddElement(Row);
  end;
end;

function CashSummaryRows(const ASession: TJSONObject): TJSONArray;
var
  Rows: TJSONArray;
  Item: TJSONValue;
  Movement: TJSONObject;
  Methods: TStringList; // "forma=centavos" dos recebimentos
  Kind, Method: string;
  Supplies, Withdrawals, Change, Cash, Amount: Int64;
  I: Integer;

  procedure Line(const ALabel: string; const ACents: Int64);
  begin
    Rows.AddElement(TJSONObject.Create.AddPair('label', ALabel).AddPair('value_cents', TJSONNumber.Create(ACents)));
  end;

begin
  Supplies := 0;
  Withdrawals := 0;
  Change := 0;
  Cash := 0;
  Methods := TStringList.Create;
  try
    for Item in ASession.GetValue('movements') as TJSONArray do
    begin
      Movement := Item as TJSONObject;
      Kind := JsonText(Movement, 'kind');
      Amount := JsonInt(Movement, 'amount_cents');
      if Kind = 'supply' then Inc(Supplies, Amount)
      else if Kind = 'withdrawal' then Inc(Withdrawals, Amount)
      else if Kind = 'change' then Inc(Change, Amount)
      else
      begin
        Method := JsonText(Movement, 'method_description');
        Methods.Values[Method] := IntToStr(StrToInt64Def(Methods.Values[Method], 0) + Amount);
      end;
    end;
    Rows := TJSONArray.Create;
    Line('(+) Saldo inicial', JsonInt(ASession, 'opening_cents'));
    for I := 0 to Methods.Count - 1 do
      Line('(+) ' + Methods.Names[I], StrToInt64Def(Methods.ValueFromIndex[I], 0));
    if Supplies > 0 then Line('(+) Suprimentos', Supplies);
    if Withdrawals > 0 then Line('(-) Sangrias', Withdrawals);
    if Change > 0 then Line('(-) Troco', Change);
    if ASession.GetValue('totals') is TJSONArray then
      for Item in TJSONArray(ASession.GetValue('totals')) do
        if JsonText(Item as TJSONObject, 'method_code') = 'DIN' then
          Cash := JsonInt(Item as TJSONObject, 'expected_cents');
    Line('(=) Saldo final em dinheiro', Cash);
    Line('(=) Saldo final (tudo)', JsonInt(ASession, 'expected_cents'));
    Result := Rows;
  finally
    Methods.Free;
  end;
end;

function CashSummaryText(const ASession: TJSONObject; const ACompany, AEstablishment: string;
  const APrintedAt: TDateTime): string;
var
  Text: TStringList;
  Rows: TJSONArray;
  Item: TJSONValue;
  Row: TJSONObject;
  Value: string;
begin
  Text := TStringList.Create;
  try
    Text.Add('RESUMO DO CAIXA');
    if ACompany <> '' then
      Text.Add(ACompany + ' - ' + AEstablishment);
    Text.Add('Operador: ' + JsonText(ASession, 'operator_name'));
    Text.Add('Aberto em: ' + LocalDateTimeText(JsonText(ASession, 'opened_at')));
    Text.Add('Impresso em: ' + FormatDateTime('dd/mm/yyyy hh:nn', APrintedAt));
    Text.Add(StringOfChar('-', 48));
    Rows := CashSummaryRows(ASession);
    try
      for Item in Rows do
      begin
        Row := Item as TJSONObject;
        Value := FormatCents(JsonInt(Row, 'value_cents'));
        Text.Add(Copy(JsonText(Row, 'label'), 1, 47 - Length(Value)).PadRight(48 - Length(Value)) + Value);
      end;
    finally
      Rows.Free;
    end;
    Text.Add(StringOfChar('-', 48));
    Text.Add('MOVIMENTOS');
    Rows := CashMovementRows(ASession);
    try
      for Item in Rows do
      begin
        Row := Item as TJSONObject;
        if JsonInt(Row, 'in_cents') > 0 then
          Value := '+' + FormatCents(JsonInt(Row, 'in_cents'))
        else
          Value := '-' + FormatCents(JsonInt(Row, 'out_cents'));
        Text.Add(Copy(JsonText(Row, 'created_local'), 12, 5) + ' ' +
          Copy(JsonText(Row, 'description'), 1, 41 - Length(Value)).PadRight(42 - Length(Value)) + Value);
      end;
    finally
      Rows.Free;
    end;
    Text.Add('');
    Result := Text.Text;
  finally
    Text.Free;
  end;
end;

function CashResultText(const AClosedSession: TJSONObject): string;
begin
  Result := Format('Esperado %s, contado %s, diferença %s.',
    [FormatCents(JsonInt(AClosedSession, 'expected_cents')), FormatCents(JsonInt(AClosedSession, 'counted_cents')),
     FormatCents(JsonInt(AClosedSession, 'difference_cents'))]);
end;

end.
