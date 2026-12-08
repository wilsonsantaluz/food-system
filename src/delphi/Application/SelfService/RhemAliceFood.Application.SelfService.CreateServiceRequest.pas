unit RhemAliceFood.Application.SelfService.CreateServiceRequest;

// Cria o chamado ou devolve o aberto do mesmo tipo (ACreated=False). AAttendanceId: o que o
// tablet está vendo ('' sem comanda); a conta exige comanda (409 attendance_required).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TCreateServiceRequest = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, AKind, AAttendanceId, ARequestId, AOrigin: string;
      out ACreated: Boolean): TServiceRequest;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TCreateServiceRequest.Execute(const ASecret, AKind, AAttendanceId, ARequestId, AOrigin: string;
  out ACreated: Boolean): TServiceRequest;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Attendance, Current: string;
begin
  ACreated := False;
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_requests_not_configured');
  if not TTerminalRules.ValidRequestKind(AKind) then
    raise EDomainValidation.Create('invalid_field:kind');
  Attendance := LowerCase(AAttendanceId);
  if (Attendance <> '') and not IsCanonicalId(Attendance) then
    raise EDomainValidation.Create('invalid_field:attendance_id');
  Identity_ := BeginTabletIdentity(ASecret);
  try
    if Identity_.TableId = '' then
      raise ETerminalConflict.Create('attendance_required');
    // O terminal fica travado: dois toques simultâneos não criam dois chamados.
    if not FRepository.Lock(Identity_.EstablishmentId, Identity_.TerminalId) then
      raise ETerminalDenied.Create('invalid_terminal');
    Current := FOrders.CurrentTableOrder(Identity_.EstablishmentId, Identity_.TableId);
    if Attendance <> Current then
      raise ETerminalConflict.Create('attendance_changed');
    if (AKind = 'bill') and (Current = '') then
      raise ETerminalConflict.Create('attendance_required');
    if FRepository.FindOpenRequest(Identity_.EstablishmentId, Identity_.TableId, AKind, Result) then
    begin
      FWork.Commit;
      Exit;
    end;
    Request := Default(TServiceRequest);
    Request.Id := NewId;
    Request.CompanyId := Identity_.CompanyId;
    Request.EstablishmentId := Identity_.EstablishmentId;
    Request.TableId := Identity_.TableId;
    Request.TerminalId := Identity_.TerminalId;
    Request.OrderId := Current;
    Request.Kind := AKind;
    Request.Status := 'pending';
    Request.CreatedAt := UtcNowText;
    FRepository.InsertRequest(Request);
    FRepository.AuditTablet('tablet.service_requests.' + AKind, 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, FClock.UnixSeconds);
    if not FRepository.FindRequest(Identity_.EstablishmentId, Request.Id, Result) then
      raise ERecordNotFound.Create('not_found');
    ACreated := True;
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
