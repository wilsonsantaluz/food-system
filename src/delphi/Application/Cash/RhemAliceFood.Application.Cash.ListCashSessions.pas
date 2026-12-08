unit RhemAliceFood.Application.Cash.ListCashSessions;

// Caso de uso: ListCashSessions.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Rules.Cash, RhemAliceFood.Application.Cash.Ports,
  RhemAliceFood.Application.Cash.UseCase;

type
  TListCashSessions = class(TCashUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ABusinessDate, ARequestId, AOrigin: string): TArray<TCashSession>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

function ValidDate(const AText: string): Boolean;
var
  Value: TDateTime;
  Settings: TFormatSettings;
begin
  if (Length(AText) <> 10) or (AText[5] <> '-') or (AText[8] <> '-') then
    Exit(False);
  Settings := TFormatSettings.Invariant;
  Settings.DateSeparator := '-';
  Settings.ShortDateFormat := 'yyyy-mm-dd';
  Result := TryStrToDate(AText, Value, Settings);
end;

function TListCashSessions.Execute(const AToken, AEstablishmentId, ABusinessDate, ARequestId,
  AOrigin: string): TArray<TCashSession>;
var
  Context: TAccessContext;
  Date: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.manage', ARequestId, AOrigin);
  try
    Date := ABusinessDate;
    if Date = '' then
      Date := LocalBusinessDate
    else if not ValidDate(Date) then
      raise EDomainValidation.Create('invalid_field:date');
    Result := FRepository.List(Context.Scope.EstablishmentId, Date);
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
