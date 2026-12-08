unit RhemAliceFood.Application.Cash.CloseCashSession;

// Caso de uso: CloseCashSession.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Cash.Rules, RhemAliceFood.Application.Cash.Ports,
  RhemAliceFood.Application.Cash.UseCase;

type
  TCloseCashSession = class(TCashUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ACounts: TArray<TCashCount>;
      const ANote: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCashSession;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

function TCloseCashSession.Execute(const AToken, AEstablishmentId, AId: string; const ACounts: TArray<TCashCount>;
  const ANote: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Session: TCashSession;
  Entries: TArray<TCashEntry>;
  Entry: TCashEntry;
  Movement: TCashMovement;
  Count: TCashCount;
  Total: TCashTotal;
  CashMethod: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(Context.Scope.EstablishmentId, LowerCase(AId)) then
      raise ERecordNotFound.Create('not_found');
    Session := Load(Context, AId);
    DemandOwner(Context, Session);
    if Session.Version <> AExpectedVersion then
      raise EVersionConflict.Create('version_conflict');
    if not Session.IsOpen then
      raise ECashConflict.Create('cash_closed');
    // Contagem por forma cadastrada da empresa (inclusive inativa, que pode ter recebido antes).
    for Count in ACounts do
      if not IsCanonicalId(Count.Method) or not FRepository.MethodExists(Session.CompanyId, Count.Method) then
        raise EDomainValidation.Create('invalid_reference:payment_method_id');
    CashMethod := FRepository.CashMethodId(Session.CompanyId);
    if CashMethod = '' then
      raise ECashConflict.Create('cash_method_missing');
    if Length(ANote) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    // CX-03: esperado calculado agora, com a sessão travada (nenhum pagamento entra no meio).
    Entries := nil;
    for Movement in Session.Movements do
    begin
      Entry.Kind := TCashRules.ParseKind(Movement.Kind);
      Entry.Method := Movement.Method;
      Entry.AmountCents := Movement.AmountCents;
      Entries := Entries + [Entry];
    end;
    Session.Totals := TCashRules.Reconcile(TCashRules.Expected(CashMethod, Session.OpeningCents, Entries), ACounts);
    Session.ExpectedCents := 0;
    Session.CountedCents := 0;
    for Total in Session.Totals do
    begin
      Inc(Session.ExpectedCents, Total.ExpectedCents);
      Inc(Session.CountedCents, Total.CountedCents);
    end;
    Session.DifferenceCents := Session.CountedCents - Session.ExpectedCents;
    Session.Status := 'closed';
    Session.ClosedAt := UtcNowText;
    Session.ClosedBy := Context.Identity.UserId;
    Session.ClosingNote := Trim(ANote);
    Session.Version := Session.Version + 1;
    FRepository.Close(Session);
    FRecords.Audit('cash.close', Session.Id, Context);
    Result := Reload(Context, Session.Id);
  except
    on E: ECashRule do
    begin
      Fail(E);
      raise EDomainValidation.Create(E.Message);
    end;
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
