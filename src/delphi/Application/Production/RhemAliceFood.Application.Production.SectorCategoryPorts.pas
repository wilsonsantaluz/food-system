unit RhemAliceFood.Application.Production.SectorCategoryPorts;

// Porta de persistência e base dos casos de uso de categoria do setor.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Production.SectorCategory;

type
  ISectorCategoryRepository = interface
    ['{B3EEE10A-74B6-5BE3-8287-56D7CBF281D8}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ASectorCategory: TSectorCategory): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TSectorCategory>;
    procedure Insert(const ASectorCategory: TSectorCategory);
    // False quando a versão esperada não é a atual.
    function Update(const ASectorCategory: TSectorCategory; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TSectorCategoryUseCase = class(TScopedUseCase<ISectorCategoryRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const ASectorCategory, APrevious: TSectorCategory; const AIsNew: Boolean);
  end;

  TSectorCategoryUseCaseClass = class of TSectorCategoryUseCase;

implementation

procedure TSectorCategoryUseCase.CheckReferences(const ASectorCategory, APrevious: TSectorCategory; const AIsNew: Boolean);
begin
  if ASectorCategory.CategoryId <> '' then
    CheckTarget(FRepository.ReferenceState('category_id', ASectorCategory.CompanyId, ASectorCategory.EstablishmentId,
      ASectorCategory.CategoryId), 'category_id', AIsNew or (ASectorCategory.CategoryId <> APrevious.CategoryId));
  if ASectorCategory.ProductionSectorId <> '' then
    CheckTarget(FRepository.ReferenceState('production_sector_id', ASectorCategory.CompanyId, ASectorCategory.EstablishmentId,
      ASectorCategory.ProductionSectorId), 'production_sector_id', AIsNew or (ASectorCategory.ProductionSectorId <> APrevious.ProductionSectorId));
end;

end.
