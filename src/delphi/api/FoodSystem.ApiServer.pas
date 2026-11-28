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
  IdHTTPServer;

procedure TFoodSystemApiServer.HandleGet(
  AContext: TIdContext;
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo);
begin
  if (ARequestInfo.Command = 'GET') and
    (ARequestInfo.Document = '/health') then
  begin
    AResponseInfo.ResponseNo := 200;
    AResponseInfo.ContentType := 'application/json; charset=utf-8';
    AResponseInfo.ContentText := '{"status":"ok"}';
    Exit;
  end;

  AResponseInfo.ResponseNo := 404;
  AResponseInfo.ContentType := 'application/json; charset=utf-8';
  AResponseInfo.ContentText := '{"error":"not_found"}';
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
