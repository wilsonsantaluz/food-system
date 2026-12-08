unit RhemAliceFood.Application.Cash.OpenCashSession;

// Caso de uso: OpenCashSession.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Rules.Cash, RhemAliceFood.Application.Cash.Ports,
  RhemAliceFood.Application.Cash.UseCase;

type
  TOpenCashSession = class(TCashUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AOpeningCents: Int64; const ANote, ARequestId,
      AOrigin: string): TCashSession;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

function TOpenCashSession.Execute(const AToken, AEstablishmentId: string; const AOpeningCents: Int64;
  const ANote, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Session: TCashSession;
  Existing: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    if (AOpeningCents < 0) or (AOpeningCents > 100000000) then
      raise EDomainValidation.Create('invalid_field:opening_cents');
    if Length(ANote) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    // CX-04: um caixa aberto por operador (o índice único garante sob concorrência).
    if FRepository.FindOpen(Context.Scope.EstablishmentId, Context.Identity.UserId, Existing) then
      raise ECashConflict.Create('cash_already_open');
    Session := Default(TCashSession);
    Session.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Session.CompanyId := Context.Scope.CompanyId;
    Session.EstablishmentId := Context.Scope.EstablishmentId;
    Session.OperatorId := Context.Identity.UserId;
    Session.BusinessDate := LocalBusinessDate;
    Session.Status := 'open';
    Session.OpenedAt := UtcNowText;
    Session.OpeningCents := AOpeningCents;
    Session.OpeningNote := Trim(ANote);
    Session.Version := 1;
    FRepository.Insert(Session);
    FRecords.Audit('cash.open', Session.Id, Context);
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
