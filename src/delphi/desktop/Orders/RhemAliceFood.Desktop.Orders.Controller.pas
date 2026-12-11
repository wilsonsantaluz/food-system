unit RhemAliceFood.Desktop.Orders.Controller;

// Estado da tela Pedidos: cadastros, abas em andamento, pedido mostrado e ações.
// Sem regra de negócio: a API valida e calcula.

interface

uses
  System.SysUtils, System.Classes, System.JSON, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Orders.Gateway, RhemAliceFood.Desktop.Orders.View;

type
  TOrdersController = class
  private
    FRunner, FListRunner, FLookupRunner, FPrintRunner: ITaskRunner;
    FGateway: TFunc<IOrdersGateway>;
    FBusyOrder, FBusyList: Boolean;
    FTabs: TArray<TOrderTab>;
    FTables, FZones: TStringList;
    FMethods, FSalonMenu, FDeliveryMenu: TJSONArray;
    FOrder: TJSONObject;
    FSelectId: string;
    procedure SetOrder(const AOrder: TJSONObject);
    procedure LoadLookups;
    procedure ApplyTabs(const AOrders: TJSONArray; const AQuiet: Boolean);
    procedure Send(const ACall: TFunc<IOrdersGateway, TJSONObject>; const ADone: string);
  public
    OnStatus: TProc<string>;
    // Pedido mostrado (nil = nenhum).
    OnOrder: TProc<TJSONObject>;
    // Abas e índice selecionado.
    OnTabs: TProc<TArray<TOrderTab>, Integer>;
    constructor Create(const ARunner, AListRunner, ALookupRunner, APrintRunner: ITaskRunner;
      const AGateway: TFunc<IOrdersGateway>);
    destructor Destroy; override;
    procedure Reload;
    // AQuiet (atualização periódica): não escreve no rodapé e só recarrega o que mudou.
    procedure LoadOrders(const AQuiet: Boolean = False);
    procedure LoadOrder(const AId: string);
    procedure SelectOrder(const AId: string);
    procedure SelectTab(const AIndex: Integer);
    function Idle: Boolean;
    // Itens do cardápio do canal do pedido mostrado.
    function CurrentMenu: TJSONArray;
    function OrderId: string;

    procedure OpenTable(const ATableId: string);
    procedure CreateOrder(const ABody: string);
    procedure CancelItem(const AItemId, AReason: string);
    procedure SendToProduction;
    procedure AdvanceStage;
    procedure CancelOrder(const AReason: string);
    procedure PrintBill;
    // O pagamento mudou o pedido: recarrega as abas (o quitado e finalizado sai delas).
    procedure AfterPayment;

    property Order: TJSONObject read FOrder;
    property Tables: TStringList read FTables;
    property Zones: TStringList read FZones;
    property Methods: TJSONArray read FMethods;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

constructor TOrdersController.Create(const ARunner, AListRunner, ALookupRunner, APrintRunner: ITaskRunner;
  const AGateway: TFunc<IOrdersGateway>);
begin
  inherited Create;
  FRunner := ARunner;
  FListRunner := AListRunner;
  FLookupRunner := ALookupRunner;
  FPrintRunner := APrintRunner;
  FGateway := AGateway;
  FTables := TStringList.Create;
  FZones := TStringList.Create;
  FMethods := TJSONArray.Create;
  FSalonMenu := TJSONArray.Create;
  FDeliveryMenu := TJSONArray.Create;
end;

destructor TOrdersController.Destroy;
begin
  FRunner := nil;
  FListRunner := nil;
  FLookupRunner := nil;
  FPrintRunner := nil;
  FOrder.Free;
  FTables.Free;
  FZones.Free;
  FMethods.Free;
  FSalonMenu.Free;
  FDeliveryMenu.Free;
  inherited;
end;

function TOrdersController.OrderId: string;
begin
  if FOrder = nil then
    Result := ''
  else
    Result := JsonText(FOrder, 'id');
end;

// Fica com uma cópia (ou nenhum) e avisa a tela.
procedure TOrdersController.SetOrder(const AOrder: TJSONObject);
var
  Copy: TJSONObject;
begin
  Copy := nil;
  if AOrder <> nil then
    Copy := TJSONObject(AOrder.Clone);
  FOrder.Free;
  FOrder := Copy;
  OnOrder(FOrder);
end;

procedure TOrdersController.Reload;
begin
  SetOrder(nil);
  FTabs := [];
  OnTabs(FTabs, -1);
  if FGateway() = nil then
  begin
    OnStatus('Entre no sistema e escolha a filial para ver os pedidos.');
    Exit;
  end;
  LoadLookups;
  LoadOrders;
end;

function List(const AData: TJSONObject; const AName, AMember: string): TJSONArray;
var
  Value: TJSONValue;
begin
  Value := (AData.GetValue(AName) as TJSONObject).GetValue(AMember);
  Result := Value as TJSONArray;
end;

// Só produtos com preço vigente no canal.
function Priced(const AItems: TJSONArray): TJSONArray;
var
  Entry: TJSONValue;
begin
  Result := TJSONArray.Create;
  for Entry in AItems do
    if (Entry as TJSONObject).GetValue('amount_cents') is TJSONNumber then
      Result.AddElement(TJSONValue(Entry.Clone));
end;

procedure TOrdersController.LoadLookups;
var
  Gateway: IOrdersGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FLookupRunner.Run(
    procedure
    begin
      Data := Gateway.Lookups;
    end,
    procedure(AError: string)
    var
      Item: TJSONValue;
      Row: TJSONObject;
    begin
      try
        if AError <> '' then
        begin
          OnStatus('Cadastros não carregados: ' + AError);
          Exit;
        end;
        FTables.Clear;
        for Item in List(Data, 'tables', 'data') do
          FTables.AddPair(JsonText(Item as TJSONObject, 'id'),
            'Mesa ' + JsonText(Item as TJSONObject, 'identification'));
        FZones.Clear;
        for Item in List(Data, 'zones', 'data') do
        begin
          Row := Item as TJSONObject;
          FZones.AddPair(JsonText(Row, 'id'), JsonText(Row, 'description') + '  (' +
            FormatCents(JsonInt(Row, 'fee_cents')) + ')');
        end;
        FMethods.Free;
        FMethods := TJSONArray(List(Data, 'methods', 'data').Clone);
        FSalonMenu.Free;
        FSalonMenu := Priced(List(Data, 'salon', 'items'));
        FDeliveryMenu.Free;
        FDeliveryMenu := Priced(List(Data, 'delivery', 'items'));
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TOrdersController.Idle: Boolean;
begin
  Result := not FBusyOrder and not FBusyList;
end;

procedure TOrdersController.ApplyTabs(const AOrders: TJSONArray; const AQuiet: Boolean);
var
  Tabs: TArray<TOrderTab>;
  Keep, Shown: string;
  I, Index: Integer;
  Same, Stale: Boolean;
begin
  Keep := FSelectId;
  if Keep = '' then
    Keep := OrderId;
  Tabs := OrderTabs(AOrders);
  Shown := '';
  Index := -1;
  for I := 0 to High(Tabs) do
    if Tabs[I].Id = Keep then
    begin
      Shown := Tabs[I].Version;
      Index := I;
    end;
  Stale := (FOrder <> nil) and (Shown <> '') and (Shown <> JsonText(FOrder, 'version'));
  Same := Length(Tabs) = Length(FTabs);
  if Same then
    for I := 0 to High(Tabs) do
      if (Tabs[I].Id <> FTabs[I].Id) or (Tabs[I].Caption <> FTabs[I].Caption) then
        Same := False;
  // Atualização periódica sem mudança nas abas: só o pedido mostrado.
  if AQuiet and Same then
  begin
    if Stale then
      LoadOrder(OrderId);
    Exit;
  end;
  FTabs := Tabs;
  FSelectId := '';
  if (Index < 0) and (Length(FTabs) > 0) then
    Index := 0;
  OnTabs(FTabs, Index);
  if Index < 0 then
    SetOrder(nil) // o pedido mostrado terminou (pago e finalizado, ou cancelado)
  else if (OrderId <> FTabs[Index].Id) or (AQuiet and Stale) then
    LoadOrder(FTabs[Index].Id);
  if not AQuiet then
    OnStatus(Format('%d pedido(s) em andamento.', [Length(FTabs)]));
end;

procedure TOrdersController.LoadOrders(const AQuiet: Boolean);
var
  Gateway: IOrdersGateway;
  Data: TJSONObject;
  Quiet: Boolean;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusyList then
    Exit;
  Quiet := AQuiet;
  Data := nil;
  FBusyList := True;
  FListRunner.Run(
    procedure
    begin
      Data := Gateway.List;
    end,
    procedure(AError: string)
    begin
      try
        FBusyList := False;
        if AError <> '' then
        begin
          // Na atualização periódica uma falha momentânea não apaga a mensagem do funcionário.
          if not Quiet then
            OnStatus(AError);
          Exit;
        end;
        ApplyTabs(Data.GetValue('data') as TJSONArray, Quiet);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TOrdersController.LoadOrder(const AId: string);
var
  Gateway: IOrdersGateway;
  Id: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if (Gateway = nil) or (AId = '') or FBusyOrder then
    Exit;
  Id := AId;
  Data := nil;
  FBusyOrder := True;
  FRunner.Run(
    procedure
    begin
      Data := Gateway.Order(Id);
    end,
    procedure(AError: string)
    begin
      try
        FBusyOrder := False;
        if AError <> '' then
          OnStatus(AError)
        else
          SetOrder(Data);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TOrdersController.SelectOrder(const AId: string);
begin
  FSelectId := AId;
  LoadOrder(AId);
end;

procedure TOrdersController.SelectTab(const AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < Length(FTabs)) then
    LoadOrder(FTabs[AIndex].Id);
end;

function TOrdersController.CurrentMenu: TJSONArray;
var
  Channel: string;
begin
  // Retirada e entrega usam o cardápio do delivery.
  Channel := '';
  if FOrder <> nil then
    Channel := JsonText(FOrder, 'channel');
  if (Channel = 'pickup') or (Channel = 'delivery') then
    Result := FDeliveryMenu
  else
    Result := FSalonMenu;
end;

procedure TOrdersController.Send(const ACall: TFunc<IOrdersGateway, TJSONObject>; const ADone: string);
var
  Gateway: IOrdersGateway;
  Call: TFunc<IOrdersGateway, TJSONObject>;
  Done: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusyOrder then
    Exit;
  Call := ACall;
  Done := ADone;
  Data := nil;
  FBusyOrder := True;
  OnStatus('Enviando...');
  FRunner.Run(
    procedure
    begin
      Data := Call(Gateway);
    end,
    procedure(AError: string)
    begin
      try
        FBusyOrder := False;
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        SetOrder(Data);
        FSelectId := OrderId;
        LoadOrders;
        OnStatus(Done);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TOrdersController.CreateOrder(const ABody: string);
var
  Body: string;
begin
  Body := ABody;
  Send(
    function(AGateway: IOrdersGateway): TJSONObject
    begin
      Result := AGateway.CreateOrder(Body);
    end, 'Pedido aberto. Lance os itens (F3).');
end;

procedure TOrdersController.OpenTable(const ATableId: string);
var
  Body: string;
begin
  Body := '{"channel":"salon","table_id":"' + ATableId + '"}';
  Send(
    function(AGateway: IOrdersGateway): TJSONObject
    begin
      Result := AGateway.CreateOrder(Body);
    end, 'Pedido aberto na mesa. Lance os itens (F3).');
end;

procedure TOrdersController.CancelItem(const AItemId, AReason: string);
var
  Id, Suffix, Body: string;
  Json: TJSONObject;
begin
  if FOrder = nil then
    Exit;
  Json := TJSONObject.Create;
  try
    if AReason <> '' then
      Json.AddPair('reason', AReason);
    Body := Json.ToJSON;
  finally
    Json.Free;
  end;
  Id := OrderId;
  Suffix := '/items/' + AItemId + '/cancel';
  Send(
    function(AGateway: IOrdersGateway): TJSONObject
    begin
      Result := AGateway.Action(Id, Suffix, Body, 0);
    end, 'Item cancelado.');
end;

procedure TOrdersController.SendToProduction;
var
  Id: string;
  Items: TJSONValue;
  Item: TJSONValue;
  HasPending: Boolean;
begin
  if FOrder = nil then
    Exit;
  HasPending := False;
  Items := FOrder.GetValue('items');
  if Items is TJSONArray then
    for Item in TJSONArray(Items) do
      if (Item is TJSONObject) and (JsonText(TJSONObject(Item), 'status') = 'pending') then
      begin
        HasPending := True;
        Break;
      end;
  if not HasPending then
  begin
    OnStatus('Não há itens pendentes: os itens do tablet já foram enviados à produção automaticamente.');
    Exit;
  end;
  Id := OrderId;
  Send(
    function(AGateway: IOrdersGateway): TJSONObject
    begin
      Result := AGateway.Action(Id, '/send', '{}', 0);
    end, 'Itens enviados à produção.');
end;

procedure TOrdersController.AdvanceStage;
var
  Id, Body, Stage: string;
begin
  if FOrder = nil then
    Exit;
  Stage := NextStage(JsonText(FOrder, 'channel'), JsonText(FOrder, 'stage'));
  if Stage = '' then
    Exit;
  Id := OrderId;
  Body := '{"stage":"' + Stage + '"}';
  Send(
    function(AGateway: IOrdersGateway): TJSONObject
    begin
      Result := AGateway.Action(Id, '/stage', Body, 0);
    end, 'Etapa atualizada.');
end;

procedure TOrdersController.CancelOrder(const AReason: string);
var
  Id, Body: string;
  Version: Integer;
  Json: TJSONObject;
begin
  if FOrder = nil then
    Exit;
  Json := TJSONObject.Create.AddPair('reason', AReason);
  try
    Body := Json.ToJSON;
  finally
    Json.Free;
  end;
  Id := OrderId;
  Version := JsonInt(FOrder, 'version');
  Send(
    function(AGateway: IOrdersGateway): TJSONObject
    begin
      Result := AGateway.Action(Id, '/cancel', Body, Version);
    end, 'Pedido cancelado.');
end;

procedure TOrdersController.PrintBill;
var
  Gateway: IOrdersGateway;
  Id: string;
begin
  Gateway := FGateway();
  if (Gateway = nil) or (FOrder = nil) then
    Exit;
  Id := OrderId;
  FPrintRunner.Run(
    procedure
    begin
      Gateway.Print(Id, 'bill');
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
        OnStatus(AError)
      else
        OnStatus('Pré-conta na fila de impressão (tela Impressão).');
    end);
end;

procedure TOrdersController.AfterPayment;
begin
  FSelectId := OrderId;
  SetOrder(nil);
  LoadOrders;
end;

end.
