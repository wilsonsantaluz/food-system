unit RhemAliceFood.Application.Floor.GetDiningTable;

// Caso de uso: leitura de mesa.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.DiningTable,
  RhemAliceFood.Application.Floor.DiningTablePorts;

type
  TGetDiningTable = class(TDiningTableUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TDiningTable;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetDiningTable.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TDiningTable;
var
  Found: TDiningTable;
begin
  RunEstablishment(AToken, AEstablishmentId, 'floor.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
