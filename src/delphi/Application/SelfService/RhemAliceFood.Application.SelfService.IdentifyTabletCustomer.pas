unit RhemAliceFood.Application.SelfService.IdentifyTabletCustomer;

// Fase 9.9: CPF opcional na abertura. Resultado mínimo (sem nome, saldo ou endereço);
// CPF desconhecido devolve False e o consumidor segue sem identificação.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TIdentifyTabletCustomer = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, ACpf, ARequestId, AOrigin: string): Boolean;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TIdentifyTabletCustomer.Execute(const ASecret, ACpf, ARequestId, AOrigin: string): Boolean;
const
  CustomerKey = 'tablet.cpf';
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
  Order: TOrder;
  Contact: TCustomerContact;
  Digits, Now, AttemptKey: string;
  C: Char;
  Unix: Int64;
  Attempt: TLoginAttempt;
begin
  Result := False;
  FWork.BeginTransaction;
  try
    Unix := FClock.UnixSeconds;
    Now := UtcNowText;
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.FindActiveSession(Identity_.TerminalId, Session) then
      raise ETerminalConflict.Create('attendance_required');
    // Limite por terminal e IP: o CPF não vira oráculo de cadastro.
    AttemptKey := CustomerKey + ':' + Identity_.TerminalId;
    Attempt := FRepository.ReadAttempt(AttemptKey, AOrigin);
    if Attempt.BlockedUntil > Unix then
    begin
      FRepository.AuditTablet('tablet.customer', 'limited', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
      raise EAttendanceThrottled.Create(Attempt.BlockedUntil - Unix);
    end;
    if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
    begin
      Attempt.WindowStart := Unix;
      Attempt.Failures := 0;
      Attempt.BlockedUntil := 0;
    end;
    Digits := '';
    for C in ACpf do
      if CharInSet(C, ['0'..'9']) then
        Digits := Digits + C;
    if (Length(Digits) <> 11) or not TOrderRules.ValidCustomerDocument(Digits) then
    begin
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, AOrigin, Attempt);
      FRepository.AuditTablet('tablet.customer', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
      FWork.Commit;
      raise EDomainValidation.Create('invalid_field:cpf');
    end;
    if not FRepository.FindCustomerByDocument(Identity_.CompanyId, Digits, Contact) then
    begin
      // CPF desconhecido: segue sem identificação, sem criar cadastro fictício.
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, AOrigin, Attempt);
      // outcome aceito pelo CHECK da auditoria; o código do CPF desconhecido não é registrado.
      FRepository.AuditTablet('tablet.customer', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
      FWork.Commit;
      Exit;
    end;
    FRepository.ClearAttempt(AttemptKey, AOrigin);
    if (FOrders = nil) or not FOrders.Lock(Identity_.EstablishmentId, Session.OrderId) or
      not FOrders.Find(Identity_.EstablishmentId, Session.OrderId, False, Order) then
      raise EOrderConflict.Create('attendance_changed');
    if (Order.TableId <> Session.TableId) or (Order.Status <> osOpen) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.CustomerId <> '' then
    begin
      if not SameText(Order.CustomerId, Contact.Id) then
        raise ETerminalConflict.Create('customer_locked');
    end
    else
    begin
      // CRM: o CPF do cliente não altera o CPF da nota fiscal (customer_document).
      Order.CustomerId := Contact.Id;
      Order.CustomerName := Contact.Name;
      Order.CustomerPhone := Contact.Phone;
      Inc(Order.Version);
      FOrders.Update(Order);
    end;
    Result := True;
    FRepository.AuditTablet('tablet.customer', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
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
