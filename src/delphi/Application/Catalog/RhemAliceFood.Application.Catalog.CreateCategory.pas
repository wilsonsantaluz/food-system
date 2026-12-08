unit RhemAliceFood.Application.Catalog.CreateCategory;

// Caso de uso: inclusão de categoria.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Category,
  RhemAliceFood.Application.Catalog.CategoryPorts;

type
  TCreateCategory = class(TCategoryUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TCategory;
      const ARequestId, AOrigin: string): TCategory;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateCategory.Execute(const AToken, ACompanyId: string; const AInput: TCategory;
      const ARequestId, AOrigin: string): TCategory;
var
  Input, Saved: TCategory;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateCategory(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('categories.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
