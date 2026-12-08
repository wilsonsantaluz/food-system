unit RhemAliceFood.Application.Catalog.GetOptionGroupItem;

// Caso de uso: leitura de opção.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroupItem,
  RhemAliceFood.Application.Catalog.OptionGroupItemPorts;

type
  TGetOptionGroupItem = class(TOptionGroupItemUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TOptionGroupItem;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetOptionGroupItem.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TOptionGroupItem;
var
  Found: TOptionGroupItem;
begin
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
