unit RhemAliceFood.Api.Orders.Errors;

// Exceções da feature Orders no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Api.SelfService.Controller;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is ETabletLineRejected then
    // Linha do carrinho recusada; o tablet aponta o item pelo índice.
    WriteTabletLineError(AReply.Response, E.Message, ETabletLineRejected(E).Index, AReply.RequestId)
  else if E is EOrderConflict then AReply.Fail(409, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
