unit RhemAliceFood.Application.Floor.CreateDiningTable;

// Caso de uso: inclusão de mesa.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.DiningTable,
  RhemAliceFood.Application.Floor.DiningTablePorts;

type
  TCreateDiningTable = class(TDiningTableUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TDiningTable;
      const ARequestId, AOrigin: string): TDiningTable;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateDiningTable.Execute(const AToken, AEstablishmentId: string; const AInput: TDiningTable;
      const ARequestId, AOrigin: string): TDiningTable;
var
  Input, Saved: TDiningTable;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'floor.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateDiningTable(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TDiningTable), True);
      FRepository.Insert(Input);
      Audit('tables.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
