unit RhemAliceFood.Infrastructure.Migrations.ConsumerImport;

// Importação do cardápio do Consumer (RAL Tecnologia, Firebird 4) para uma empresa existente
// (docs/proposals/consumer-import-and-reference.md). Usada por "AdminTool import-consumer".
// - O arquivo de origem é COPIADO para uma pasta temporária e só a cópia é aberta (o banco do
//   Consumer, inclusive em uso, nunca é aberto nem alterado).
// - O catálogo da empresa de destino é SUBSTITUÍDO (categorias, unidades, produtos, dados fiscais,
//   imagens, preços, cardápios e disponibilidade), numa única transação.
// - Mapeamento: etiqueta tipo P → categoria; produto tipo 1 → produto; produto tipo 5 (por
//   tamanho) → um produto por tamanho; preço de venda → centavos nos canais salão e delivery
//   (iguais, decisão C5) de cada filial; um cardápio por canal e filial; NCM/CFOP/CST/origem/
//   CEST/PIS/COFINS/isenção de taxa → product_fiscal. Complementos, combos, insumos, ficha
//   técnica e montagem guiada não têm equivalente ainda e são contados como ignorados.

interface

uses
  RhemAliceFood.Infrastructure.Context.Database;

type
  TConsumerImportSummary = record
    Categories, Units, Products, FiscalRecords, Prices, Menus, Skipped, RemovedImages: Integer;
  end;

  TConsumerImporter = class
  public
    class function Import(const ASourcePath, ACompanyId: string; const ATarget: TDatabaseConfig): TConsumerImportSummary; static;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.DateUtils, System.Generics.Collections, System.Variants, Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Param;

type
  TImportedProduct = record
    Id, Code, Description, CategoryId, UnitId: string;
    PriceCents: Int64;
    HasPrice: Boolean;
    CategoryOrder, ProductOrder: Integer;
  end;

function NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

function OnlyDigits(const AText: string): string;
var
  C: Char;
begin
  Result := '';
  for C in Trim(AText) do
    if CharInSet(C, ['0'..'9']) then
      Result := Result + C;
end;

function Clip(const AText: string; const AMax: Integer): string;
begin
  Result := Copy(Trim(AText), 1, AMax);
end;

function NullIfEmpty(const AText: string): Variant;
begin
  if AText = '' then
    Result := Null
  else
    Result := AText;
end;

class function TConsumerImporter.Import(const ASourcePath, ACompanyId: string;
  const ATarget: TDatabaseConfig): TConsumerImportSummary;
var
  Copy_, TempDir, CompanyId, Now_, ImagesDir, Id, Code, BaseCode, Sigla, Description: string;
  Source: TFDConnection;
  Target: TDbUnitOfWork;
  Q, Sizes, Fiscal: TFDQuery;
  Categories, Units: TDictionary<Integer, string>;
  UnitCodes, ProductCodes: TDictionary<string, string>;
  CategoryOrder: TDictionary<Integer, Integer>;
  Products: TList<TImportedProduct>;
  Establishments, RemovedImages: TArray<string>;
  Product: TImportedProduct;
  Establishment, Channel, MenuId: string;
  Position, Suffix: Integer;
  ExemptFee: Boolean;
  Ncm, Cfop, Cst, Pis, Cofins, Cest, Origin: string;

  procedure Exec(const ASql: string; const AParams: array of Variant);
  begin
    Target.Connection.ExecSQL(ASql, AParams);
  end;

  function UniqueCode(const ACode: string): string;
  begin
    Result := Clip(ACode, 30);
    Suffix := 1;
    while ProductCodes.ContainsKey(LowerCase(Result)) do
    begin
      Inc(Suffix);
      Result := Clip(ACode, 26) + '-' + IntToStr(Suffix);
    end;
    ProductCodes.Add(LowerCase(Result), Result);
  end;

  function UnitFor(const AConsumerUnit: Integer): string;
  begin
    if not Units.TryGetValue(AConsumerUnit, Result) then
      Result := Units[-1];
  end;

  procedure AddFiscal(const AProductId: string; const AFields: TFDQuery);
  begin
    Ncm := OnlyDigits(AFields.FieldByName('ncm').AsString);
    Cfop := OnlyDigits(AFields.FieldByName('cfop').AsString);
    Cst := OnlyDigits(AFields.FieldByName('situacaotributaria').AsString);
    Origin := OnlyDigits(AFields.FieldByName('origemmercadoria').AsString);
    if (Length(Ncm) <> 8) or (Length(Cfop) <> 4) or (Length(Cst) < 2) or (Length(Cst) > 3) or
      (Length(Origin) <> 1) then
      Exit; // dados fiscais incompletos: o produto entra sem eles
    Pis := OnlyDigits(AFields.FieldByName('situacaotributariapis').AsString);
    Cofins := OnlyDigits(AFields.FieldByName('situacaotributariacofins').AsString);
    Cest := OnlyDigits(AFields.FieldByName('cest').AsString);
    if Length(Pis) <> 2 then Pis := '';
    if Length(Cofins) <> 2 then Cofins := '';
    if Length(Cest) <> 7 then Cest := '';
    ExemptFee := SameText(AFields.FieldByName('isentotaxaservico').AsString, 'S');
    Fiscal.ParamByName('id').Value := NewId;
    Fiscal.ParamByName('c').Value := CompanyId;
    Fiscal.ParamByName('p').Value := AProductId;
    Fiscal.ParamByName('ncm').Value := Ncm;
    Fiscal.ParamByName('cest').Value := NullIfEmpty(Cest);
    Fiscal.ParamByName('cfop').Value := Cfop;
    Fiscal.ParamByName('origin').Value := Origin;
    Fiscal.ParamByName('cst').Value := Cst;
    Fiscal.ParamByName('pis').Value := NullIfEmpty(Pis);
    Fiscal.ParamByName('cofins').Value := NullIfEmpty(Cofins);
    Fiscal.ParamByName('fee').Value := Ord(ExemptFee);
    Fiscal.ExecSQL;
    Inc(Result.FiscalRecords);
  end;

  procedure AddProduct(const ACode, ADescription, ACategoryId, AUnitId: string; const APrice: Variant;
    const ACategoryOrder, AProductOrder: Integer; const AFields: TFDQuery);
  begin
    Product := Default(TImportedProduct);
    Product.Id := NewId;
    Product.Code := UniqueCode(ACode);
    Product.Description := Clip(ADescription, 160);
    Product.CategoryId := ACategoryId;
    Product.UnitId := AUnitId;
    Product.HasPrice := not VarIsNull(APrice) and (Currency(APrice) > 0);
    if Product.HasPrice then
      Product.PriceCents := Round(Currency(APrice) * 100);
    Product.CategoryOrder := ACategoryOrder;
    Product.ProductOrder := AProductOrder;
    Exec('INSERT INTO products(id, company_id, code, description, category_id, unit_id) VALUES (:id, :c, :code, ' +
      ':d, :cat, :un)', [Product.Id, CompanyId, Product.Code, Product.Description, Product.CategoryId,
      Product.UnitId]);
    AddFiscal(Product.Id, AFields);
    Products.Add(Product);
    Inc(Result.Products);
  end;

begin
  Result := Default(TConsumerImportSummary);
  if not TFile.Exists(ASourcePath) then
    raise EFileNotFoundException.Create('consumer_source_not_found');
  CompanyId := LowerCase(ACompanyId);
  TempDir := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.ConsumerImport.' + NewId);
  TDirectory.CreateDirectory(TempDir);
  Copy_ := TPath.Combine(TempDir, 'consumer.fdb');
  TFile.Copy(ASourcePath, Copy_);
  Source := nil;
  Target := nil;
  Q := nil;
  Sizes := nil;
  Fiscal := nil;
  Categories := TDictionary<Integer, string>.Create;
  CategoryOrder := TDictionary<Integer, Integer>.Create;
  Units := TDictionary<Integer, string>.Create;
  UnitCodes := TDictionary<string, string>.Create;
  ProductCodes := TDictionary<string, string>.Create;
  Products := TList<TImportedProduct>.Create;
  try
    Target := TDbUnitOfWork.Create(ATarget);
    Source := TFDConnection.Create(nil);
    Source.LoginPrompt := False;
    Source.DriverName := 'FB';
    FirebirdParams(TDatabaseConfig.ForDataDirectory(TempDir), Source.Params);
    Source.Params.Values['Database'] := Copy_;
    Source.Params.Values['OpenMode'] := 'Open';
    Source.Connected := True;
    Q := TFDQuery.Create(nil);
    Q.Connection := Source;
    Sizes := TFDQuery.Create(nil);
    Sizes.Connection := Source;

    Target.BeginTransaction;
    Fiscal := TFDQuery.Create(nil);
    Fiscal.Connection := Target.Connection;
    Fiscal.SQL.Text := 'INSERT INTO product_fiscal(id, company_id, product_id, ncm, cest, cfop, origin, icms_cst, ' +
      'pis_cst, cofins_cst, service_fee_exempt) VALUES (:id, :c, :p, :ncm, :cest, :cfop, :origin, :cst, :pis, ' +
      ':cofins, :fee)';
    Fiscal.Prepare;
    if Integer(Target.Connection.ExecSQLScalar('SELECT COUNT(*) FROM companies WHERE id = :id', [CompanyId])) = 0 then
      raise EInvalidOpException.Create('company_not_found');
    Q.Connection := Target.Connection;
    Q.Open('SELECT id FROM establishments WHERE company_id = :c AND active = 1 ORDER BY name', [CompanyId]);
    while not Q.Eof do
    begin
      Establishments := Establishments + [Q.Fields[0].AsString];
      Q.Next;
    end;
    Q.Close;
    Q.Open('SELECT id FROM product_images WHERE company_id = :c', [CompanyId]);
    while not Q.Eof do
    begin
      RemovedImages := RemovedImages + [Q.Fields[0].AsString];
      Q.Next;
    end;
    Q.Close;
    Q.Connection := Source;

    // Substitui o catálogo atual da empresa (ordem das chaves estrangeiras).
    Exec('DELETE FROM menu_items WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM prices WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM product_availability WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM menus WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM product_images WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM product_fiscal WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM products WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM categories WHERE company_id = :c', [CompanyId]);
    Exec('DELETE FROM units WHERE company_id = :c', [CompanyId]);

    // Unidades (sigla do Consumer em maiúsculas) e uma unidade padrão "UN".
    Q.Open('SELECT codigo, sigla, descricao FROM unidadecomercializacao');
    while not Q.Eof do
    begin
      Sigla := UpperCase(Clip(Q.FieldByName('sigla').AsString, 10));
      if (Sigla <> '') and not UnitCodes.TryGetValue(Sigla, Id) then
      begin
        Id := NewId;
        Exec('INSERT INTO units(id, company_id, code, description) VALUES (:id, :c, :code, :d)',
          [Id, CompanyId, Sigla, Clip(Q.FieldByName('descricao').AsString, 60)]);
        UnitCodes.Add(Sigla, Id);
        Inc(Result.Units);
      end;
      if Sigla <> '' then
        Units.AddOrSetValue(Q.FieldByName('codigo').AsInteger, UnitCodes[Sigla]);
      Q.Next;
    end;
    Q.Close;
    if not UnitCodes.TryGetValue('UN', Id) then
    begin
      Id := NewId;
      Exec('INSERT INTO units(id, company_id, code, description) VALUES (:id, :c, ''UN'', ''Unidade'')', [Id, CompanyId]);
      Inc(Result.Units);
    end;
    Units.AddOrSetValue(-1, Id);

    // Categorias: etiquetas de cardápio (tipo P) ativas.
    Q.Open('SELECT codigo, descricao, ordem FROM etiquetas WHERE tipo = ''P'' AND datadelete IS NULL ORDER BY ordem, codigo');
    while not Q.Eof do
    begin
      Id := NewId;
      Exec('INSERT INTO categories(id, company_id, name, "POSITION") VALUES (:id, :c, :n, :p)',
        [Id, CompanyId, Clip(Q.FieldByName('descricao').AsString, 80),
         Q.FieldByName('ordem').AsInteger mod 10000]);
      Categories.Add(Q.FieldByName('codigo').AsInteger, Id);
      CategoryOrder.Add(Q.FieldByName('codigo').AsInteger, Result.Categories);
      Inc(Result.Categories);
      Q.Next;
    end;
    Q.Close;

    // Produtos ativos das categorias de cardápio.
    Q.Open('SELECT p.codigo, p.codigoprodutotipo, p.codigoetiqueta, p.nome, p.codigopersonalizado, p.ordem, ' +
      'p.codigounidadecomercial, p.ncm, p.cfop, p.situacaotributaria, p.origemmercadoria, p.situacaotributariapis, ' +
      'p.situacaotributariacofins, p.cest, p.isentotaxaservico, ' +
      '(SELECT FIRST 1 d.precovenda FROM produtodetalhe d WHERE d.codigoproduto = p.codigo AND d.datadelete IS NULL ' +
      'AND d.precovenda > 0 ORDER BY d.codigo) AS preco ' +
      'FROM produtos p WHERE p.descontinuado = ''N'' ORDER BY p.codigoetiqueta, p.ordem, p.codigo');
    while not Q.Eof do
    begin
      if not Categories.ContainsKey(Q.FieldByName('codigoetiqueta').AsInteger) or
        not (Q.FieldByName('codigoprodutotipo').AsInteger in [1, 5]) then
      begin
        Inc(Result.Skipped);
        Q.Next;
        Continue;
      end;
      BaseCode := Trim(Q.FieldByName('codigopersonalizado').AsString);
      if (BaseCode = '') or (BaseCode = '0') then
        BaseCode := Q.FieldByName('codigo').AsString;
      BaseCode := StringReplace(StringReplace(BaseCode, ' ', '', [rfReplaceAll]), '/', '-', [rfReplaceAll]);
      if Q.FieldByName('codigoprodutotipo').AsInteger = 1 then
        AddProduct(BaseCode, Q.FieldByName('nome').AsString, Categories[Q.FieldByName('codigoetiqueta').AsInteger],
          UnitFor(Q.FieldByName('codigounidadecomercial').AsInteger), Q.FieldByName('preco').Value,
          CategoryOrder[Q.FieldByName('codigoetiqueta').AsInteger], Q.FieldByName('ordem').AsInteger, Q)
      else
      begin
        // Produto por tamanho (pizza): um produto por tamanho, com o preço daquele tamanho.
        Sizes.Open('SELECT t.descricao, t.sigla, d.precovenda FROM produtodetalhe d JOIN produtotamanho t ' +
          'ON t.codigo = d.codigoprodutotamanho WHERE d.codigoproduto = :p AND d.datadelete IS NULL ' +
          'AND t.datadelete IS NULL ORDER BY d.precovenda, t.codigo', [Q.FieldByName('codigo').AsInteger]);
        while not Sizes.Eof do
        begin
          Description := Trim(Q.FieldByName('nome').AsString) + ' (' + Trim(Sizes.FieldByName('descricao').AsString) + ')';
          Code := BaseCode + '-' + UpperCase(Clip(Sizes.FieldByName('sigla').AsString, 3));
          AddProduct(Code, Description, Categories[Q.FieldByName('codigoetiqueta').AsInteger],
            UnitFor(Q.FieldByName('codigounidadecomercial').AsInteger), Sizes.FieldByName('precovenda').Value,
            CategoryOrder[Q.FieldByName('codigoetiqueta').AsInteger], Q.FieldByName('ordem').AsInteger, Q);
          Sizes.Next;
        end;
        Sizes.Close;
      end;
      Q.Next;
    end;
    Q.Close;

    // Preços e cardápios por filial: salão e delivery com o mesmo preço (decisão C5).
    Now_ := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now));
    for Establishment in Establishments do
      for Channel in TArray<string>.Create('salon', 'delivery') do
      begin
        MenuId := NewId;
        if Channel = 'salon' then
          Description := 'Cardápio Salão'
        else
          Description := 'Cardápio Delivery';
        Exec('INSERT INTO menus(id, company_id, establishment_id, name, channel) VALUES (:id, :c, :e, :n, :ch)',
          [MenuId, CompanyId, Establishment, Description, Channel]);
        Inc(Result.Menus);
        Position := 0;
        for Product in Products do
        begin
          Exec('INSERT INTO menu_items(id, company_id, establishment_id, menu_id, product_id, "POSITION") ' +
            'VALUES (:id, :c, :e, :m, :p, :pos)', [NewId, CompanyId, Establishment, MenuId, Product.Id,
            Position mod 10000]);
          Inc(Position);
          if Product.HasPrice then
          begin
            Exec('INSERT INTO prices(id, company_id, establishment_id, product_id, channel, valid_from, amount_cents) ' +
              'VALUES (:id, :c, :e, :p, :ch, :f, :a)', [NewId, CompanyId, Establishment, Product.Id, Channel, Now_,
              Product.PriceCents]);
            Inc(Result.Prices);
          end;
        end;
      end;

    Exec('INSERT INTO audit_events(company_id, action, outcome, request_id, origin, occurred_at, resource_id) ' +
      'VALUES (:c, ''catalog.import_consumer'', ''success'', :r, ''admin-tool'', :t, :res)',
      [CompanyId, NewId, DateTimeToUnix(TTimeZone.Local.ToUniversalTime(Now), True),
       Format('products=%d categories=%d', [Result.Products, Result.Categories])]);
    Target.Commit;
  finally
    Fiscal.Free;
    Sizes.Free;
    Q.Free;
    Source.Free;
    Target.Free;
    Products.Free;
    ProductCodes.Free;
    UnitCodes.Free;
    Units.Free;
    CategoryOrder.Free;
    Categories.Free;
    try
      TDirectory.Delete(TempDir, True);
    except
      // A cópia temporária é descartável; uma falha aqui não invalida a importação.
    end;
  end;
  // Imagens das linhas removidas: arquivos em <DataDir>\images (após o commit).
  ImagesDir := TPath.Combine(ExtractFileDir(ATarget.DatabasePath), 'images');
  for Id in RemovedImages do
    if TFile.Exists(TPath.Combine(ImagesDir, Id + '.bin')) then
    begin
      TFile.Delete(TPath.Combine(ImagesDir, Id + '.bin'));
      Inc(Result.RemovedImages);
    end;
end;

end.
