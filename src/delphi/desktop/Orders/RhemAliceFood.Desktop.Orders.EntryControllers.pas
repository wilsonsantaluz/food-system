unit RhemAliceFood.Desktop.Orders.EntryControllers;

// Janelas que montam dados do pedido: novo pedido, lançamento de item, taxas e valor pago.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.Gateway;

type
  TNewOrderData = record
    Channel, TableId, CustomerId, AddressId, ZoneId, Note: string;
    FinishOnPayment: Boolean;
  end;

  TOptionChoice = record
    OptionId: string;
    Quantity: Integer;
  end;

  TPaymentEntryKind = (pekCash, pekCard, pekPix, pekOther);

  TPaymentEntry = record
    MethodId: string;
    AmountCents: Int64;
    Reference, Note: string;
  end;

  TPaymentInput = record
    Amount, Brand, Authorization, Nsu, Reference, Note: string;
  end;

  // Pesquisa de clientes e endereços para o novo pedido.
  TNewOrderController = class
  private
    FSearchTasks, FAddressTasks: ITaskRunner;
    FGateway: TFunc<IOrdersGateway>;
    FSelected: string;
  public
    OnStatus: TProc<string>;
    OnSearching: TProc;
    OnCustomers: TProc<TJSONArray>;
    OnSearchFailed: TProc<string>;
    // "id=texto"
    OnAddresses: TProc<TArray<string>>;
    constructor Create(const ASearchTasks, AAddressTasks: ITaskRunner; const AGateway: TFunc<IOrdersGateway>);
    destructor Destroy; override;
    procedure Search(const AText: string);
    procedure SelectCustomer(const AId, AName: string);
    property CustomerId: string read FSelected;
  end;

  TItemPickerController = class
  private
    FAddTasks, FOptionTasks: ITaskRunner;
    FGateway: TFunc<IOrdersGateway>;
    FOrderId, FProductId, FSizeId, FOptionsProduct: string;
    FLoadingOptions, FAdding: Boolean;
    FAdded: Integer;
    procedure LoadOptions;
  public
    OnStatus: TProc<string>;
    // Linhas das opções do produto (vazio = sem complementos).
    OnOptions: TProc<TJSONArray>;
    // Item lançado: a view zera quantidade e pesquisa.
    OnAdded: TProc;
    constructor Create(const AAddTasks, AOptionTasks: ITaskRunner; const AGateway: TFunc<IOrdersGateway>;
      const AOrderId: string);
    destructor Destroy; override;
    // ASizeId: tamanho da linha escolhida ('' quando o produto não tem tamanhos).
    procedure SelectProduct(const AProductId: string; const ASizeId: string = '');
    function OptionsReady: Boolean;
    // False quando a quantidade é inválida.
    function Add(const AQuantityText, AName: string; const AOptions: TArray<TOptionChoice>): Boolean;
    property Added: Integer read FAdded;
  end;

// Linhas do cardápio para o seletor: produto com tamanhos vira uma linha por tamanho
// ("Pizza · Grande", preço do tamanho, size_id); os demais seguem iguais. O chamador libera.
function ExpandMenuBySize(const AMenu: TJSONArray): TJSONArray;
// Corpo do POST .../orders.
function NewOrderBody(const AData: TNewOrderData): string;
// Nova quantidade da opção, limitada pela pergunta; ACapped quando bateu no máximo.
function OptionQuantity(const ACurrent, ADelta, ALimit: Integer; out ACapped: Boolean): Integer;
// Corpo do POST .../close; EFieldError nas chaves 'discount' ou 'reason'.
function CloseBody(const AShowServiceFee, AServiceFee: Boolean; const ADiscount, AReason: string): string;
// Valida o valor recebido e monta o pagamento; EFieldError ('amount' ou geral).
function PaymentEntryOf(const AKind: TPaymentEntryKind; const AMethod: TJSONObject; const ABalance: Int64;
  const AInput: TPaymentInput): TPaymentEntry;

implementation

uses
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

function ExpandMenuBySize(const AMenu: TJSONArray): TJSONArray;
var
  Value, SizeValue: TJSONValue;
  Row, Copy: TJSONObject;
  Sizes: TJSONArray;
  Size: TJSONObject;
  Name: string;

  procedure SetPair(const AObject: TJSONObject; const AName: string; const AValue: TJSONValue);
  begin
    AObject.RemovePair(AName).Free;
    AObject.AddPair(AName, AValue);
  end;

begin
  Result := TJSONArray.Create;
  if AMenu = nil then
    Exit;
  for Value in AMenu do
  begin
    Row := Value as TJSONObject;
    if not Row.TryGetValue<TJSONArray>('sizes', Sizes) or (Sizes.Count = 0) then
    begin
      Result.AddElement(Row.Clone as TJSONObject);
      Continue;
    end;
    Name := '';
    Row.TryGetValue<string>('description', Name);
    for SizeValue in Sizes do
    begin
      Size := SizeValue as TJSONObject;
      Copy := Row.Clone as TJSONObject;
      SetPair(Copy, 'description', TJSONString.Create(Name + ' · ' + Size.GetValue<string>('name')));
      SetPair(Copy, 'amount_cents', TJSONNumber.Create(Size.GetValue<Int64>('amount_cents')));
      SetPair(Copy, 'size_id', TJSONString.Create(Size.GetValue<string>('id')));
      Result.AddElement(Copy);
    end;
  end;
end;

function NewOrderBody(const AData: TNewOrderData): string;
var
  Check: TFieldCheck;
  Body: TJSONObject;

  procedure Optional(const AName, AValue: string);
  begin
    if AValue <> '' then
      Body.AddPair(AName, AValue);
  end;

begin
  Check := Default(TFieldCheck);
  if AData.Channel = 'salon' then
    Check.Require(AData.TableId, 'table', 'Escolha a mesa.');
  Check.Done;
  Body := TJSONObject.Create;
  try
    Body.AddPair('channel', AData.Channel);
    if AData.Channel = 'salon' then
      Body.AddPair('table_id', AData.TableId);
    Optional('customer_id', AData.CustomerId);
    if AData.Channel = 'delivery' then
    begin
      Optional('address_id', AData.AddressId);
      Optional('delivery_zone_id', AData.ZoneId);
    end;
    Optional('note', Trim(AData.Note));
    if AData.FinishOnPayment and ((AData.Channel = 'pickup') or (AData.Channel = 'delivery')) then
      Body.AddPair('finish_on_payment', TJSONBool.Create(True));
    Result := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

function OptionQuantity(const ACurrent, ADelta, ALimit: Integer; out ACapped: Boolean): Integer;
begin
  Result := ACurrent + ADelta;
  if Result < 0 then
    Result := 0;
  ACapped := (ALimit > 0) and (Result > ALimit);
  if ACapped then
    Result := ALimit;
end;

function CloseBody(const AShowServiceFee, AServiceFee: Boolean; const ADiscount, AReason: string): string;
var
  Check: TFieldCheck;
  Discount: Int64;
  Body: TJSONObject;
begin
  Check := Default(TFieldCheck);
  Discount := 0;
  if (Trim(ADiscount) <> '') and (not ParseCents(Trim(ADiscount), Discount) or (Discount < 0)) then
    Check.Fail('discount', 'Valor inválido.')
  else if (Discount > 0) and (Trim(AReason) = '') then
    Check.Fail('reason', 'Informe o motivo do desconto.');
  Check.Done;
  Body := TJSONObject.Create;
  try
    if AShowServiceFee then
      Body.AddPair('service_fee', TJSONBool.Create(AServiceFee));
    if Discount > 0 then
    begin
      Body.AddPair('discount_cents', TJSONNumber.Create(Discount));
      Body.AddPair('discount_reason', Trim(AReason));
    end;
    Result := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

function PaymentEntryOf(const AKind: TPaymentEntryKind; const AMethod: TJSONObject; const ABalance: Int64;
  const AInput: TPaymentInput): TPaymentEntry;
var
  Check: TFieldCheck;
  Amount: Int64;
  Reference: string;
begin
  Check := Default(TFieldCheck);
  if not ParseCents(Trim(AInput.Amount), Amount) or (Amount <= 0) then
    Check.Fail('amount', 'Informe o valor recebido.');
  Check.Done;
  if AMethod = nil then
    raise EFieldError.Create('Escolha a forma na lista.', []);
  if (Amount > ABalance) and not JsonBool(AMethod, 'allows_change') then
    Check.Fail('amount', 'Esta forma não dá troco: no máximo ' + FormatCents(ABalance) + '.');
  Check.Done;
  Reference := '';
  case AKind of
    pekCard:
      begin
        Reference := AInput.Brand;
        if Trim(AInput.Authorization) <> '' then
          Reference := Trim(Reference + ' AUT ' + Trim(AInput.Authorization));
        if Trim(AInput.Nsu) <> '' then
          Reference := Trim(Reference + ' NSU ' + Trim(AInput.Nsu));
      end;
    pekPix, pekOther:
      Reference := Trim(AInput.Reference);
  end;
  if JsonBool(AMethod, 'requires_reference') and (Reference = '') then
    raise EFieldError.Create('Esta forma exige a referência (autorização, NSU ou número do documento).', []);
  Result.MethodId := JsonText(AMethod, 'id');
  Result.AmountCents := Amount;
  Result.Reference := Reference;
  Result.Note := Trim(AInput.Note);
end;

{ TNewOrderController }

constructor TNewOrderController.Create(const ASearchTasks, AAddressTasks: ITaskRunner;
  const AGateway: TFunc<IOrdersGateway>);
begin
  inherited Create;
  FSearchTasks := ASearchTasks;
  FAddressTasks := AAddressTasks;
  FGateway := AGateway;
end;

destructor TNewOrderController.Destroy;
begin
  FSearchTasks := nil;
  FAddressTasks := nil;
  inherited;
end;

procedure TNewOrderController.Search(const AText: string);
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
      Data := Gateway.SearchCustomers(Text, 50);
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

procedure TNewOrderController.SelectCustomer(const AId, AName: string);
var
  Gateway: IOrdersGateway;
  Id: string;
  Data: TJSONObject;
begin
  FSelected := AId;
  OnAddresses([]);
  if AId = '' then
  begin
    OnStatus('');
    Exit;
  end;
  OnStatus('Cliente: ' + AName);
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := AId;
  Data := nil;
  FAddressTasks.Run(
    procedure
    begin
      Data := Gateway.CustomerAddresses(Id);
    end,
    procedure(AError: string)
    var
      Item: TJSONValue;
      Line: TJSONObject;
      Rows: TArray<string>;
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        if Id <> FSelected then
          Exit;
        Rows := [];
        for Item in Data.GetValue('data') as TJSONArray do
        begin
          Line := Item as TJSONObject;
          Rows := Rows + [JsonText(Line, 'id') + '=' + JsonText(Line, 'street') + ', ' + JsonText(Line, 'number') +
            ' - ' + JsonText(Line, 'district')];
        end;
        OnAddresses(Rows);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

{ TItemPickerController }

constructor TItemPickerController.Create(const AAddTasks, AOptionTasks: ITaskRunner;
  const AGateway: TFunc<IOrdersGateway>; const AOrderId: string);
begin
  inherited Create;
  FAddTasks := AAddTasks;
  FOptionTasks := AOptionTasks;
  FGateway := AGateway;
  FOrderId := AOrderId;
end;

destructor TItemPickerController.Destroy;
begin
  FAddTasks := nil;
  FOptionTasks := nil;
  inherited;
end;

function TItemPickerController.OptionsReady: Boolean;
begin
  Result := (FProductId <> '') and (FOptionsProduct = FProductId);
end;

procedure TItemPickerController.SelectProduct(const AProductId: string; const ASizeId: string);
var
  Empty: TJSONArray;
begin
  FProductId := AProductId;
  FSizeId := ASizeId;
  FOptionsProduct := '';
  Empty := TJSONArray.Create;
  try
    OnOptions(Empty);
  finally
    Empty.Free;
  end;
  LoadOptions;
end;

function OptionRows(const AGroups: TJSONArray): TJSONArray;
var
  GroupValue, OptionValue: TJSONValue;
  Group, Option, Row: TJSONObject;
begin
  Result := TJSONArray.Create;
  for GroupValue in AGroups do
  begin
    Group := GroupValue as TJSONObject;
    for OptionValue in Group.GetValue('options') as TJSONArray do
    begin
      Option := OptionValue as TJSONObject;
      Row := TJSONObject.Create;
      Result.AddElement(Row);
      Row.AddPair('id', JsonText(Option, 'id'));
      Row.AddPair('question', JsonText(Group, 'question'));
      Row.AddPair('limits', Format('%d a %d resposta(s); %d a %d un.', [
        JsonInt(Group, 'min_answers'), JsonInt(Group, 'max_answers'),
        JsonInt(Group, 'min_quantity'), JsonInt(Group, 'max_quantity')]));
      Row.AddPair('description', JsonText(Option, 'description'));
      if JsonText(Group, 'pricing') = 'average' then
        Row.AddPair('price_label', 'Média dos sabores')
      else if JsonInt(Option, 'additional_cents') = 0 then
        Row.AddPair('price_label', 'Incluso')
      else
        Row.AddPair('price_label', '+ ' + FormatCents(JsonInt(Option, 'additional_cents')));
      Row.AddPair('max_quantity', TJSONNumber.Create(JsonInt(Group, 'max_quantity')));
      Row.AddPair('quantity', TJSONNumber.Create(0));
    end;
  end;
end;

procedure TItemPickerController.LoadOptions;
var
  Gateway: IOrdersGateway;
  Product: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  // Ocupado: ao terminar, o produto atual é carregado.
  if (Gateway = nil) or (FProductId = '') or FLoadingOptions then
    Exit;
  Product := FProductId;
  Data := nil;
  FLoadingOptions := True;
  FOptionTasks.Run(
    procedure
    begin
      Data := Gateway.ItemOptions(Product);
    end,
    procedure(AError: string)
    var
      Rows: TJSONArray;
    begin
      try
        FLoadingOptions := False;
        if Product <> FProductId then
        begin
          LoadOptions;
          Exit;
        end;
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Rows := OptionRows(Data.GetValue('data') as TJSONArray);
        try
          OnOptions(Rows);
        finally
          Rows.Free;
        end;
        FOptionsProduct := Product;
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TItemPickerController.Add(const AQuantityText, AName: string;
  const AOptions: TArray<TOptionChoice>): Boolean;
var
  Gateway: IOrdersGateway;
  Quantity: Integer;
  Body: TJSONObject;
  Options: TJSONArray;
  Choice: TOptionChoice;
  Text, Name, OrderId: string;
begin
  Result := True;
  Gateway := FGateway();
  if (Gateway = nil) or FAdding then
    Exit;
  if FProductId = '' then
  begin
    OnStatus('Escolha o produto na lista.');
    Exit;
  end;
  if not OptionsReady then
  begin
    OnStatus('Carregando os complementos do produto...');
    Exit;
  end;
  if not TryStrToInt(Trim(AQuantityText), Quantity) or (Quantity < 1) then
    Exit(False);
  Body := TJSONObject.Create;
  try
    Options := TJSONArray.Create;
    Body.AddPair('options', Options);
    for Choice in AOptions do
      if Choice.Quantity > 0 then
        Options.AddElement(TJSONObject.Create.AddPair('option_id', Choice.OptionId)
          .AddPair('quantity', TJSONNumber.Create(Choice.Quantity)));
    Body.AddPair('product_id', FProductId);
    if FSizeId <> '' then
      Body.AddPair('size_id', FSizeId);
    Body.AddPair('quantity', TJSONNumber.Create(Quantity));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Name := AName;
  OrderId := FOrderId;
  FAdding := True;
  OnStatus('Lançando...');
  FAddTasks.Run(
    procedure
    begin
      Gateway.AddItem(OrderId, Text);
    end,
    procedure(AError: string)
    begin
      FAdding := False;
      if AError <> '' then
      begin
        OnStatus(AError);
        Exit;
      end;
      Inc(FAdded);
      OnStatus(Format('%d x %s lançado. %d item(ns) nesta janela.', [Quantity, Name, FAdded]));
      OnAdded();
    end);
end;

end.
