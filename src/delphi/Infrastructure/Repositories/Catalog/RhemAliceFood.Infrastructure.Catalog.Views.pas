unit RhemAliceFood.Infrastructure.Catalog.Views;

// Consultas do resumo e do cardápio vigente e metadados das imagens. Sem commit.

interface

uses
  RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TCatalogViews = class(TScopedRepository, ICatalogViews)
  strict private
    procedure ApplySizes(const ACompanyId, AEstablishmentId, AChannel, AAt: string; var AItems: TArray<TMenuViewItem>);
  public
    function MenuView(const ACompanyId, AEstablishmentId, AChannel, AAt: string): TArray<TMenuViewItem>;
    function Summary(const ACompanyId: string): TCatalogSummary;
    function ProductState(const ACompanyId, AProductId: string): TReferenceState;
    function ListImages(const ACompanyId, AProductId: string): TArray<TProductImage>;
    function FindImage(const ACompanyId, AId: string; out AImage: TProductImage): Boolean;
    procedure InsertImage(const ACompanyId: string; const AImage: TProductImage);
    procedure DeleteImage(const ACompanyId, AId: string);
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param, RhemAliceFood.Application.Core.Errors;

function TCatalogViews.ProductState(const ACompanyId, AProductId: string): TReferenceState;
begin
  Result := StateOf('products', False, ACompanyId, '', AProductId);
end;

function TCatalogViews.MenuView(const ACompanyId, AEstablishmentId, AChannel,
  AAt: string): TArray<TMenuViewItem>;
var Q: TFDQuery; Count: Integer; Item: TMenuViewItem;
begin
  // Regra 3.3: um único preço ativo vigente por produto/filial/canal (garantido por
  // gatilho). Sem preço vigente o item aparece sem valor: não há preço padrão.
  // Disponibilidade: produto só some se houver registro ativo marcando indisponível.
  Q := NewQuery('SELECT m.id AS menu_id, m.name AS menu_name, p.id AS product_id, p.code, ' +
    'p.description, p.composition, c.name AS category_name, u.code AS unit_code, mi."POSITION", ' +
    'pr.amount_cents, (SELECT i.id FROM product_images i WHERE i.product_id=p.id AND ' +
    'i.company_id=p.company_id ORDER BY i."POSITION", i.created_at, i.id FETCH FIRST 1 ROW ONLY) AS image_id ' +
    'FROM menus m JOIN menu_items mi ON mi.menu_id=m.id AND mi.establishment_id=m.establishment_id ' +
    'JOIN products p ON p.id=mi.product_id AND p.company_id=m.company_id ' +
    'JOIN categories c ON c.id=p.category_id AND c.company_id=p.company_id ' +
    'JOIN units u ON u.id=p.unit_id AND u.company_id=p.company_id ' +
    'LEFT JOIN prices pr ON pr.establishment_id=m.establishment_id AND pr.product_id=p.id ' +
    'AND pr.channel=m.channel AND pr.size_id IS NULL AND pr.active=1 AND pr.valid_from<=:at AND ' +
    '(pr.valid_until IS NULL OR :at<pr.valid_until) ' +
    'WHERE m.establishment_id=:establishment AND m.company_id=:company AND m.channel=:channel ' +
    'AND m.active=1 AND mi.active=1 AND mi.available=1 AND p.active=1 AND c.active=1 ' +
    'AND NOT EXISTS(SELECT 1 FROM product_availability a WHERE a.establishment_id=m.establishment_id ' +
    'AND a.product_id=p.id AND a.active=1 AND a.available=0) ' +
    'ORDER BY m.name, m.id, mi."POSITION", p.description');
  try
    Q.ParamByName('at').AsString := AAt;
    Q.ParamByName('establishment').AsString := AEstablishmentId;
    Q.ParamByName('company').AsString := ACompanyId;
    Q.ParamByName('channel').AsString := AChannel;
    Q.Open; Count := 0; Result := nil;
    while not Q.Eof do
    begin
      Item.MenuId := Q.FieldByName('menu_id').AsString;
      Item.MenuName := Q.FieldByName('menu_name').AsString;
      Item.ProductId := Q.FieldByName('product_id').AsString;
      Item.Code := Q.FieldByName('code').AsString;
      Item.Description := Q.FieldByName('description').AsString;
      Item.Composition := Q.FieldByName('composition').AsString;
      Item.HasSizes := False;
      Item.Sizes := nil;
      Item.CategoryName := Q.FieldByName('category_name').AsString;
      Item.UnitCode := Q.FieldByName('unit_code').AsString;
      Item.Position := Q.FieldByName('position').AsInteger;
      Item.HasPrice := not Q.FieldByName('amount_cents').IsNull;
      Item.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Item.ImageId := Q.FieldByName('image_id').AsString;
      SetLength(Result, Count + 1); Result[Count] := Item; Inc(Count);
      Q.Next;
    end;
  finally Q.Free; end;
  ApplySizes(ACompanyId, AEstablishmentId, AChannel, AAt, Result);
end;

// Produto com tamanhos ativos: o preço vem dos tamanhos com preço vigente (filial/canal/período) e o
// preço único é ignorado. "A partir de" = menor preço entre os tamanhos que podem ser pedidos.
procedure TCatalogViews.ApplySizes(const ACompanyId, AEstablishmentId, AChannel, AAt: string;
  var AItems: TArray<TMenuViewItem>);
var
  Q: TFDQuery;
  I, J: Integer;
  Size: TMenuSize;
  ProductId: string;
begin
  if Length(AItems) = 0 then Exit;
  Q := NewQuery('SELECT s.product_id, s.id, s.name, s.code, s."POSITION", pr.amount_cents ' +
    'FROM product_sizes s LEFT JOIN prices pr ON pr.size_id=s.id AND pr.establishment_id=:establishment ' +
    'AND pr.channel=:channel AND pr.active=1 AND pr.valid_from<=:at AND (pr.valid_until IS NULL OR :at<pr.valid_until) ' +
    'WHERE s.company_id=:company AND s.active=1 ORDER BY s.product_id, s."POSITION", s.name');
  try
    Q.ParamByName('at').AsString := AAt;
    Q.ParamByName('establishment').AsString := AEstablishmentId;
    Q.ParamByName('company').AsString := ACompanyId;
    Q.ParamByName('channel').AsString := AChannel;
    Q.Open;
    while not Q.Eof do
    begin
      ProductId := Q.FieldByName('product_id').AsString;
      for I := 0 to High(AItems) do
        if AItems[I].ProductId = ProductId then
        begin
          AItems[I].HasSizes := True;
          if not Q.FieldByName('amount_cents').IsNull then
          begin
            Size.Id := Q.FieldByName('id').AsString;
            Size.Name := Q.FieldByName('name').AsString;
            Size.Code := Q.FieldByName('code').AsString;
            Size.Position := Q.FieldByName('position').AsInteger;
            Size.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
            J := Length(AItems[I].Sizes);
            SetLength(AItems[I].Sizes, J + 1);
            AItems[I].Sizes[J] := Size;
          end;
        end;
      Q.Next;
    end;
  finally Q.Free; end;
  for I := 0 to High(AItems) do
    if AItems[I].HasSizes then
    begin
      AItems[I].HasPrice := Length(AItems[I].Sizes) > 0;
      AItems[I].AmountCents := 0;
      for J := 0 to High(AItems[I].Sizes) do
        if (J = 0) or (AItems[I].Sizes[J].AmountCents < AItems[I].AmountCents) then
          AItems[I].AmountCents := AItems[I].Sizes[J].AmountCents;
    end;
end;

function TCatalogViews.Summary(const ACompanyId: string): TCatalogSummary;
var Q: TFDQuery; Count: Integer;
begin
  Q := NewQuery('SELECT (SELECT count(*) FROM categories WHERE company_id=:c) AS categories, ' +
    '(SELECT count(*) FROM units WHERE company_id=:c) AS units, ' +
    '(SELECT count(*) FROM products WHERE company_id=:c) AS products, ' +
    '(SELECT count(*) FROM products WHERE company_id=:c AND active=1) AS active_products FROM RDB$DATABASE');
  try
    Q.ParamByName('c').AsString := ACompanyId; Q.Open;
    Result.Categories := Q.FieldByName('categories').AsInteger;
    Result.Units := Q.FieldByName('units').AsInteger;
    Result.Products := Q.FieldByName('products').AsInteger;
    Result.ActiveProducts := Q.FieldByName('active_products').AsInteger;
  finally Q.Free; end;
  Q := NewQuery('SELECT c.name, count(p.id) AS total FROM categories c LEFT JOIN products p ' +
    'ON p.category_id=c.id AND p.company_id=c.company_id AND p.active=1 ' +
    'WHERE c.company_id=:c AND c.active=1 GROUP BY c.id, c.name, c."POSITION" ORDER BY c."POSITION", c.name');
  try
    Q.ParamByName('c').AsString := ACompanyId; Q.Open; Count := 0;
    Result.ProductsByCategory := nil;
    while not Q.Eof do
    begin
      SetLength(Result.ProductsByCategory, Count + 1);
      Result.ProductsByCategory[Count].CategoryName := Q.FieldByName('name').AsString;
      Result.ProductsByCategory[Count].Count := Q.FieldByName('total').AsInteger;
      Inc(Count); Q.Next;
    end;
  finally Q.Free; end;
end;

function ReadImage(const AQuery: TFDQuery): TProductImage;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.MediaType := AQuery.FieldByName('media_type').AsString;
  Result.Sha256 := AQuery.FieldByName('sha256').AsString;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.ByteSize := AQuery.FieldByName('byte_size').AsInteger;
  Result.Width := AQuery.FieldByName('width').AsInteger;
  Result.Height := AQuery.FieldByName('height').AsInteger;
  Result.Position := AQuery.FieldByName('position').AsInteger;
end;

const ImageColumns = 'id,product_id,media_type,sha256,created_at,byte_size,width,height,"POSITION"';

function TCatalogViews.ListImages(const ACompanyId, AProductId: string): TArray<TProductImage>;
var Q: TFDQuery; Count: Integer;
begin
  Q := NewQuery('SELECT ' + ImageColumns + ' FROM product_images WHERE company_id=:c AND product_id=:p ' +
    'ORDER BY "POSITION", created_at, id');
  try
    Q.ParamByName('c').AsString := ACompanyId; Q.ParamByName('p').AsString := AProductId;
    Q.Open; Count := 0; Result := nil;
    while not Q.Eof do
    begin
      SetLength(Result, Count + 1); Result[Count] := ReadImage(Q); Inc(Count); Q.Next;
    end;
  finally Q.Free; end;
end;

function TCatalogViews.FindImage(const ACompanyId, AId: string; out AImage: TProductImage): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + ImageColumns + ' FROM product_images WHERE company_id=:c AND id=:id');
  try
    Q.ParamByName('c').AsString := ACompanyId; Q.ParamByName('id').AsString := AId; Q.Open;
    Result := not Q.Eof;
    if Result then AImage := ReadImage(Q);
  finally Q.Free; end;
end;

procedure TCatalogViews.InsertImage(const ACompanyId: string; const AImage: TProductImage);
var Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO product_images(id,company_id,product_id,media_type,byte_size,width,height,sha256,"POSITION") ' +
    'VALUES (:id,:c,:p,:media,:size,:w,:h,:sha,:pos)');
  try
    Q.ParamByName('id').AsString := AImage.Id; Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('p').AsString := AImage.ProductId; Q.ParamByName('media').AsString := AImage.MediaType;
    Q.ParamByName('size').AsInteger := AImage.ByteSize; Q.ParamByName('w').AsInteger := AImage.Width;
    Q.ParamByName('h').AsInteger := AImage.Height; Q.ParamByName('sha').AsString := AImage.Sha256;
    Q.ParamByName('pos').AsInteger := AImage.Position;
    Execute(Q);
  finally Q.Free; end;
end;

procedure TCatalogViews.DeleteImage(const ACompanyId, AId: string);
var Q: TFDQuery;
begin
  Q := NewQuery('DELETE FROM product_images WHERE company_id=:c AND id=:id');
  try
    Q.ParamByName('c').AsString := ACompanyId; Q.ParamByName('id').AsString := AId;
    Execute(Q);
    if Q.RowsAffected <> 1 then raise ERecordNotFound.Create('not_found');
  finally Q.Free; end;
end;

end.
