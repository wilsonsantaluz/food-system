unit RhemAliceFood.Application.SelfService.ListTabletRequests;

// Fase 9.5 (tablet): chamados abertos da mesa no atendimento atual (ou sem comanda).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TListTabletRequests = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, ARequestId, AOrigin: string): TArray<TServiceRequest>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

{ Fase 9.5: chamados da mesa }

function TListTabletRequests.Execute(const ASecret, ARequestId, AOrigin: string): TArray<TServiceRequest>;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Current: string;
begin
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_requests_not_configured');
  Identity_ := BeginTabletIdentity(ASecret);
  try
    // Fase 9.7: sem sessão de mesa não há chamado; a tela de início cuida do garçom.
    if Identity_.TableId = '' then
    begin
      FWork.Commit;
      Exit;
    end;
    // Só os do atendimento atual (ou feitos sem comanda): o chamado de um atendimento encerrado não
    // aparece para a próxima pessoa da mesa, mas continua na lista do funcionário até ser resolvido.
    Current := FOrders.CurrentTableOrder(Identity_.EstablishmentId, Identity_.TableId);
    Result := nil;
    for Request in FRepository.ListRequests(Identity_.EstablishmentId, Identity_.TableId, True) do
      if (Request.OrderId = '') or (Request.OrderId = Current) then
        Result := Result + [Request];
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
