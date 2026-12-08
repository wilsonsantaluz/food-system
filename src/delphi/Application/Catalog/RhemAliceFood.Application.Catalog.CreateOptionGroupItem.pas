unit RhemAliceFood.Application.Catalog.CreateOptionGroupItem;

// Caso de uso: inclusão de opção.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroupItem,
  RhemAliceFood.Application.Catalog.OptionGroupItemPorts;

type
  TCreateOptionGroupItem = class(TOptionGroupItemUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TOptionGroupItem;
      const ARequestId, AOrigin: string): TOptionGroupItem;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateOptionGroupItem.Execute(const AToken, ACompanyId: string; const AInput: TOptionGroupItem;
      const ARequestId, AOrigin: string): TOptionGroupItem;
var
  Input, Saved: TOptionGroupItem;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateOptionGroupItem(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      CheckReferences(Input, Default(TOptionGroupItem), True);
      FRepository.Insert(Input);
      Audit('option-group-items.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
