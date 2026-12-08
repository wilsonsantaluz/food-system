unit RhemAliceFood.Application.Catalog.CreateUnitOfMeasure;

// Caso de uso: inclusão de unidade de medida.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.UnitOfMeasure,
  RhemAliceFood.Application.Catalog.UnitOfMeasurePorts;

type
  TCreateUnitOfMeasure = class(TUnitOfMeasureUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TUnitOfMeasure;
      const ARequestId, AOrigin: string): TUnitOfMeasure;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateUnitOfMeasure.Execute(const AToken, ACompanyId: string; const AInput: TUnitOfMeasure;
      const ARequestId, AOrigin: string): TUnitOfMeasure;
var
  Input, Saved: TUnitOfMeasure;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateUnitOfMeasure(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('units.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
