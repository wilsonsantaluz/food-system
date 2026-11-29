program RhemAliceFood.HttpProbe;
{$APPTYPE CONSOLE}
uses
  System.SysUtils,
  RhemAliceFood.Desktop.Http in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Http.pas';
var Client: IHealthClient;
begin
  try
    Client := TApiHealthClient.Create(TApiHealthClient.PortFromEnvironment, TNetHttpTransport.Create);
    WriteLn('Desktop HTTP /health: OK | request ID: ' + Client.Check.RequestId);
  except
    on E: Exception do begin WriteLn(ErrOutput, E.ClassName + ': ' + E.Message); ExitCode := 1; end;
  end;
end.
