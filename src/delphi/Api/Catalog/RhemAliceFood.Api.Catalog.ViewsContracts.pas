unit RhemAliceFood.Api.Catalog.ViewsContracts;

// Formato de transporte do resumo, do cardápio vigente e das imagens.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.Views;

function SummaryResponse(const ASummary: TCatalogSummary): TJSONObject;
function ImageResponse(const AImage: TProductImage): TJSONObject;
function MenuViewResponse(const AChannel, AAt: string; const AItems: TArray<TMenuViewItem>): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function SummaryResponse(const ASummary: TCatalogSummary): TJSONObject;
var
  Items: TJSONArray;
  Item: TJSONObject;
  Category: TCategoryCount;
begin
  Result := TJSONObject.Create;
  AddNumber(Result, 'categories', ASummary.Categories);
  AddNumber(Result, 'units', ASummary.Units);
  AddNumber(Result, 'products', ASummary.Products);
  AddNumber(Result, 'active_products', ASummary.ActiveProducts);
  Items := TJSONArray.Create;
  Result.AddPair('products_by_category', Items);
  for Category in ASummary.ProductsByCategory do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('category', Category.CategoryName);
    AddNumber(Item, 'count', Category.Count);
    Items.AddElement(Item);
  end;
end;

function ImageResponse(const AImage: TProductImage): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AImage.Id);
  Result.AddPair('product_id', AImage.ProductId);
  Result.AddPair('media_type', AImage.MediaType);
  AddNumber(Result, 'byte_size', AImage.ByteSize);
  AddNumber(Result, 'width', AImage.Width);
  AddNumber(Result, 'height', AImage.Height);
  Result.AddPair('sha256', AImage.Sha256);
  AddNumber(Result, 'position', AImage.Position);
  Result.AddPair('created_at', AImage.CreatedAt);
end;

function MenuViewResponse(const AChannel, AAt: string; const AItems: TArray<TMenuViewItem>): TJSONObject;
var
  Items: TJSONArray;
  Item: TJSONObject;
  Entry: TMenuViewItem;
begin
  Items := TJSONArray.Create;
  for Entry in AItems do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('menu_id', Entry.MenuId);
    Item.AddPair('menu_name', Entry.MenuName);
    Item.AddPair('product_id', Entry.ProductId);
    Item.AddPair('code', Entry.Code);
    Item.AddPair('description', Entry.Description);
    Item.AddPair('category', Entry.CategoryName);
    Item.AddPair('unit', Entry.UnitCode);
    AddNumber(Item, 'position', Entry.Position);
    if Entry.HasPrice then
      AddNumber(Item, 'amount_cents', Entry.AmountCents)
    else
      Item.AddPair('amount_cents', TJSONNull.Create);
    AddText(Item, 'image_id', Entry.ImageId);
    Items.AddElement(Item);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('channel', AChannel);
  Result.AddPair('at', AAt);
  Result.AddPair('currency', 'BRL');
  Result.AddPair('items', Items);
end;

end.
