unit RhemAliceFood.Desktop.Catalog.MenusController;

// Cardápios, itens, preços com vigência e prévia: validação, indicadores e consultas.
// Datas são digitadas no horário local e enviadas em UTC; valores em centavos.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Catalog.MenusGateway;

type
  TMenuForm = record
    Name, Channel: string;
    Active: Boolean;
  end;

  TMenuItemForm = record
    MenuId, ProductId, Position: string;
    Available, Active: Boolean;
  end;

  TZoneForm = record
    Description, Fee, Minutes: string;
    Active: Boolean;
  end;

  TPriceForm = record
    ProductId, Channel, Amount: string;
    ValidFrom, ValidUntil: TDateTime;
    HasEnd, Active: Boolean;
  end;

  TMenuMetrics = record
    ActiveMenus, Items, Prices, Unpriced: Integer;
  end;

  TMenusController = class
  private
    FLookupTasks, FViewTasks: ITaskRunner;
    FGateway: TFunc<IMenusGateway>;
    FNames: TDictionary<string, string>;
  public
    OnStatus: TProc<string>;
    // menus e produtos para os combos, mais os indicadores.
    OnLookups: TProc<TJSONArray, TJSONArray, TMenuMetrics>;
    // Itens por cardápio já consultados; a view aplica com ApplyItemCounts.
    OnItems: TProc<TJSONArray>;
    OnPreviewLoading: TProc;
    OnPreview: TProc<TJSONArray>;
    OnPreviewFailed: TProc<string>;
    constructor Create(const ALookupTasks, AViewTasks: ITaskRunner; const AGateway: TFunc<IMenusGateway>);
    destructor Destroy; override;
    function MenuBody(const AForm: TMenuForm; const AIsNew: Boolean): TJSONObject;
    function ZoneBody(const AForm: TZoneForm; const AIsNew: Boolean): TJSONObject;
    function ItemBody(const AForm: TMenuItemForm; const AIsNew: Boolean): TJSONObject;
    function PriceBody(const AForm: TPriceForm; const AIsNew: Boolean): TJSONObject;
    procedure LoadLookups(const ANow: TDateTime);
    procedure LoadItemCounts;
    procedure ApplyItemCounts(const AMenus: TArray<TJSONObject>; const AItems: TJSONArray);
    procedure Preview(const AChannel: string; const AAt: TDateTime);
    function NameOf(const AId: string): string;
  end;

function ChannelCode(const AIndex: Integer): string;
function ChannelIndex(const ACode: string): Integer;
function ChannelCaption(const ACode: string): string;
function LocalToUtcIso(const ALocal: TDateTime): string;
function UtcIsoToLocal(const AText: string; const ADefault: TDateTime): TDateTime;

implementation

uses
  System.DateUtils, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

function ChannelCode(const AIndex: Integer): string;
begin
  if AIndex = 1 then Result := 'delivery' else Result := 'salon';
end;

function ChannelIndex(const ACode: string): Integer;
begin
  Result := Ord(ACode = 'delivery');
end;

function ChannelCaption(const ACode: string): string;
begin
  if ACode = 'delivery' then Result := 'Delivery' else Result := 'Salão';
end;

function LocalToUtcIso(const ALocal: TDateTime): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(RecodeMilliSecond(ALocal, 0)));
end;

function UtcIsoToLocal(const AText: string; const ADefault: TDateTime): TDateTime;
begin
  if not TryISO8601ToDate(AText, Result, False) then
    Result := ADefault;
end;

constructor TMenusController.Create(const ALookupTasks, AViewTasks: ITaskRunner;
  const AGateway: TFunc<IMenusGateway>);
begin
  inherited Create;
  FLookupTasks := ALookupTasks;
  FViewTasks := AViewTasks;
  FGateway := AGateway;
  FNames := TDictionary<string, string>.Create;
end;

destructor TMenusController.Destroy;
begin
  FLookupTasks := nil;
  FViewTasks := nil;
  FNames.Free;
  inherited;
end;

function TMenusController.MenuBody(const AForm: TMenuForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Name, 'name', 'Informe o nome do cardápio.');
  Check.Done;
  Result := TJSONObject.Create
    .AddPair('name', Trim(AForm.Name))
    .AddPair('channel', AForm.Channel)
    .AddPair('active', TJSONBool.Create(AForm.Active or AIsNew));
end;

function TMenusController.ItemBody(const AForm: TMenuItemForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
  Position: Integer;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.MenuId, 'menu', 'Selecione o cardápio.');
  Check.Require(AForm.ProductId, 'product', 'Selecione o produto.');
  Check.Done('Selecione o cardápio e o produto.');
  Position := PositionValue(AForm.Position);
  Result := TJSONObject.Create
    .AddPair('menu_id', AForm.MenuId)
    .AddPair('product_id', AForm.ProductId)
    .AddPair('position', TJSONNumber.Create(Position))
    .AddPair('available', TJSONBool.Create(AForm.Available))
    .AddPair('active', TJSONBool.Create(AForm.Active or AIsNew));
end;

function TMenusController.ZoneBody(const AForm: TZoneForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
  Cents: Int64;
  Minutes: Integer;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Description, 'description', 'Informe o nome da região.');
  if not ParseCents(AForm.Fee, Cents) or (Cents > 999999) then
    Check.Fail('fee', 'Use o formato 8,00 (até 9.999,99).');
  Check.Done('Revise o nome da região e a taxa (use 0 para entrega grátis).');
  Minutes := StrToIntDef(Trim(AForm.Minutes), 0);
  if (Minutes < 0) or (Minutes > 1440) then
    raise EFieldError.Create('O prazo deve ficar entre 0 e 1440 minutos.', []);
  Result := TJSONObject.Create
    .AddPair('description', Trim(AForm.Description))
    .AddPair('fee_cents', TJSONNumber.Create(Cents))
    .AddPair('estimated_minutes', TJSONNumber.Create(Minutes))
    .AddPair('active', TJSONBool.Create(AForm.Active or AIsNew));
end;

function TMenusController.PriceBody(const AForm: TPriceForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
  Cents: Int64;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.ProductId, 'product', 'Selecione o produto.');
  if not ParseCents(AForm.Amount, Cents) then
    Check.Fail('amount', 'Use o formato 12,50.');
  Check.Done('Revise produto e valor (formato 12,50, sem valores negativos).');
  if AForm.HasEnd and (AForm.ValidUntil <= AForm.ValidFrom) then
  begin
    Check.Fail('until', 'Deve ser posterior ao início.');
    Check.Done('O fim da vigência deve ser posterior ao início.');
  end;
  Result := TJSONObject.Create
    .AddPair('product_id', AForm.ProductId)
    .AddPair('channel', AForm.Channel)
    .AddPair('valid_from', LocalToUtcIso(AForm.ValidFrom))
    .AddPair('amount_cents', TJSONNumber.Create(Cents))
    .AddPair('active', TJSONBool.Create(AForm.Active or AIsNew));
  if AForm.HasEnd then
    Result.AddPair('valid_until', LocalToUtcIso(AForm.ValidUntil))
  else
    Result.AddPair('valid_until', TJSONNull.Create);
end;

function Unpriced(const APreview: TJSONObject): Integer;
var
  Item: TJSONValue;
begin
  Result := 0;
  for Item in APreview.GetValue('items') as TJSONArray do
    if not ((Item as TJSONObject).GetValue('amount_cents') is TJSONNumber) then
      Inc(Result);
end;

procedure TMenusController.LoadLookups(const ANow: TDateTime);
var
  Gateway: IMenusGateway;
  Data: TJSONObject;
  At: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  At := LocalToUtcIso(ANow);
  Data := nil;
  FLookupTasks.Run(
    procedure
    begin
      Data := Gateway.Lookups(At);
    end,
    procedure(AError: string)
    var
      Menus, Products: TJSONArray;
      Item: TJSONValue;
      Row: TJSONObject;
      Metrics: TMenuMetrics;

      function Part(const AName: string): TJSONObject;
      begin
        Result := Data.GetValue(AName) as TJSONObject;
      end;

    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Menus := Part('menus').GetValue('data') as TJSONArray;
        Products := Part('products').GetValue('data') as TJSONArray;
        // Indicadores reais da API: nada é estimado.
        Metrics := Default(TMenuMetrics);
        FNames.Clear;
        for Item in Menus do
        begin
          Row := Item as TJSONObject;
          FNames.AddOrSetValue(JsonText(Row, 'id'), JsonText(Row, 'name'));
          if JsonBool(Row, 'active') then
            Inc(Metrics.ActiveMenus);
        end;
        for Item in Products do
        begin
          Row := Item as TJSONObject;
          FNames.AddOrSetValue(JsonText(Row, 'id'),
            JsonText(Row, 'description') + ' (' + JsonText(Row, 'code') + ')');
        end;
        Metrics.Items := JsonInt(Part('items').GetValue('meta') as TJSONObject, 'total');
        Metrics.Prices := JsonInt(Part('prices').GetValue('meta') as TJSONObject, 'total');
        Metrics.Unpriced := Unpriced(Part('salon')) + Unpriced(Part('delivery'));
        OnLookups(Menus, Products, Metrics);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TMenusController.LoadItemCounts;
var
  Gateway: IMenusGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FViewTasks.Run(
    procedure
    begin
      Data := Gateway.Items;
    end,
    procedure(AError: string)
    begin
      try
        if AError = '' then
          OnItems(Data.GetValue('data') as TJSONArray);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TMenusController.ApplyItemCounts(const AMenus: TArray<TJSONObject>; const AItems: TJSONArray);
var
  Row: TJSONObject;
  Item: TJSONValue;
  Count: Integer;
begin
  for Row in AMenus do
  begin
    Count := 0;
    for Item in AItems do
      if JsonText(Item as TJSONObject, 'menu_id') = JsonText(Row, 'id') then
        Inc(Count);
    Row.RemovePair('item_count').Free;
    Row.AddPair('item_count', TJSONNumber.Create(Count));
  end;
end;

procedure TMenusController.Preview(const AChannel: string; const AAt: TDateTime);
var
  Gateway: IMenusGateway;
  Data: TJSONObject;
  Channel, At: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
  begin
    OnPreview(nil);
    OnStatus('Entre e selecione o estabelecimento para consultar o cardápio.');
    Exit;
  end;
  Channel := AChannel;
  At := LocalToUtcIso(AAt);
  Data := nil;
  OnPreviewLoading();
  FViewTasks.Run(
    procedure
    begin
      Data := Gateway.Preview(Channel, At);
    end,
    procedure(AError: string)
    var
      Items: TJSONArray;
    begin
      try
        if AError <> '' then
        begin
          OnPreviewFailed(AError);
          OnStatus(AError);
          Exit;
        end;
        Items := Data.GetValue('items') as TJSONArray;
        OnPreview(Items);
        OnStatus(Format('%d item(ns) no cardápio; %d com preço vigente. Itens sem preço não recebem valor padrão.',
          [Items.Count, Items.Count - Unpriced(Data)]));
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TMenusController.NameOf(const AId: string): string;
begin
  if not FNames.TryGetValue(AId, Result) then
    Result := '';
end;

end.
