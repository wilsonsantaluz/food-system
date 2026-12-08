unit RhemAliceFood.Application.Catalog.ListMenuEntries;

// Caso de uso: listagem de item de cardápio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.MenuEntry,
  RhemAliceFood.Application.Catalog.MenuEntryPorts;

type
  TListMenuEntries = class(TMenuEntryUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TMenuEntry>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListMenuEntries.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TMenuEntry>;
var
  Query: TListQuery;
  Found: TListResult<TMenuEntry>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['menu_id', 'product_id', 'position', 'available']);
  RunEstablishment(AToken, AEstablishmentId, 'menus.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
