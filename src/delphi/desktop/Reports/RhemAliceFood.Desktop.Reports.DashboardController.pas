unit RhemAliceFood.Desktop.Reports.DashboardController;

// Resumo do dia da filial: consulta e totaliza o que a API devolve para o dashboard.

interface

uses
  System.SysUtils, System.Classes, System.JSON, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Reports.DashboardData, RhemAliceFood.Desktop.Reports.Gateway;

type
  TDashboardController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IDashboardGateway>;
  public
    OnData: TProc<TDashboardData>;
    OnError: TProc<string>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IDashboardGateway>);
    destructor Destroy; override;
    procedure Load(const AEstablishmentName: string; const AReadFloor, AReadOrders, ACash: Boolean);
  end;

// AData: rooms, tables, orders e cash (presentes conforme as permissões). AToday: 'yyyy-mm-dd'.
function BuildDashboard(const AData: TJSONObject; const AEstablishmentName, AToday: string): TDashboardData;

implementation

uses
  System.DateUtils, System.Generics.Collections, RhemAliceFood.Desktop.Core.Api;

function Rows(const AData: TJSONObject; const AName: string): TJSONArray;
begin
  Result := (AData.GetValue(AName) as TJSONObject).GetValue('data') as TJSONArray;
end;

procedure AddChannel(var AInfo: TDashboardData; const AChannel: string; const ATotal: Int64);
var
  I, Index: Integer;
begin
  Index := -1;
  for I := 0 to High(AInfo.Channels) do
    if AInfo.Channels[I].Channel = AChannel then
      Index := I;
  if Index < 0 then
  begin
    SetLength(AInfo.Channels, Length(AInfo.Channels) + 1);
    Index := High(AInfo.Channels);
    AInfo.Channels[Index].Channel := AChannel;
  end;
  Inc(AInfo.Channels[Index].Count);
  Inc(AInfo.Channels[Index].TotalCents, ATotal);
end;

function BuildDashboard(const AData: TJSONObject; const AEstablishmentName, AToday: string): TDashboardData;
var
  // Mesa ocupada = pedido aberto ou em fechamento nela.
  OpenByTable: TDictionary<string, TJSONObject>;
  Item, Room: TJSONValue;
  Row, Order: TJSONObject;
  Tables: TJSONArray;
  Status: string;
  PaidAt: TDateTime;
  I: Integer;
begin
  Result := Default(TDashboardData);
  Result.EstablishmentName := AEstablishmentName;
  OpenByTable := TDictionary<string, TJSONObject>.Create;
  try
    Result.OrdersAvailable := AData.GetValue('orders') <> nil;
    if Result.OrdersAvailable then
      for Item in Rows(AData, 'orders') do
      begin
        Row := Item as TJSONObject;
        Status := JsonText(Row, 'status');
        if (Status = 'open') or (Status = 'closing') then
        begin
          Inc(Result.OpenCount);
          if JsonText(Row, 'table_id') <> '' then
            OpenByTable.AddOrSetValue(JsonText(Row, 'table_id'), Row);
        end;
        if (JsonText(Row, 'business_date') <> AToday) or (Status = 'cancelled') then
          Continue;
        Inc(Result.OrdersToday);
        if Status <> 'paid' then
          Continue;
        Inc(Result.PaidCount);
        Inc(Result.SalesCents, JsonInt(Row, 'total_cents'));
        // paid_at vem em UTC (ISO 8601): o gráfico usa a hora local.
        if TryISO8601ToDate(JsonText(Row, 'paid_at'), PaidAt, False) then
          Inc(Result.SalesByHour[HourOf(PaidAt)], JsonInt(Row, 'total_cents'));
        AddChannel(Result, JsonText(Row, 'channel'), JsonInt(Row, 'total_cents'));
      end;
    Result.CashAvailable := AData.GetValue('cash') <> nil;
    Result.CashOpen := AData.GetValue('cash') is TJSONObject;
    Result.TablesAvailable := AData.GetValue('tables') <> nil;
    if not Result.TablesAvailable then
      Exit;
    Tables := Rows(AData, 'tables');
    SetLength(Result.Tables, Tables.Count);
    for I := 0 to Tables.Count - 1 do
    begin
      Row := Tables.Items[I] as TJSONObject;
      Result.Tables[I].Id := JsonText(Row, 'id');
      Result.Tables[I].Identification := JsonText(Row, 'identification');
      Result.Tables[I].Capacity := JsonInt(Row, 'capacity');
      for Room in Rows(AData, 'rooms') do
        if JsonText(Room as TJSONObject, 'id') = JsonText(Row, 'room_id') then
          Result.Tables[I].RoomName := JsonText(Room as TJSONObject, 'name');
      if OpenByTable.TryGetValue(Result.Tables[I].Id, Order) then
      begin
        Result.Tables[I].OrderId := JsonText(Order, 'id');
        Result.Tables[I].OrderNumber := JsonInt(Order, 'number');
        Result.Tables[I].OrderStatus := JsonText(Order, 'status');
        Result.Tables[I].TotalCents := JsonInt(Order, 'total_cents');
      end;
    end;
  finally
    OpenByTable.Free;
  end;
end;

constructor TDashboardController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IDashboardGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TDashboardController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TDashboardController.Load(const AEstablishmentName: string; const AReadFloor, AReadOrders,
  ACash: Boolean);
var
  Gateway: IDashboardGateway;
  Name: string;
  Floor, Orders, Cash: Boolean;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Name := AEstablishmentName;
  Floor := AReadFloor;
  Orders := AReadOrders;
  Cash := ACash;
  Data := nil;
  FTasks.Run(
    procedure
    begin
      Data := Gateway.Load(Floor, Orders, Cash);
    end,
    procedure(AError: string)
    var
      Info: TDashboardData;
    begin
      try
        if AError <> '' then
        begin
          OnError(AError);
          Info := Default(TDashboardData);
          Info.EstablishmentName := Name;
          OnData(Info);
        end
        else
          OnData(BuildDashboard(Data, Name, FormatDateTime('yyyy-mm-dd', Date)));
      finally
        FreeAndNil(Data);
      end;
    end);
end;

end.
