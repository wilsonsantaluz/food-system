unit RhemAliceFood.Application.SelfService.ListServiceRequests;

// Fase 9.5 (funcionário).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TListServiceRequests = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AOpenOnly: Boolean;
      const ARequestId, AOrigin: string): TArray<TServiceRequest>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TListServiceRequests.Execute(const AToken, AEstablishmentId: string; const AOpenOnly: Boolean;
  const ARequestId, AOrigin: string): TArray<TServiceRequest>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'service_requests.read', ARequestId, AOrigin);
  try
    Result := FRepository.ListRequests(Context.Scope.EstablishmentId, '', AOpenOnly);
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
