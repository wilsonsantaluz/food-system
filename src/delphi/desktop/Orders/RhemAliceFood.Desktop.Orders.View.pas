unit RhemAliceFood.Desktop.Orders.View;

// Apresentação do pedido sem controles: abas, resumo, linhas dos grids e próxima etapa.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections;

type
  TOrderTab = record
    Id, Caption, Version: string;
  end;

  TOrderCommands = record
    AddItem, Send, CancelItem, Pay, CancelOrder, PrintBill: Boolean;
  end;

// Abas: pedidos em andamento, mais retirada/entrega pagas que ainda não terminaram.
function OrderTabs(const AOrders: TJSONArray): TArray<TOrderTab>;
function OrderTitle(const AOrder: TJSONObject): string;
function OrderInfo(const AOrder: TJSONObject): string;
// Itens com situação e origem em português. O chamador é dono.
function OrderItemRows(const AOrder: TJSONObject): TJSONArray;
// '' quando não há próxima etapa.
function NextStage(const AChannel, AStage: string): string;
function StageLabel(const AStage: string): string;
function OrderCommands(const AStatus: string): TOrderCommands;

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

const
  Channels: array[0..3] of string = ('salon', 'counter', 'pickup', 'delivery');
  ChannelLabels: array[0..3] of string = ('Salão', 'Balcão', 'Retirada', 'Entrega');
  StageCodes: array[0..5] of string = ('started', 'preparing', 'ready', 'dispatched', 'delivered', 'picked_up');
  StageLabels: array[0..5] of string = ('Iniciado', 'Preparando', 'Pronto', 'Em rota', 'Entregue', 'Retirado');
  StatusCodes: array[0..3] of string = ('open', 'closing', 'paid', 'cancelled');
  StatusLabels: array[0..3] of string = ('Aberto', 'Em fechamento', 'Pago', 'Cancelado');
  ItemStatusCodes: array[0..2] of string = ('pending', 'sent', 'cancelled');
  ItemStatusLabels: array[0..2] of string = ('Pendente', 'Enviado', 'Cancelado');
  OriginCodes: array[0..1] of string = ('staff', 'tablet');
  OriginLabels: array[0..1] of string = ('Atendente', 'Tablet');

function LabelOf(const ACode: string; const ACodes, ALabels: array of string): string;
var
  I: Integer;
begin
  for I := 0 to High(ACodes) do
    if ACodes[I] = ACode then
      Exit(ALabels[I]);
  Result := ACode;
end;

function StageLabel(const AStage: string): string;
begin
  Result := LabelOf(AStage, StageCodes, StageLabels);
end;

function OrderTabs(const AOrders: TJSONArray): TArray<TOrderTab>;
var
  Item: TJSONValue;
  Row: TJSONObject;
  Status, Stage: string;
  Tab: TOrderTab;
begin
  Result := [];
  for Item in AOrders do
  begin
    Row := Item as TJSONObject;
    Status := JsonText(Row, 'status');
    Stage := JsonText(Row, 'stage');
    if not ((Status = 'open') or (Status = 'closing') or
      ((Status = 'paid') and (Stage <> '') and (Stage <> 'delivered') and (Stage <> 'picked_up'))) then
      Continue;
    Tab.Id := JsonText(Row, 'id');
    Tab.Version := JsonText(Row, 'version');
    Tab.Caption := '#' + JsonText(Row, 'number') + ' ';
    if JsonText(Row, 'table_identification') <> '' then
      Tab.Caption := Tab.Caption + 'Mesa ' + JsonText(Row, 'table_identification')
    else
      Tab.Caption := Tab.Caption + LabelOf(JsonText(Row, 'channel'), Channels, ChannelLabels);
    if JsonText(Row, 'customer_name') <> '' then
      Tab.Caption := Tab.Caption + ' · ' + JsonText(Row, 'customer_name');
    Result := Result + [Tab];
  end;
end;

function OrderTitle(const AOrder: TJSONObject): string;
begin
  Result := 'Pedido ' + JsonText(AOrder, 'number') + ' · ' +
    LabelOf(JsonText(AOrder, 'channel'), Channels, ChannelLabels) + ' · ' +
    LabelOf(JsonText(AOrder, 'status'), StatusCodes, StatusLabels);
end;

function OrderInfo(const AOrder: TJSONObject): string;
var
  Place: TJSONObject;

  function Money(const AName: string): string;
  begin
    Result := FormatCents(JsonInt(AOrder, AName));
  end;

begin
  Result := '';
  if JsonText(AOrder, 'table_identification') <> '' then
    Result := 'Mesa ' + JsonText(AOrder, 'table_identification') + '   ';
  if JsonText(AOrder, 'call_number') <> '' then
    Result := Result + 'Senha ' + JsonText(AOrder, 'call_number') + '   ';
  if JsonText(AOrder, 'customer_name') <> '' then
    Result := Result + 'Cliente: ' + JsonText(AOrder, 'customer_name') + ' ' +
      JsonText(AOrder, 'customer_phone') + '   ';
  if AOrder.GetValue('delivery_address') is TJSONObject then
  begin
    Place := TJSONObject(AOrder.GetValue('delivery_address'));
    Result := Result + 'Entrega: ' + JsonText(Place, 'street') + ', ' + JsonText(Place, 'number') + ' ' +
      JsonText(Place, 'district') + ' - ' + JsonText(Place, 'city') + ' (' +
      JsonText(AOrder, 'delivery_zone_description') + ')   ';
  end;
  if JsonText(AOrder, 'stage') <> '' then
    Result := Result + 'Etapa: ' + StageLabel(JsonText(AOrder, 'stage')) + '   ';
  if JsonText(AOrder, 'note') <> '' then
    Result := Result + 'Obs.: ' + JsonText(AOrder, 'note') + '   ';
  Result := Result + sLineBreak + Format('Subtotal %s   Serviço %s   Entrega %s   Desconto %s   Total %s   ' +
    'Pago %s   Falta %s', [Money('subtotal_cents'), Money('service_fee_cents'), Money('delivery_fee_cents'),
    Money('discount_cents'), Money('total_cents'),
    FormatCents(JsonInt(AOrder, 'paid_cents') - JsonInt(AOrder, 'change_cents')), Money('balance_cents')]);
end;

function OrderItemRows(const AOrder: TJSONObject): TJSONArray;
var
  Item: TJSONValue;
  Row: TJSONObject;
begin
  Result := TJSONArray.Create;
  for Item in AOrder.GetValue('items') as TJSONArray do
  begin
    Row := TJSONObject(Item.Clone);
    Row.AddPair('status_label', LabelOf(JsonText(Row, 'status'), ItemStatusCodes, ItemStatusLabels));
    Row.AddPair('origin_label', LabelOf(JsonText(Row, 'origin'), OriginCodes, OriginLabels));
    Result.AddElement(Row);
  end;
end;

function NextStage(const AChannel, AStage: string): string;
var
  I, Current: Integer;
begin
  Result := '';
  Current := -1;
  for I := 0 to High(StageCodes) do
    if StageCodes[I] = AStage then
      Current := I;
  if Current < 0 then
    Exit;
  // Retirada: ... Pronto → Retirado; entrega: ... Em rota → Entregue.
  for I := Current + 1 to High(StageCodes) do
    if ((AChannel = 'delivery') and (StageCodes[I] <> 'picked_up')) or
      ((AChannel = 'pickup') and (StageCodes[I] <> 'dispatched') and (StageCodes[I] <> 'delivered')) then
      Exit(StageCodes[I]);
end;

function OrderCommands(const AStatus: string): TOrderCommands;
var
  Open, Closing: Boolean;
begin
  Open := AStatus = 'open';
  Closing := AStatus = 'closing';
  Result.AddItem := Open;
  Result.Send := Open;
  Result.CancelItem := Open;
  Result.Pay := Open or Closing;
  Result.CancelOrder := Open or Closing;
  Result.PrintBill := AStatus <> 'cancelled';
end;

end.
