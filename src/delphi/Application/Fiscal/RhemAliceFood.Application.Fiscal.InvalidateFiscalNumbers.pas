unit RhemAliceFood.Application.Fiscal.InvalidateFiscalNumbers;

// Caso de uso: InvalidateFiscalNumbers.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TInvalidateFiscalNumbers = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const ASeries, AFirst, ALast: Integer;
      const AReason, ARequestId, AOrigin: string): TFiscalInvalidation;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TInvalidateFiscalNumbers.Execute(const AToken, AEstablishmentId: string; const ASeries, AFirst,
  ALast: Integer; const AReason, ARequestId, AOrigin: string): TFiscalInvalidation;
var
  Context: TAccessContext;
  Settings: TFiscalSettings;
  Cnpj: string;
  Pfx, Password, Csc: TBytes;
  Creds: TFiscalCredentials;
  Reply: TFiscalReply;
  Environment: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.cancel', ARequestId, AOrigin);
  try
    try
      TFiscalRules.CheckJustification(AReason);
    except
      on E: EFiscalRule do raise EDomainValidation.Create(E.Message);
    end;
    if (ASeries < 0) or (ASeries > 999) then raise EDomainValidation.Create('invalid_field:series');
    if (AFirst < 1) or (ALast < AFirst) or (ALast > 999999999) or (ALast - AFirst > 9999) then
      raise EDomainValidation.Create('invalid_field:last_number');
    LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    if Settings.Production then Environment := 1 else Environment := 2;
    // Nota autorizada, em contingência ou pendente não se inutiliza (só números perdidos/rejeitados).
    if FRepository.NumbersInUse(Context.Scope.EstablishmentId, ASeries, AFirst, ALast, Environment) > 0 then
      raise EOrderConflict.Create('numbers_in_use');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  Creds := Credentials(Pfx, Password, Csc);
  try
    Reply := FProvider.InvalidateNfce(Settings, Creds, Cnpj, ASeries, AFirst, ALast, Trim(AReason));
  finally
    Wipe(Creds);
  end;
  Result := Default(TFiscalInvalidation);
  Result.Id := NewId;
  Result.Series := ASeries;
  Result.FirstNumber := AFirst;
  Result.LastNumber := ALast;
  Result.Environment := Environment;
  Result.Reason := Trim(AReason);
  Result.StatusCode := Reply.Code;
  Result.StatusReason := Copy(Reply.Reason, 1, 255);
  Result.Protocol := Reply.Protocol;
  if Reply.Code = 102 then Result.Status := 'authorized' else Result.Status := 'rejected';
  Result.CreatedAt := UtcNowText;
  FWork.BeginTransaction;
  try
    FRepository.InsertInvalidation(Context.Scope.CompanyId, Context.Scope.EstablishmentId, Result,
      Context.Identity.UserId);
    FRecords.Audit('fiscal.invalidate', Result.Id, Context);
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
