unit RhemAliceFood.Application.Production.CreateProductionSector;

// Caso de uso: inclusão de setor de produção.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.ProductionSector,
  RhemAliceFood.Application.Production.ProductionSectorPorts;

type
  TCreateProductionSector = class(TProductionSectorUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TProductionSector;
      const ARequestId, AOrigin: string): TProductionSector;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateProductionSector.Execute(const AToken, AEstablishmentId: string; const AInput: TProductionSector;
      const ARequestId, AOrigin: string): TProductionSector;
var
  Input, Saved: TProductionSector;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateProductionSector(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('production-sectors.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
