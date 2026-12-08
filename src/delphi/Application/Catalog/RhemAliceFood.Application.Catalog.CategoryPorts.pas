unit RhemAliceFood.Application.Catalog.CategoryPorts;

// Porta de persistência e base dos casos de uso de categoria.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.Category;

type
  ICategoryRepository = interface
    ['{4FE89EBB-E247-501E-9487-72E50228297C}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ACategory: TCategory): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TCategory>;
    procedure Insert(const ACategory: TCategory);
    // False quando a versão esperada não é a atual.
    function Update(const ACategory: TCategory; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TCategoryUseCase = class(TScopedUseCase<ICategoryRepository>)
  end;

  TCategoryUseCaseClass = class of TCategoryUseCase;

implementation

end.
