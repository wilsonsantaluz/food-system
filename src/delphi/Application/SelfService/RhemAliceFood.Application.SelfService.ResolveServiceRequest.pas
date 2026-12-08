unit RhemAliceFood.Application.SelfService.ResolveServiceRequest;

// Caso de uso: ResolveServiceRequest.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TResolveServiceRequest = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TServiceRequest;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TResolveServiceRequest.Execute(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TServiceRequest;
begin
  Result := ChangeRequest(AToken, AEstablishmentId, AId, 'resolve', ARequestId, AOrigin);
end;

end.
