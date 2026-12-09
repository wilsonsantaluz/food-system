unit RhemAliceFood.Desktop.Printing.StationController;

// Configuração desta estação: endereço do servidor (station.ini) e impressora do caixa.

interface

uses
  System.SysUtils;

// Endereço digitado, normalizado ('' = este computador).
function StationTypedUrl(const AText: string): string;
// Consulta /health e devolve a mensagem para o rodapé.
function TestStationServer(const AText: string): string;
// Grava as duas preferências; True quando o servidor mudou.
function SaveStation(const AServerText, APrinter: string): Boolean;

implementation

uses
  System.StrUtils, RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Printing.Preferences;

function StationTypedUrl(const AText: string): string;
begin
  Result := NormalizeServerUrl(AText, TApiHealthClient.PortFromEnvironment);
end;

function TestStationServer(const AText: string): string;
var
  Url: string;
  Answer: THttpResult;
  Transport: IHttpTransport;
begin
  Transport := TNetHttpTransport.Create;
  Url := StationTypedUrl(AText);
  if Url = '' then
    Url := 'http://127.0.0.1:' + IntToStr(TApiHealthClient.PortFromEnvironment);
  try
    Answer := Transport.Get(Url + '/health');
    if Answer.StatusCode = 200 then
    begin
      Result := 'Servidor respondeu em ' + Url + '.';
      // /health é liberado por HTTP, mas o login de outro computador só é aceito por HTTPS (chamado #12).
      if StartsText('http://', Url) and not ContainsText(Url, '://127.0.0.1') and
        not ContainsText(Url, '://localhost') then
        Result := Result + ' Atenção: para entrar neste servidor use o endereço seguro https://IP:8443.';
    end
    else
      Result := Format('O endereço respondeu com o código %d: confira se é o servidor do RhemAlice-Food.',
        [Answer.StatusCode]);
  except
    on E: Exception do
      Result := 'Sem resposta em ' + Url + ': ' + E.Message;
  end;
end;

function SaveStation(const AServerText, APrinter: string): Boolean;
var
  Url: string;
begin
  Url := StationTypedUrl(AServerText);
  Result := Url <> StationServerUrl;
  SaveStationServerUrl(Url);
  SaveStationCashPrinter(APrinter);
end;

end.
