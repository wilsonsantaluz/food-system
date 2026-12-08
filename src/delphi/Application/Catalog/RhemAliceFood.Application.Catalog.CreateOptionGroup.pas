unit RhemAliceFood.Application.Catalog.CreateOptionGroup;

// Caso de uso: inclusão de pergunta.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroup,
  RhemAliceFood.Application.Catalog.OptionGroupPorts;

type
  TCreateOptionGroup = class(TOptionGroupUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TOptionGroup;
      const ARequestId, AOrigin: string): TOptionGroup;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateOptionGroup.Execute(const AToken, ACompanyId: string; const AInput: TOptionGroup;
      const ARequestId, AOrigin: string): TOptionGroup;
var
  Input, Saved: TOptionGroup;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateOptionGroup(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('option-groups.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
