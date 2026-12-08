unit RhemAliceFood.Application.SelfService.CancelServiceRequest;

// Caso de uso: CancelServiceRequest.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TCancelServiceRequest = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, AId, ARequestId, AOrigin: string): TServiceRequest;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TCancelServiceRequest.Execute(const ASecret, AId, ARequestId, AOrigin: string): TServiceRequest;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Next: string;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    // Chamado de outra mesa (ou filial) não existe para este tablet.
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.LockRequest(Identity_.EstablishmentId, LowerCase(AId)) or
      not FRepository.FindRequest(Identity_.EstablishmentId, LowerCase(AId), Request) or
      (Request.TableId <> Identity_.TableId) then
      raise ERecordNotFound.Create('not_found');
    Next := TTerminalRules.RequestTransition(Request.Status, 'cancel');
    if Next = '' then
      raise ETerminalConflict.Create('service_request_not_pending');
    FRepository.SaveRequestStatus(Request.Id, Next, '', UtcNowText);
    FRepository.AuditTablet('tablet.service_requests.cancel', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, FClock.UnixSeconds);
    if not FRepository.FindRequest(Identity_.EstablishmentId, Request.Id, Result) then
      raise ERecordNotFound.Create('not_found');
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
