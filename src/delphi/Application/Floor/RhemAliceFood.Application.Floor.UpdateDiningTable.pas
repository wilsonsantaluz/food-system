unit RhemAliceFood.Application.Floor.UpdateDiningTable;

// Caso de uso: alteração de mesa com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.DiningTable,
  RhemAliceFood.Application.Floor.DiningTablePorts;

type
  TUpdateDiningTable = class(TDiningTableUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TDiningTable;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TDiningTable;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateDiningTable.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TDiningTable;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TDiningTable;
var
  Input, Previous, Saved: TDiningTable;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'floor.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateDiningTable(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('tables.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
