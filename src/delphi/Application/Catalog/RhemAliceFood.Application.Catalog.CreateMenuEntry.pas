unit RhemAliceFood.Application.Catalog.CreateMenuEntry;

// Caso de uso: inclusão de item de cardápio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.MenuEntry,
  RhemAliceFood.Application.Catalog.MenuEntryPorts;

type
  TCreateMenuEntry = class(TMenuEntryUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TMenuEntry;
      const ARequestId, AOrigin: string): TMenuEntry;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateMenuEntry.Execute(const AToken, AEstablishmentId: string; const AInput: TMenuEntry;
      const ARequestId, AOrigin: string): TMenuEntry;
var
  Input, Saved: TMenuEntry;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'menus.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateMenuEntry(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TMenuEntry), True);
      FRepository.Insert(Input);
      Audit('menu-items.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
