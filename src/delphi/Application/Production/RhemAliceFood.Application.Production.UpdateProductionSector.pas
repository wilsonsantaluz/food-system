unit RhemAliceFood.Application.Production.UpdateProductionSector;

// Caso de uso: alteração de setor de produção com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.ProductionSector,
  RhemAliceFood.Application.Production.ProductionSectorPorts;

type
  TUpdateProductionSector = class(TProductionSectorUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TProductionSector;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionSector;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateProductionSector.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TProductionSector;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionSector;
var
  Input, Previous, Saved: TProductionSector;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateProductionSector(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('production-sectors.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
