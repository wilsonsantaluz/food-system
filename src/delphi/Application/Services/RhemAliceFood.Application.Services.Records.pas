unit RhemAliceFood.Application.Services.Records;

// Casos de uso dos cadastros descritos em RhemAliceFood.Domain.Rules.Resources.
// Fluxo de cada operação: autenticar sessão -> abrir transação -> resolver escopo
// (empresa/estabelecimento) no servidor -> autorizar permissão nesse escopo ->
// validar -> conferir referências ativas -> gravar -> auditar -> commit.
// O escopo vem da rota e é conferido no banco; nunca é aceito do corpo.

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security;

type
  EAccessForbidden = class(Exception);
  ERecordNotFound = class(Exception);
  ERecordDuplicate = class(Exception);
  ERecordConflict = class(Exception);

  TRecordScope = record
    CompanyId, EstablishmentId: string;
  end;

  TAccessContext = record
    Identity: TSessionIdentity;
    Permission, RequestId, Origin: string;
    Scope: TRecordScope;
    At: Int64;
  end;

  TRecordRow = record
    Id: string;
    Scope: TRecordScope;
    Values: TResourceValues;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  TRecordQuery = record
    Page, PageSize, Active: Integer; // Active -1: todos, 0: inativos, 1: ativos.
    Search: string;
    Filters: TResourceValues;
    // Ordenação opcional por um campo do recurso (lista branca do TResourceRule) ou "active".
    SortField: string;
    SortDescending: Boolean;
    class function Default: TRecordQuery; static;
  end;

  TRecordPage = record
    Items: TArray<TRecordRow>;
    Page, PageSize: Integer;
    Total: Int64;
  end;

  TMenuViewItem = record
    MenuId, MenuName, ProductId, Code, Description, CategoryName, UnitCode: string;
    Position: Integer;
    HasPrice: Boolean;
    AmountCents: Int64;
    ImageId: string;
  end;

  TCategoryCount = record
    CategoryName: string;
    Count: Integer;
  end;

  TCatalogSummary = record
    Categories, Units, Products, ActiveProducts: Integer;
    ProductsByCategory: TArray<TCategoryCount>;
  end;

  TProductImage = record
    Id, ProductId, MediaType, Sha256, CreatedAt: string;
    ByteSize, Width, Height, Position: Integer;
  end;

  // Armazenamento dos arquivos de imagem (fora do SQLite, no diretório de dados).
  IImageStore = interface
    ['{6D41A2E7-0C93-4B5F-8E1A-3F29C7B05D84}']
    procedure Save(const AId: string; const ABytes: TBytes);
    function Load(const AId: string): TBytes;
    procedure Delete(const AId: string);
  end;

  // Autorização: permissão atômica no escopo resolvido. Negações são auditadas.
  IAuthorizer = interface
    ['{4E1B76C9-4D6C-4C9B-9E5E-8A9D0A7E3C11}']
    function Demand(const AIdentity: TSessionIdentity; const APermission: string;
      const AScope: TRecordScope; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string): TAccessContext;
  end;

  IRecordRepository = interface
    ['{2B7F3A18-77C4-4F0B-A5C4-6E1F5C3B9A20}']
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    function CompanyExists(const ACompanyId: string): Boolean;
    function Find(const ARule: TResourceRule; const AScope: TRecordScope; const AId: string;
      out ARow: TRecordRow): Boolean;
    function List(const ARule: TResourceRule; const AScope: TRecordScope;
      const AQuery: TRecordQuery): TRecordPage;
    procedure CheckReferences(const ARule: TResourceRule; const AScope: TRecordScope;
      const AValues, APrevious: TResourceValues);
    procedure Insert(const ARule: TResourceRule; const ARow: TRecordRow);
    function Update(const ARule: TResourceRule; const ARow: TRecordRow;
      const AExpectedVersion: Integer): Boolean;
    // Exclusão física; False se o registro não existir no escopo. Dependências viram ERecordInUse.
    function Delete(const ARule: TResourceRule; const AScope: TRecordScope;
      const AId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
    function MenuView(const AScope: TRecordScope; const AChannel, AAt: string): TArray<TMenuViewItem>;
    function CatalogSummary(const AScope: TRecordScope): TCatalogSummary;
    function ListImages(const AScope: TRecordScope; const AProductId: string): TArray<TProductImage>;
    function FindImage(const AScope: TRecordScope; const AId: string; out AImage: TProductImage): Boolean;
    procedure InsertImage(const AScope: TRecordScope; const AImage: TProductImage);
    procedure DeleteImage(const AScope: TRecordScope; const AId: string);
  end;

  TRecordService = class
  private
    FWork: IUnitOfWork;
    FRepository: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    FImages: IImageStore;
    function RequireProduct(const AScope: TRecordScope; const AProductId: string): TRecordRow;
    function Start(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AWrite: Boolean; const ARequestId, AOrigin: string): TAccessContext;
    function StartFor(const AToken, APermission: string; const AScope: TRecordScope;
      const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IRecordRepository;
      const AAuthorizer: IAuthorizer; ASecurity: TSecurityService; const AImages: IImageStore = nil);
    destructor Destroy; override;
    function List(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AQuery: TRecordQuery; const ARequestId, AOrigin: string): TRecordPage;
    function Read(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AId, ARequestId, AOrigin: string): TRecordRow;
    function CreateRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AInput: TArray<TRawValue>; const ARequestId, AOrigin: string): TRecordRow;
    function UpdateRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AId: string; const AInput: TArray<TRawValue>; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TRecordRow;
    // Remove definitivamente um registro sem dependências; 409 record_in_use caso contrário.
    procedure DeleteRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AId: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
    function MenuView(const AToken: string; const AScope: TRecordScope; const AChannel, AAt,
      ARequestId, AOrigin: string): TArray<TMenuViewItem>;
    function CatalogSummary(const AToken: string; const AScope: TRecordScope;
      const ARequestId, AOrigin: string): TCatalogSummary;
    function ListImages(const AToken: string; const AScope: TRecordScope; const AProductId,
      ARequestId, AOrigin: string): TArray<TProductImage>;
    function AddImage(const AToken: string; const AScope: TRecordScope; const AProductId,
      AMediaType: string; const ABytes: TBytes; const ARequestId, AOrigin: string): TProductImage;
    function ImageContent(const AToken: string; const AScope: TRecordScope; const AId: string;
      out AImage: TProductImage; const ARequestId, AOrigin: string): TBytes;
    procedure DeleteImage(const AToken: string; const AScope: TRecordScope; const AId,
      ARequestId, AOrigin: string);
  end;

  IRecordServiceFactory = interface
    ['{0B3F7E52-9A61-4D2E-8C7B-41E0F1A9D3B4}']
    // O chamador é dono do serviço devolvido (escopo de uma requisição).
    function CreateRecordService: TRecordService;
  end;

implementation

uses
  System.Hash, RhemAliceFood.Domain.Rules.Images;

class function TRecordQuery.Default: TRecordQuery;
begin
  Result.Page := 1; Result.PageSize := 25; Result.Active := -1;
  Result.Search := ''; Result.Filters := nil;
  Result.SortField := ''; Result.SortDescending := False;
end;

constructor TRecordService.Create(const AWork: IUnitOfWork; const ARepository: IRecordRepository;
  const AAuthorizer: IAuthorizer; ASecurity: TSecurityService; const AImages: IImageStore);
begin
  inherited Create;
  FWork := AWork; FRepository := ARepository; FAuthorizer := AAuthorizer; FSecurity := ASecurity;
  FImages := AImages;
end;

destructor TRecordService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TRecordService.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  // Negações são auditadas e a auditoria precisa ser gravada.
  if (E is EAccessForbidden) or (E is ESessionDenied) then FWork.Commit
  else FWork.Rollback;
end;

function TRecordService.StartFor(const AToken, APermission: string; const AScope: TRecordScope;
  const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
var Identity: TSessionIdentity; Scope: TRecordScope; CompanyId: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope := AScope;
    if Scope.EstablishmentId <> '' then
    begin
      if not IsCanonicalId(Scope.EstablishmentId) or
        not FRepository.ResolveEstablishment(Scope.EstablishmentId, CompanyId) then
        raise ERecordNotFound.Create('scope_not_found');
      Scope.CompanyId := CompanyId;
    end
    else if not IsCanonicalId(Scope.CompanyId) or not FRepository.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('scope_not_found');
    Result := FAuthorizer.Demand(Identity, APermission, Scope, ABranchRead, ARequestId, AOrigin);
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.Start(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AWrite: Boolean; const ARequestId, AOrigin: string): TAccessContext;
var Permission: string;
begin
  if (ARule.Scope = rsEstablishment) and (AScope.EstablishmentId = '') then
    raise ERecordNotFound.Create('scope_not_found');
  if (ARule.Scope = rsCompany) and (AScope.EstablishmentId <> '') then
    raise ERecordNotFound.Create('scope_not_found');
  if AWrite then Permission := ARule.Permission + '.write'
  else Permission := ARule.Permission + '.read';
  // Usuários vinculados a uma filial podem consultar (nunca alterar) o catálogo da empresa.
  // Exceção declarada na regra (BranchWrite): clientes, que a filial cadastra no atendimento.
  Result := StartFor(AToken, Permission, AScope, not AWrite or ARule.BranchWrite, ARequestId, AOrigin);
end;

function TRecordService.List(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AQuery: TRecordQuery; const ARequestId, AOrigin: string): TRecordPage;
var Context: TAccessContext;
begin
  if (AQuery.Page < 1) or (AQuery.Page > 100000) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) or
    (AQuery.Active < -1) or (AQuery.Active > 1) or (Length(AQuery.Search) > 120) then
    raise EResourceValidation.Create('invalid_filter');
  if (AQuery.SortField <> '') and (AQuery.SortField <> 'active') and (ARule.FieldIndex(AQuery.SortField) < 0) then
    raise EResourceValidation.Create('invalid_sort');
  Context := Start(AToken, ARule, AScope, False, ARequestId, AOrigin);
  try
    Result := FRepository.List(ARule, Context.Scope, AQuery);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.Read(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AId, ARequestId, AOrigin: string): TRecordRow;
var Context: TAccessContext;
begin
  Context := Start(AToken, ARule, AScope, False, ARequestId, AOrigin);
  try
    // ID de outra empresa/filial responde como inexistente (sem revelar existência).
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(ARule, Context.Scope, LowerCase(AId), Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.CreateRow(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AInput: TArray<TRawValue>; const ARequestId, AOrigin: string): TRecordRow;
var Context: TAccessContext; Row: TRecordRow;
begin
  Context := Start(AToken, ARule, AScope, True, ARequestId, AOrigin);
  try
    Row := Default(TRecordRow);
    Row.Values := TResourceValidator.Normalize(ARule, AInput, Row.Active, False);
    Row.Id := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
    Row.Scope := Context.Scope;
    Row.Version := 1;
    FRepository.CheckReferences(ARule, Context.Scope, Row.Values, nil);
    FRepository.Insert(ARule, Row);
    FRepository.Audit(ARule.Route + '.create', Row.Id, Context);
    if not FRepository.Find(ARule, Context.Scope, Row.Id, Result) then
      raise ERecordNotFound.Create('created_row_not_readable');
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.UpdateRow(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AId: string; const AInput: TArray<TRawValue>;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TRecordRow;
var Context: TAccessContext; Previous, Row: TRecordRow;
begin
  Context := Start(AToken, ARule, AScope, True, ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(ARule, Context.Scope, LowerCase(AId), Previous) then
      raise ERecordNotFound.Create('not_found');
    if AExpectedVersion <> Previous.Version then raise ERecordConflict.Create('version_conflict');
    Row := Previous;
    // Alteração substitui todos os campos (PUT): os ausentes voltam ao padrão.
    Row.Values := TResourceValidator.Normalize(ARule, AInput, Row.Active, True);
    Row.Version := Previous.Version + 1;
    FRepository.CheckReferences(ARule, Context.Scope, Row.Values, Previous.Values);
    if not FRepository.Update(ARule, Row, AExpectedVersion) then
      raise ERecordConflict.Create('version_conflict');
    FRepository.Audit(ARule.Route + '.update', Row.Id, Context);
    if not FRepository.Find(ARule, Context.Scope, Row.Id, Result) then
      raise ERecordNotFound.Create('updated_row_not_readable');
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

procedure TRecordService.DeleteRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
  const AId: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
var Context: TAccessContext; Row: TRecordRow;
begin
  Context := Start(AToken, ARule, AScope, True, ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(ARule, Context.Scope, LowerCase(AId), Row) then
      raise ERecordNotFound.Create('not_found');
    if (AExpectedVersion > 0) and (AExpectedVersion <> Row.Version) then
      raise ERecordConflict.Create('version_conflict');
    // O Firebird recusa a exclusão referenciada (FK); o repositório traduz para 409.
    if not FRepository.Delete(ARule, Context.Scope, Row.Id) then
      raise ERecordNotFound.Create('not_found');
    FRepository.Audit(ARule.Route + '.delete', Row.Id, Context);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.MenuView(const AToken: string; const AScope: TRecordScope;
  const AChannel, AAt, ARequestId, AOrigin: string): TArray<TMenuViewItem>;
var Context: TAccessContext; At: string;
begin
  if (AChannel <> 'salon') and (AChannel <> 'delivery') then
    raise EResourceValidation.Create('invalid_field:channel');
  At := TResourceValidator.NormalizeInstant(AAt);
  Context := StartFor(AToken, 'menus.read', AScope, False, ARequestId, AOrigin);
  try
    Result := FRepository.MenuView(Context.Scope, AChannel, At);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.CatalogSummary(const AToken: string; const AScope: TRecordScope;
  const ARequestId, AOrigin: string): TCatalogSummary;
var Context: TAccessContext;
begin
  Context := StartFor(AToken, 'catalog.read', AScope, True, ARequestId, AOrigin);
  try
    Result := FRepository.CatalogSummary(Context.Scope);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.RequireProduct(const AScope: TRecordScope; const AProductId: string): TRecordRow;
begin
  if not IsCanonicalId(LowerCase(AProductId)) or
    not FRepository.Find(TResourceCatalog.ByRoute('products'), AScope, LowerCase(AProductId), Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TRecordService.ListImages(const AToken: string; const AScope: TRecordScope;
  const AProductId, ARequestId, AOrigin: string): TArray<TProductImage>;
var Context: TAccessContext;
begin
  Context := StartFor(AToken, 'catalog.read', AScope, True, ARequestId, AOrigin);
  try
    Result := FRepository.ListImages(Context.Scope, RequireProduct(Context.Scope, AProductId).Id);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.AddImage(const AToken: string; const AScope: TRecordScope;
  const AProductId, AMediaType: string; const ABytes: TBytes; const ARequestId, AOrigin: string): TProductImage;
var Context: TAccessContext; Info: TImageInfo; Product: TRecordRow; Saved: Boolean; Existing: Integer;
  Hash: THashSHA2; NewImageId: string;
begin
  if FImages = nil then raise EInvalidOpException.Create('image_store_unavailable');
  Info := InspectImage(ABytes, AMediaType);
  Context := StartFor(AToken, 'catalog.write', AScope, False, ARequestId, AOrigin);
  Saved := False;
  Result := Default(TProductImage);
  try
    Product := RequireProduct(Context.Scope, AProductId);
    if not Product.Active then raise EResourceValidation.Create('inactive_reference:product_id');
    Existing := Length(FRepository.ListImages(Context.Scope, Product.Id));
    if Existing >= MaxImagesPerProduct then raise EResourceValidation.Create('too_many_images');
    Result.Id := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
    Result.ProductId := Product.Id; Result.MediaType := Info.MediaType;
    Result.ByteSize := Length(ABytes); Result.Width := Info.Width; Result.Height := Info.Height;
    Hash := THashSHA2.Create;
    Hash.Update(ABytes);
    Result.Sha256 := LowerCase(Hash.HashAsString);
    Result.Position := Existing;
    // Arquivo gravado antes do registro; qualquer falha remove o arquivo.
    FImages.Save(Result.Id, ABytes); Saved := True;
    FRepository.InsertImage(Context.Scope, Result);
    FRepository.Audit('products.image_create', Result.Id, Context);
    // Id em variável local: o parâmetro out limpa Result antes da chamada.
    NewImageId := Result.Id;
    if not FRepository.FindImage(Context.Scope, NewImageId, Result) then
      raise ERecordNotFound.Create('created_row_not_readable');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      if Saved then FImages.Delete(Result.Id);
      raise;
    end;
  end;
end;

function TRecordService.ImageContent(const AToken: string; const AScope: TRecordScope; const AId: string;
  out AImage: TProductImage; const ARequestId, AOrigin: string): TBytes;
var Context: TAccessContext;
begin
  if FImages = nil then raise EInvalidOpException.Create('image_store_unavailable');
  Context := StartFor(AToken, 'catalog.read', AScope, True, ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.FindImage(Context.Scope, LowerCase(AId), AImage) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
  Result := FImages.Load(AImage.Id);
end;

procedure TRecordService.DeleteImage(const AToken: string; const AScope: TRecordScope;
  const AId, ARequestId, AOrigin: string);
var Context: TAccessContext; Image: TProductImage;
begin
  if FImages = nil then raise EInvalidOpException.Create('image_store_unavailable');
  Context := StartFor(AToken, 'catalog.write', AScope, False, ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.FindImage(Context.Scope, LowerCase(AId), Image) then
      raise ERecordNotFound.Create('not_found');
    FRepository.DeleteImage(Context.Scope, Image.Id);
    FRepository.Audit('products.image_delete', Image.Id, Context);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
  // Após o commit: falha ao apagar o arquivo deixa só um arquivo órfão, sem metadado
  // apontando para ele; o armazenamento registra a falha no log do servidor.
  FImages.Delete(Image.Id);
end;

end.
