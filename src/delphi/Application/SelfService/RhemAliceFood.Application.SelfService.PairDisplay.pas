unit RhemAliceFood.Application.SelfService.PairDisplay;

// Painel público: mesmo código/credencial, tipo display; nunca aceita rotas do tablet.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TPairDisplay = class(TTableTerminalUseCase)
  public
    function Execute(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
      out ASecret: string): TTerminalIdentity;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TPairDisplay.Execute(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
  out ASecret: string): TTerminalIdentity;
begin
  Result := PairAs(ACode, APlatform, AModel, ARequestId, AOrigin, 'display', ASecret);
end;

end.
