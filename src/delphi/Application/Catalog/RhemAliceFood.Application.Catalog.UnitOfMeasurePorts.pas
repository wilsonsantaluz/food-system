unit RhemAliceFood.Application.Catalog.UnitOfMeasurePorts;

// Porta de persistência e base dos casos de uso de unidade de medida.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.UnitOfMeasure;

type
  IUnitOfMeasureRepository = interface
    ['{4E8C5B88-21D1-5E47-9A71-4798998D5D7E}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AUnitOfMeasure: TUnitOfMeasure): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TUnitOfMeasure>;
    procedure Insert(const AUnitOfMeasure: TUnitOfMeasure);
    // False quando a versão esperada não é a atual.
    function Update(const AUnitOfMeasure: TUnitOfMeasure; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TUnitOfMeasureUseCase = class(TScopedUseCase<IUnitOfMeasureRepository>)
  end;

  TUnitOfMeasureUseCaseClass = class of TUnitOfMeasureUseCase;

implementation

end.
