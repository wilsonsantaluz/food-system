unit RhemAliceFood.Application.SelfService.GetCurrentDisplay;

// Caso de uso: GetCurrentDisplay.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGetCurrentDisplay = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGetCurrentDisplay.Execute(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
begin
  Result := CurrentAs(ASecret, ARequestId, AOrigin, 'display');
end;

end.
