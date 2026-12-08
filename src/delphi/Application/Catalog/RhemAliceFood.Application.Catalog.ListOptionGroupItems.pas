unit RhemAliceFood.Application.Catalog.ListOptionGroupItems;

// Caso de uso: listagem de opção.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroupItem,
  RhemAliceFood.Application.Catalog.OptionGroupItemPorts;

type
  TListOptionGroupItems = class(TOptionGroupItemUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TOptionGroupItem>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListOptionGroupItems.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TOptionGroupItem>;
var
  Query: TListQuery;
  Found: TListResult<TOptionGroupItem>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['option_group_id', 'product_id', 'description', 'additional_cents', 'included', 'position']);
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
