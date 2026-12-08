unit RhemAliceFood.Api.Core.Errors;

// Cada feature registra como as próprias exceções viram resposta HTTP. O registro acontece na
// inicialização das units (antes de o servidor aceitar requisições) e depois é só leitura.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Application.Core.ServerLog;

type
  TErrorReply = record
    Request: THorseRequest;
    Response: THorseResponse;
    RequestId: string;
    Log: IServerLog;
    procedure Fail(const AStatus: Integer; const ACode: string);
    procedure FailAndRetry(const AStatus: Integer; const ACode: string; const ASeconds: Integer);
  end;

  // Devolve False quando a exceção não é dela.
  TErrorHandler = function(const E: Exception; const AReply: TErrorReply): Boolean;

procedure RegisterErrorHandler(const AHandler: TErrorHandler);
function HandleFeatureError(const E: Exception; const AReply: TErrorReply): Boolean;

implementation

uses
  RhemAliceFood.Api.Core.Http;

var
  Handlers: TArray<TErrorHandler>;

procedure TErrorReply.Fail(const AStatus: Integer; const ACode: string);
begin
  WriteError(Response, AStatus, ACode, RequestId);
end;

procedure TErrorReply.FailAndRetry(const AStatus: Integer; const ACode: string; const ASeconds: Integer);
begin
  Response.AddHeader('Retry-After', IntToStr(ASeconds));
  Fail(AStatus, ACode);
end;

procedure RegisterErrorHandler(const AHandler: TErrorHandler);
begin
  SetLength(Handlers, Length(Handlers) + 1);
  Handlers[High(Handlers)] := AHandler;
end;

function HandleFeatureError(const E: Exception; const AReply: TErrorReply): Boolean;
var
  Handler: TErrorHandler;
begin
  for Handler in Handlers do
    if Handler(E, AReply) then
      Exit(True);
  Result := False;
end;

end.
