unit RhemAliceFood.Application.Catalog.CreateMenu;

// Caso de uso: inclusão de cardápio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Menu,
  RhemAliceFood.Application.Catalog.MenuPorts;

type
  TCreateMenu = class(TMenuUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TMenu;
      const ARequestId, AOrigin: string): TMenu;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateMenu.Execute(const AToken, AEstablishmentId: string; const AInput: TMenu;
      const ARequestId, AOrigin: string): TMenu;
var
  Input, Saved: TMenu;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'menus.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateMenu(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('menus.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
