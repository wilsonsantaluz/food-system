unit RhemAliceFood.Application.SelfService.SaveTabletSettings;

// Caso de uso: SaveTabletSettings.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TSaveTabletSettings = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const ASelfOpen: Boolean;
      const ARequestId, AOrigin: string): Boolean;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TSaveTabletSettings.Execute(const AToken, AEstablishmentId: string;
  const ASelfOpen: Boolean; const ARequestId, AOrigin: string): Boolean;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    FRepository.SaveSelfOpen(Context.Scope.EstablishmentId, ASelfOpen);
    FRecords.Audit('terminals.settings', Context.Scope.EstablishmentId, Context);
    Result := FRepository.ReadSelfOpen(Context.Scope.EstablishmentId);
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
