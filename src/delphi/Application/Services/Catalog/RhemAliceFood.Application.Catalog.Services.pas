unit RhemAliceFood.Application.Catalog.Services;

// Serviços do catálogo. Cadastros da empresa: consulta com catalog.read (quem está vinculado a
// uma filial alcança) e gravação com catalog.write. Cadastros da filial: cardápios (menus.*),
// preços (prices.*) e disponibilidade (availability.*). TCatalogService reúne as leituras
// (resumo, cardápio vigente) e as imagens de produto.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.RecordService, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.Entities, RhemAliceFood.Domain.Catalog.Views;

type
  TCategoryService = class(TRecordService<TCategoryData, TCategory>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TCategory>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TUnitOfMeasureService = class(TRecordService<TUnitOfMeasureData, TUnitOfMeasure>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TUnitOfMeasure>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TProductService = class(TRecordService<TProductData, TProduct>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProduct>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TMenuService = class(TRecordService<TMenuData, TMenu>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TMenu>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TMenuEntryService = class(TRecordService<TMenuEntryData, TMenuEntry>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TMenuEntry>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TOptionGroupService = class(TRecordService<TOptionGroupData, TOptionGroup>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TOptionGroup>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TOptionGroupItemService = class(TRecordService<TOptionGroupItemData, TOptionGroupItem>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TOptionGroupItem>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TPriceService = class(TRecordService<TPriceData, TPrice>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TPrice>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TProductAvailabilityService = class(TRecordService<TProductAvailabilityData, TProductAvailability>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProductAvailability>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TProductFiscalService = class(TRecordService<TProductFiscalData, TProductFiscal>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProductFiscal>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TProductSizeService = class(TRecordService<TProductSizeData, TProductSize>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProductSize>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TProductOptionGroupService = class(TRecordService<TProductOptionGroupData, TProductOptionGroup>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProductOptionGroup>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TTaxProfileService = class(TRecordService<TTaxProfileData, TTaxProfile>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TTaxProfile>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  // Leituras do catálogo e imagens de produto (arquivos fora do banco).
  TCatalogService = class(TScopedService)
  strict private
    FViews: ICatalogViews;
    FImages: IImageStore;
    // ERecordNotFound quando o produto não existe na empresa; devolve o ID normalizado.
    function RequireProduct(const ACompanyId, AProductId: string; out AActive: Boolean): string;
    procedure RequireImages;
  public
    constructor Create(const AWork: IUnitOfWork; const AViews: ICatalogViews; const AImages: IImageStore;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function Summary(const ACaller: TCaller; const ACompanyId: string): TCatalogSummary;
    // Itens vigentes no instante (UTC normalizado) para o canal salon|delivery.
    function MenuView(const ACaller: TCaller; const AEstablishmentId, AChannel, AAt: string): TArray<TMenuViewItem>;
    function ListImages(const ACaller: TCaller; const ACompanyId, AProductId: string): TArray<TProductImage>;
    // Produto ativo, até MaxImagesPerProduct imagens; o arquivo é gravado antes do registro e
    // removido em qualquer falha.
    function AddImage(const ACaller: TCaller; const ACompanyId, AProductId, AMediaType: string;
      const ABytes: TBytes): TProductImage;
    function ImageContent(const ACaller: TCaller; const ACompanyId, AId: string; out AImage: TProductImage): TBytes;
    // O arquivo é apagado depois do commit; falha ali deixa só um arquivo órfão.
    procedure DeleteImage(const ACaller: TCaller; const ACompanyId, AId: string);
  end;

implementation

uses
  System.Hash, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Catalog.ImageRules;

function CompanyPolicy(const AAudit: string; const ASortFields: TArray<string>): TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := 'catalog.read';
  Result.WritePermission := 'catalog.write';
  Result.Audit := AAudit;
  Result.BranchRead := True;
  Result.SortFields := ASortFields;
end;

function BranchPolicy(const APermission, AAudit: string; const ASortFields: TArray<string>): TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := APermission + '.read';
  Result.WritePermission := APermission + '.write';
  Result.Audit := AAudit;
  Result.BranchRead := True;
  Result.ByEstablishment := True;
  Result.SortFields := ASortFields;
end;

constructor TCategoryService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TCategory>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('categories', ['name', 'position']), ADirectory, AAuthorizer,
    ASessions);
end;

constructor TUnitOfMeasureService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TUnitOfMeasure>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('units', ['code', 'description']), ADirectory, AAuthorizer,
    ASessions);
end;

constructor TProductService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProduct>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('products', ['code', 'description', 'category_id', 'unit_id',
    'requires_preparation']), ADirectory, AAuthorizer, ASessions);
end;

constructor TMenuService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TMenu>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, BranchPolicy('menus', 'menus', ['name', 'channel']), ADirectory, AAuthorizer,
    ASessions);
end;

constructor TMenuEntryService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TMenuEntry>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, BranchPolicy('menus', 'menu-items', ['menu_id', 'product_id', 'position',
    'available']), ADirectory, AAuthorizer, ASessions);
end;

constructor TOptionGroupService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TOptionGroup>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('option-groups', ['question', 'min_answers', 'max_answers',
    'min_quantity', 'max_quantity', 'pricing']), ADirectory, AAuthorizer, ASessions);
end;

constructor TOptionGroupItemService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TOptionGroupItem>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('option-group-items', ['option_group_id', 'product_id',
    'description', 'additional_cents', 'included', 'position']), ADirectory, AAuthorizer, ASessions);
end;

constructor TPriceService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TPrice>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, BranchPolicy('prices', 'prices', ['product_id', 'channel', 'valid_from',
    'valid_until', 'amount_cents']), ADirectory, AAuthorizer, ASessions);
end;

constructor TProductAvailabilityService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TProductAvailability>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, BranchPolicy('availability', 'product-availability', ['product_id',
    'available']), ADirectory, AAuthorizer, ASessions);
end;

constructor TProductFiscalService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProductFiscal>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('product-fiscal', ['product_id', 'tax_profile_id', 'ncm', 'cest',
    'cfop', 'origin', 'icms_cst', 'pis_cst', 'cofins_cst', 'ibs_cbs_cst', 'ibs_cbs_class', 'service_fee_exempt']),
    ADirectory, AAuthorizer, ASessions);
end;

constructor TProductSizeService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProductSize>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('product-sizes', ['product_id', 'name', 'position']),
    ADirectory, AAuthorizer, ASessions);
end;

constructor TProductOptionGroupService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TProductOptionGroup>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('product-option-groups', ['product_id', 'option_group_id',
    'position']), ADirectory, AAuthorizer, ASessions);
end;

constructor TTaxProfileService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TTaxProfile>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CompanyPolicy('tax-profiles', ['name', 'ncm', 'cest', 'cfop', 'origin',
    'icms_cst', 'icms_rate_bps', 'pis_cst', 'pis_rate_bps', 'cofins_cst', 'cofins_rate_bps', 'ibs_cbs_cst',
    'ibs_cbs_class', 'is_default']), ADirectory, AAuthorizer, ASessions);
end;

{ TCatalogService }

constructor TCatalogService.Create(const AWork: IUnitOfWork; const AViews: ICatalogViews; const AImages: IImageStore;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FViews := AViews;
  FImages := AImages;
end;

destructor TCatalogService.Destroy;
begin
  // Repositório solto antes do contexto de persistência (destrutor da base).
  FViews := nil;
  FImages := nil;
  inherited;
end;

procedure TCatalogService.RequireImages;
begin
  if FImages = nil then
    raise EInvalidOpException.Create('image_store_unavailable');
end;

function TCatalogService.RequireProduct(const ACompanyId, AProductId: string; out AActive: Boolean): string;
var
  State: TReferenceState;
begin
  Result := RecordId(AProductId);
  State := FViews.ProductState(ACompanyId, Result);
  if State = rfMissing then
    raise ERecordNotFound.Create('not_found');
  AActive := State = rfActive;
end;

function TCatalogService.Summary(const ACaller: TCaller; const ACompanyId: string): TCatalogSummary;
var
  Found: TCatalogSummary;
begin
  RunCompany(ACaller, ACompanyId, 'catalog.read', True,
    procedure(AContext: TAccessContext)
    begin
      Found := FViews.Summary(AContext.Scope.CompanyId);
    end);
  Result := Found;
end;

function TCatalogService.MenuView(const ACaller: TCaller; const AEstablishmentId, AChannel,
  AAt: string): TArray<TMenuViewItem>;
var
  At: string;
  Found: TArray<TMenuViewItem>;
begin
  if (AChannel <> 'salon') and (AChannel <> 'delivery') then
    raise EDomainValidation.Create('invalid_field:channel');
  At := TResourceValidator.NormalizeInstant(AAt);
  RunEstablishment(ACaller, AEstablishmentId, 'menus.read', False,
    procedure(AContext: TAccessContext)
    begin
      Found := FViews.MenuView(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, AChannel, At);
    end);
  Result := Found;
end;

function TCatalogService.ListImages(const ACaller: TCaller; const ACompanyId,
  AProductId: string): TArray<TProductImage>;
var
  Found: TArray<TProductImage>;
begin
  RunCompany(ACaller, ACompanyId, 'catalog.read', True,
    procedure(AContext: TAccessContext)
    var
      Active: Boolean;
    begin
      Found := FViews.ListImages(AContext.Scope.CompanyId, RequireProduct(AContext.Scope.CompanyId, AProductId,
        Active));
    end);
  Result := Found;
end;

function TCatalogService.AddImage(const ACaller: TCaller; const ACompanyId, AProductId, AMediaType: string;
  const ABytes: TBytes): TProductImage;
var
  Info: TImageInfo;
  Image: TProductImage;
  Content: TBytes;
  Saved: Boolean;
begin
  RequireImages;
  Info := InspectImage(ABytes, AMediaType);
  Image := Default(TProductImage);
  Content := ABytes;
  Saved := False;
  try
    RunCompany(ACaller, ACompanyId, 'catalog.write', False,
      procedure(AContext: TAccessContext)
      var
        Active: Boolean;
        Hash: THashSHA2;
        Existing: Integer;
        ProductId, NewImageId: string;
      begin
        ProductId := RequireProduct(AContext.Scope.CompanyId, AProductId, Active);
        if not Active then
          raise EDomainValidation.Create('inactive_reference:product_id');
        Existing := Length(FViews.ListImages(AContext.Scope.CompanyId, ProductId));
        if Existing >= MaxImagesPerProduct then
          raise EDomainValidation.Create('too_many_images');
        Image.Id := NewId;
        Image.ProductId := ProductId;
        Image.MediaType := Info.MediaType;
        Image.ByteSize := Length(Content);
        Image.Width := Info.Width;
        Image.Height := Info.Height;
        Hash := THashSHA2.Create;
        Hash.Update(Content);
        Image.Sha256 := LowerCase(Hash.HashAsString);
        Image.Position := Existing;
        FImages.Save(Image.Id, Content);
        Saved := True;
        FViews.InsertImage(AContext.Scope.CompanyId, Image);
        Audit('products.image_create', Image.Id, AContext);
        // ID em variável local: o parâmetro out limpa Image antes da chamada.
        NewImageId := Image.Id;
        if not FViews.FindImage(AContext.Scope.CompanyId, NewImageId, Image) then
          raise ERecordNotFound.Create('created_row_not_readable');
      end);
  except
    if Saved then
      FImages.Delete(Image.Id);
    raise;
  end;
  Result := Image;
end;

function TCatalogService.ImageContent(const ACaller: TCaller; const ACompanyId, AId: string;
  out AImage: TProductImage): TBytes;
var
  Found: TProductImage;
begin
  RequireImages;
  RunCompany(ACaller, ACompanyId, 'catalog.read', True,
    procedure(AContext: TAccessContext)
    begin
      if not FViews.FindImage(AContext.Scope.CompanyId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  AImage := Found;
  Result := FImages.Load(Found.Id);
end;

procedure TCatalogService.DeleteImage(const ACaller: TCaller; const ACompanyId, AId: string);
var
  Image: TProductImage;
begin
  RequireImages;
  RunCompany(ACaller, ACompanyId, 'catalog.write', False,
    procedure(AContext: TAccessContext)
    begin
      if not FViews.FindImage(AContext.Scope.CompanyId, RecordId(AId), Image) then
        raise ERecordNotFound.Create('not_found');
      FViews.DeleteImage(AContext.Scope.CompanyId, Image.Id);
      Audit('products.image_delete', Image.Id, AContext);
    end);
  FImages.Delete(Image.Id);
end;

end.
