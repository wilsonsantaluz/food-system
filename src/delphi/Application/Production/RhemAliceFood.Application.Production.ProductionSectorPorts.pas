unit RhemAliceFood.Application.Production.ProductionSectorPorts;

// Porta de persistência e base dos casos de uso de setor de produção.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Production.ProductionSector;

type
  IProductionSectorRepository = interface
    ['{BDDEC773-B2E9-5CE0-BEA1-15A622376693}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductionSector: TProductionSector): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductionSector>;
    procedure Insert(const AProductionSector: TProductionSector);
    // False quando a versão esperada não é a atual.
    function Update(const AProductionSector: TProductionSector; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TProductionSectorUseCase = class(TScopedUseCase<IProductionSectorRepository>)
  end;

  TProductionSectorUseCaseClass = class of TProductionSectorUseCase;

implementation

end.
