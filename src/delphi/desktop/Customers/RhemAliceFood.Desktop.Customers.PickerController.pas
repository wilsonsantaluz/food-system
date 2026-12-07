unit RhemAliceFood.Desktop.Customers.PickerController;

// Escolha do cliente para fiado: pesquisa, saldo da conta e limite disponível.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.Gateway;

type
  TCustomerPickerController = class
  private
    FSearchTasks, FAccountTasks: ITaskRunner;
    FGateway: TFunc<IOrdersGateway>;
    FSelected, FAccountId: string;
    FAvailable: Int64;
  public
    OnStatus: TProc<string>;
    OnSearching: TProc;
    OnCustomers: TProc<TJSONArray>;
    OnSearchFailed: TProc<string>;
    // Quanto falta pagar no pedido.
    Balance: Int64;
    constructor Create(const ASearchTasks, AAccountTasks: ITaskRunner; const AGateway: TFunc<IOrdersGateway>);
    destructor Destroy; override;
    procedure Search(const AText: string);
    procedure Select(const AId, AName: string);
    // False (com o motivo no status) quando o limite conhecido não cobre o que falta.
    function CanCharge(const AId: string): Boolean;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

constructor TCustomerPickerController.Create(const ASearchTasks, AAccountTasks: ITaskRunner;
  const AGateway: TFunc<IOrdersGateway>);
begin
  inherited Create;
  FSearchTasks := ASearchTasks;
  FAccountTasks := AAccountTasks;
  FGateway := AGateway;
end;

destructor TCustomerPickerController.Destroy;
begin
  FSearchTasks := nil;
  FAccountTasks := nil;
  inherited;
end;

procedure TCustomerPickerController.Search(const AText: string);
var
  Gateway: IOrdersGateway;
  Text: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Text := AText;
  Data := nil;
  OnSearching();
  FSearchTasks.Run(
    procedure
    begin
      Data := Gateway.SearchCustomers(Text, 100);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
          OnSearchFailed(AError)
        else
          OnCustomers(Data.GetValue('data') as TJSONArray);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TCustomerPickerController.Select(const AId, AName: string);
var
  Gateway: IOrdersGateway;
  Id: string;
  Data: TJSONObject;
begin
  FSelected := AId;
  FAccountId := '';
  FAvailable := 0;
  if AId = '' then
  begin
    OnStatus('');
    Exit;
  end;
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  OnStatus(AName + ': consultando saldo...');
  Id := AId;
  Data := nil;
  FAccountTasks.Run(
    procedure
    begin
      Data := Gateway.CustomerAccount(Id);
    end,
    procedure(AError: string)
    begin
      try
        if Id <> FSelected then
          Exit;
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        FAccountId := Id;
        FAvailable := JsonInt(Data, 'available_cents');
        OnStatus(Format('Limite %s · Saldo devedor %s · Disponível %s', [
          FormatCents(JsonInt(Data, 'credit_limit_cents')), FormatCents(JsonInt(Data, 'balance_cents')),
          FormatCents(FAvailable)]));
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TCustomerPickerController.CanCharge(const AId: string): Boolean;
begin
  Result := (FAccountId <> AId) or (FAvailable >= Balance);
  if not Result then
    OnStatus('Limite insuficiente: disponível ' + FormatCents(FAvailable) + ', faltando ' +
      FormatCents(Balance) + '.');
end;

end.
