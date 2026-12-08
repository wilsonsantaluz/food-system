unit RhemAliceFood.Application.SelfService.AuthorizeDeployment;

// Fase 9.6: o diagnóstico de implantação (rede, HTTPS, endereço dos tablets) exige terminals.read.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TAuthorizeDeployment = class(TTableTerminalUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

procedure TAuthorizeDeployment.Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string);
begin
  Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
  try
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
