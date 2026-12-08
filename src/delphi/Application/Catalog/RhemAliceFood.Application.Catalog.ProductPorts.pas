unit RhemAliceFood.Application.Catalog.ProductPorts;

// Porta de persistência e base dos casos de uso de produto.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.Product;

type
  IProductRepository = interface
    ['{CCFE827C-64C3-5154-A168-AF905B0D7964}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProduct: TProduct): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProduct>;
    procedure Insert(const AProduct: TProduct);
    // False quando a versão esperada não é a atual.
    function Update(const AProduct: TProduct; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TProductUseCase = class(TScopedUseCase<IProductRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AProduct, APrevious: TProduct; const AIsNew: Boolean);
  end;

  TProductUseCaseClass = class of TProductUseCase;

implementation

procedure TProductUseCase.CheckReferences(const AProduct, APrevious: TProduct; const AIsNew: Boolean);
begin
  if AProduct.CategoryId <> '' then
    CheckTarget(FRepository.ReferenceState('category_id', AProduct.CompanyId, '',
      AProduct.CategoryId), 'category_id', AIsNew or (AProduct.CategoryId <> APrevious.CategoryId));
  if AProduct.UnitId <> '' then
    CheckTarget(FRepository.ReferenceState('unit_id', AProduct.CompanyId, '',
      AProduct.UnitId), 'unit_id', AIsNew or (AProduct.UnitId <> APrevious.UnitId));
end;

end.
