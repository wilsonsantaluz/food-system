unit RhemAliceFood.Application.SelfService.ListTerminals;

// Administração (token Bearer do funcionário).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TListTerminals = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TTerminalListQuery;
      const ARequestId, AOrigin: string; out ATotal: Int64): TArray<TTableTerminal>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TListTerminals.Execute(const AToken, AEstablishmentId: string; const AQuery: TTerminalListQuery;
  const ARequestId, AOrigin: string; out ATotal: Int64): TArray<TTableTerminal>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
  try
    if (AQuery.Page < 1) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) then
      raise EDomainValidation.Create('invalid_field:page_size');
    if ((AQuery.RoomId <> '') and not IsCanonicalId(AQuery.RoomId)) then
      raise EDomainValidation.Create('invalid_field:room_id');
    if ((AQuery.TableId <> '') and not IsCanonicalId(AQuery.TableId)) then
      raise EDomainValidation.Create('invalid_field:table_id');
    Result := FRepository.List(Context.Scope.EstablishmentId, UtcNowText, AQuery, ATotal);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
