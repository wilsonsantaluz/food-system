unit RhemAliceFood.Application.Production.CreateSectorCategory;

// Caso de uso: inclusão de categoria do setor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.SectorCategory,
  RhemAliceFood.Application.Production.SectorCategoryPorts;

type
  TCreateSectorCategory = class(TSectorCategoryUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TSectorCategory;
      const ARequestId, AOrigin: string): TSectorCategory;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateSectorCategory.Execute(const AToken, AEstablishmentId: string; const AInput: TSectorCategory;
      const ARequestId, AOrigin: string): TSectorCategory;
var
  Input, Saved: TSectorCategory;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateSectorCategory(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TSectorCategory), True);
      FRepository.Insert(Input);
      Audit('sector-categories.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
