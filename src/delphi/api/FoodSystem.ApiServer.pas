unit FoodSystem.ApiServer;

interface

uses
  IdContext,
  IdCustomHTTPServer;

type
  TFoodSystemApiServer = class
  private
    FPort: Word;
    procedure HandleGet(
      AContext: TIdContext;
      ARequestInfo: TIdHTTPRequestInfo;
      AResponseInfo: TIdHTTPResponseInfo);

  public
    constructor Create(const APort: Word);
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  IdHTTPServer;

procedure TFoodSystemApiServer.HandleGet(
  AContext: TIdContext;
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo);
var
  Id: TGUID;
  RequestId: string;
  ErrorBody: TJSONObject;

  procedure WriteError(const AStatus: Integer; const ACode: string);
  begin
    AResponseInfo.ResponseNo := AStatus;
    ErrorBody := TJSONObject.Create;
    try
      ErrorBody.AddPair('error', ACode);
      ErrorBody.AddPair('request_id', RequestId);
      AResponseInfo.ContentText := ErrorBody.ToJSON;
    finally
      ErrorBody.Free;
    end;
  end;
begin
  CreateGUID(Id);
  RequestId := GUIDToString(Id);
  AResponseInfo.ContentType := 'application/json; charset=utf-8';
  AResponseInfo.CustomHeaders.Values['X-Request-ID'] := RequestId;
  AResponseInfo.CustomHeaders.Values['Cache-Control'] := 'no-store';
  try
    if ARequestInfo.Document <> '/health' then
      WriteError(404, 'not_found')
    else if ARequestInfo.Command <> 'GET' then
    begin
      AResponseInfo.CustomHeaders.Values['Allow'] := 'GET';
      WriteError(405, 'method_not_allowed');
    end
    else
    begin
      AResponseInfo.ResponseNo := 200;
      AResponseInfo.ContentText := '{"status":"ok"}';
    end;
  except
    on E: Exception do
    begin
      // Do not log request bodies, credentials, or database contents.
      WriteLn(ErrOutput, RequestId + ' ' + E.ClassName + ': ' + E.Message);
      WriteError(500, 'internal_error');
    end;
  end;
end;

constructor TFoodSystemApiServer.Create(const APort: Word);
begin
  inherited Create;
  if APort = 0 then
    raise EArgumentOutOfRangeException.Create('A porta da API deve estar entre 1 e 65535.');

  FPort := APort;
end;

procedure TFoodSystemApiServer.Run;
var
  HttpServer: TIdHTTPServer;
begin
  HttpServer := TIdHTTPServer.Create(nil);
  try
    HttpServer.Bindings.Add.IP := '127.0.0.1';
    HttpServer.Bindings[0].Port := FPort;
    HttpServer.OnCommandGet := HandleGet;
    HttpServer.OnCommandOther := HandleGet;
    HttpServer.Active := True;
    WriteLn(Format('API local ativa em http://127.0.0.1:%d.', [FPort]));
    WriteLn('Pressione Enter para encerrar.');
    ReadLn;
    HttpServer.Active := False;
  finally
    HttpServer.Free;
  end;
end;

end.
