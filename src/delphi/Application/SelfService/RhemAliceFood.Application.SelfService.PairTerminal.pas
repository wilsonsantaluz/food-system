unit RhemAliceFood.Application.SelfService.PairTerminal;

// Tablet (credencial do dispositivo). ASecret volta preenchido só no pareamento.
// APlatform/AModel são metadados opcionais informados pelo navegador (não são credenciais).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TPairTerminal = class(TTableTerminalUseCase)
  public
    function Execute(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
      out ASecret: string): TTerminalIdentity;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TPairTerminal.Execute(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
  out ASecret: string): TTerminalIdentity;
begin
  Result := PairAs(ACode, APlatform, AModel, ARequestId, AOrigin, 'tablet', ASecret);
end;

end.
