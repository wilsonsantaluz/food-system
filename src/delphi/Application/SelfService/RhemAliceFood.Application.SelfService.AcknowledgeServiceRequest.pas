unit RhemAliceFood.Application.SelfService.AcknowledgeServiceRequest;

// Caso de uso: AcknowledgeServiceRequest.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TAcknowledgeServiceRequest = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TServiceRequest;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TAcknowledgeServiceRequest.Execute(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TServiceRequest;
begin
  Result := ChangeRequest(AToken, AEstablishmentId, AId, 'acknowledge', ARequestId, AOrigin);
end;

end.
