unit RhemAliceFood.Application.Cash.AddCashMovement;

// Caso de uso: AddCashMovement.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Rules.Cash, RhemAliceFood.Application.Cash.Ports,
  RhemAliceFood.Application.Cash.UseCase;

type
  TAddCashMovement = class(TCashUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AKind: string; const AAmountCents: Int64;
      const AReason, ARequestId, AOrigin: string): TCashSession;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

function TAddCashMovement.Execute(const AToken, AEstablishmentId, AId, AKind: string; const AAmountCents: Int64;
  const AReason, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Session: TCashSession;
  Movement: TCashMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    // CX-02: só suprimento e sangria entram por aqui (recebimento e troco vêm do pagamento).
    if (AKind <> 'supply') and (AKind <> 'withdrawal') then
      raise EDomainValidation.Create('invalid_field:kind');
    if (AAmountCents <= 0) or (AAmountCents > 100000000) then
      raise EDomainValidation.Create('invalid_field:amount_cents');
    if Length(Trim(AReason)) < 3 then
      raise EDomainValidation.Create('required_field:reason');
    if Length(AReason) > 140 then
      raise EDomainValidation.Create('invalid_field:reason');
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(Context.Scope.EstablishmentId, LowerCase(AId)) then
      raise ERecordNotFound.Create('not_found');
    Session := Load(Context, AId);
    DemandOwner(Context, Session);
    if not Session.IsOpen then
      raise ECashConflict.Create('cash_closed');
    Movement := Default(TCashMovement);
    Movement.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Movement.Kind := AKind;
    // Suprimento e sangria sempre na gaveta (forma 01 da empresa).
    Movement.Method := FRepository.CashMethodId(Session.CompanyId);
    if Movement.Method = '' then
      raise ECashConflict.Create('cash_method_missing');
    Movement.AmountCents := AAmountCents;
    Movement.Reason := Trim(AReason);
    Movement.CreatedBy := Context.Identity.UserId;
    FRepository.InsertMovement(Session.Id, Movement);
    FRepository.Touch(Session.Id, Session.Version + 1);
    FRecords.Audit('cash.' + AKind, Session.Id, Context);
    Result := Reload(Context, Session.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
