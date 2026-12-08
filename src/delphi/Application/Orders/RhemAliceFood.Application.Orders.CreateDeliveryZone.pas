unit RhemAliceFood.Application.Orders.CreateDeliveryZone;

// Caso de uso: inclusão de região de entrega.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.DeliveryZone,
  RhemAliceFood.Application.Orders.DeliveryZonePorts;

type
  TCreateDeliveryZone = class(TDeliveryZoneUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TDeliveryZone;
      const ARequestId, AOrigin: string): TDeliveryZone;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateDeliveryZone.Execute(const AToken, AEstablishmentId: string; const AInput: TDeliveryZone;
      const ARequestId, AOrigin: string): TDeliveryZone;
var
  Input, Saved: TDeliveryZone;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'delivery_zones.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateDeliveryZone(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('delivery-zones.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
