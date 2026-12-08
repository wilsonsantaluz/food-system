unit RhemAliceFood.Application.Orders.DeleteDeliveryZone;

// Caso de uso: exclusão definitiva de região de entrega.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.DeliveryZone,
  RhemAliceFood.Application.Orders.DeliveryZonePorts;

type
  TDeleteDeliveryZone = class(TDeliveryZoneUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteDeliveryZone.Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunEstablishment(AToken, AEstablishmentId, 'delivery_zones.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TDeliveryZone;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('delivery-zones.delete', Current.Id, AContext);
    end);
end;

end.
