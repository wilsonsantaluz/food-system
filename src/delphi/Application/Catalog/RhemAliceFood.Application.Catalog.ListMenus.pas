unit RhemAliceFood.Application.Catalog.ListMenus;

// Caso de uso: listagem de cardápio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Menu,
  RhemAliceFood.Application.Catalog.MenuPorts;

type
  TListMenus = class(TMenuUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TMenu>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListMenus.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TMenu>;
var
  Query: TListQuery;
  Found: TListResult<TMenu>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['name', 'channel']);
  RunEstablishment(AToken, AEstablishmentId, 'menus.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
