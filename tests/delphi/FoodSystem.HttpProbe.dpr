program FoodSystem.HttpProbe;
{$APPTYPE CONSOLE}
uses
  System.SysUtils,
  FoodSystem.Desktop.Http in '..\..\src\delphi\desktop\FoodSystem.Desktop.Http.pas';
var Client: IHealthClient;
begin
  try
    Client := TApiHealthClient.Create(TApiHealthClient.PortFromEnvironment, TNetHttpTransport.Create);
    WriteLn('Desktop HTTP /health: OK | request ID: ' + Client.Check.RequestId);
  except
    on E: Exception do begin WriteLn(ErrOutput, E.ClassName + ': ' + E.Message); ExitCode := 1; end;
  end;
end.
