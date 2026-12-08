unit RhemAliceFood.Application.Orders.UpdateDeliveryZone;

// Caso de uso: alteração de região de entrega com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.DeliveryZone,
  RhemAliceFood.Application.Orders.DeliveryZonePorts;

type
  TUpdateDeliveryZone = class(TDeliveryZoneUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TDeliveryZone;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TDeliveryZone;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateDeliveryZone.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TDeliveryZone;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TDeliveryZone;
var
  Input, Previous, Saved: TDeliveryZone;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'delivery_zones.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateDeliveryZone(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('delivery-zones.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
