unit RhemAliceFood.Application.Orders.DeliveryZonePorts;

// Porta de persistência e base dos casos de uso de região de entrega.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Orders.DeliveryZone;

type
  IDeliveryZoneRepository = interface
    ['{97C2E82A-AF10-58D5-B747-52E15232372E}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ADeliveryZone: TDeliveryZone): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TDeliveryZone>;
    procedure Insert(const ADeliveryZone: TDeliveryZone);
    // False quando a versão esperada não é a atual.
    function Update(const ADeliveryZone: TDeliveryZone; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TDeliveryZoneUseCase = class(TScopedUseCase<IDeliveryZoneRepository>)
  end;

  TDeliveryZoneUseCaseClass = class of TDeliveryZoneUseCase;

implementation

end.
