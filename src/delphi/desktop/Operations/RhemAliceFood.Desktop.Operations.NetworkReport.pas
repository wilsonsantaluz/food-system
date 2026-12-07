unit RhemAliceFood.Desktop.Operations.NetworkReport;

// Tradução do diagnóstico de implantação (GET .../deployment). A API decide as pendências.

interface

uses
  System.SysUtils, System.JSON;

const
  ToneOk = 'success';
  ToneWarning = 'warning';
  ToneDanger = 'danger';
  ToneNeutral = 'neutral';

// Pendência (código estável da API) em português, com a ação sugerida.
function NetworkIssueText(const ACode: string): string;
// Linhas da grade (item, situação, tom, detalhe). O chamador é dono.
function NetworkStatusRows(const AReport: TJSONObject): TJSONArray;
// Endereços /setup do relatório e a porta HTTP.
function SetupAddresses(const AReport: TJSONObject; out AHttpPort: Integer): TArray<string>;
// Certificado da CA pelo mesmo host escolhido, sempre por HTTP.
function CaCertificateUrl(const ASetupUrl: string; const AHttpPort: Integer): string;
// /health na raiz do endereço escolhido.
function HealthUrl(const ASetupUrl: string): string;
// Testa o endereço a partir desta máquina e devolve a mensagem.
function TestAddress(const ASetupUrl: string): string;

implementation

uses
  System.Generics.Collections, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Http;

function NetworkIssueText(const ACode: string): string;
begin
  if ACode = 'loopback_only' then
    Result := 'O servidor só atende este computador (Bind=127.0.0.1). Rode o instalador (install-server.ps1).'
  else if ACode = 'no_network_address' then
    Result := 'Nenhum endereço de rede local encontrado. Confira o cabo/Wi-Fi do servidor.'
  else if ACode = 'web_not_published' then
    Result := 'O aplicativo dos tablets não está publicado (pasta web). Rode publish-web.ps1.'
  else if ACode = 'https_disabled' then
    Result := 'HTTPS desligado: os tablets não instalam o aplicativo. Rode o instalador.'
  else if ACode = 'certificate_not_bound' then
    Result := 'Nenhum certificado associado à porta HTTPS. Rode o instalador novamente.'
  else if ACode = 'certificate_not_found' then
    Result := 'O certificado associado à porta HTTPS não existe mais. Rode o instalador novamente.'
  else if ACode = 'certificate_expired' then
    Result := 'O certificado HTTPS venceu. Rode o instalador para gerar outro.'
  else if ACode = 'certificate_expiring' then
    Result := 'O certificado HTTPS vence em menos de 30 dias. Rode o instalador para renovar.'
  else if ACode = 'firewall_http_closed' then
    Result := 'O firewall não libera a porta HTTP nesta rede.'
  else if ACode = 'firewall_https_closed' then
    Result := 'O firewall não libera a porta HTTPS nesta rede.'
  else if ACode = 'ca_certificate_missing' then
    Result := 'Sem CA interna para os tablets (normal com certificado de domínio próprio).'
  else if ACode = 'tablet_http_allowed' then
    Result := 'TabletAllowHttp=true: tablets aceitos por HTTP. Use só em testes.'
  else
    Result := ACode;
end;

function NetworkStatusRows(const AReport: TJSONObject): TJSONArray;

  function Obj(const AName: string): TJSONObject;
  var V: TJSONValue;
  begin
    Result := nil;
    if AReport = nil then Exit;
    V := AReport.GetValue(AName);
    if V is TJSONObject then Result := TJSONObject(V);
  end;

  procedure Add(const AId, AItem, AStatus, ATone, ADetail: string);
  begin
    Result.AddElement(TJSONObject.Create.AddPair('id', AId).AddPair('item', AItem)
      .AddPair('status_label', AStatus).AddPair('tone', ATone).AddPair('detail', ADetail));
  end;

var
  Service, Https, Certificate, Web, Firewall, Ca: TJSONObject;
  Addresses: TJSONArray;
  Value: TJSONValue;
  State, Detail, Text: string;
  Days: Int64;
begin
  Result := TJSONArray.Create;
  Service := Obj('service');
  if Service = nil then
    Exit;
  State := JsonText(Service, 'state');
  if State = 'running' then
    Add('service', 'Serviço do Windows', 'Em execução', ToneOk, JsonText(Service, 'name'))
  else if JsonBool(Service, 'installed') then
    Add('service', 'Serviço do Windows', 'Parado', ToneWarning, JsonText(Service, 'name') + ' (' + State + ')')
  else
    Add('service', 'Serviço do Windows', 'Não instalado', ToneWarning,
      'Servidor rodando como ' + JsonText(Obj('server'), 'process') + '; não volta sozinho após reiniciar.');

  if Obj('http') <> nil then
    Add('http', 'Porta HTTP', IntToStr(JsonInt(Obj('http'), 'port')), ToneNeutral,
      'Escuta em ' + JsonText(Obj('http'), 'bind'));

  Https := Obj('https');
  if (Https <> nil) and JsonBool(Https, 'enabled') then
    Add('https', 'Porta HTTPS', IntToStr(JsonInt(Https, 'port')), ToneOk, 'HTTPS nativo do Windows (HTTP.sys)')
  else
    Add('https', 'Porta HTTPS', 'Desligada', ToneDanger, 'Sem HTTPS os tablets não instalam o aplicativo.');

  Value := nil;
  if Https <> nil then Value := Https.GetValue('certificate');
  if (Value is TJSONObject) then
  begin
    Certificate := TJSONObject(Value);
    Days := JsonInt(Certificate, 'days_left');
    Detail := JsonText(Certificate, 'subject') + ' · emitido por ' + JsonText(Certificate, 'issuer');
    if not JsonBool(Certificate, 'found') then
      Add('certificate', 'Certificado HTTPS', 'Não encontrado', ToneDanger, JsonText(Certificate, 'thumbprint'))
    else if Days < 0 then
      Add('certificate', 'Certificado HTTPS', 'Vencido', ToneDanger, Detail)
    else if Days <= 30 then
      Add('certificate', 'Certificado HTTPS', Format('Vence em %d dias', [Days]), ToneWarning, Detail)
    else
      Add('certificate', 'Certificado HTTPS', 'Válido', ToneOk,
        Detail + ' · até ' + LocalDateTimeText(JsonText(Certificate, 'not_after')));
  end
  else if (Https <> nil) and JsonBool(Https, 'enabled') then
    Add('certificate', 'Certificado HTTPS', 'Não associado', ToneDanger, 'Rode o instalador (netsh http sslcert).');

  Web := Obj('web');
  if (Web <> nil) and JsonBool(Web, 'published') then
    Add('web', 'Aplicativo dos tablets', 'Publicado', ToneOk,
      'Atualizado em ' + LocalDateTimeText(JsonText(Web, 'updated_at')) + ' · ' + JsonText(Web, 'root'))
  else
    Add('web', 'Aplicativo dos tablets', 'Não publicado', ToneDanger,
      'Pasta web sem index.html, manifesto ou sw.js: ' + JsonText(Web, 'root'));

  Firewall := Obj('firewall');
  if (Firewall = nil) or not JsonBool(Firewall, 'checked') then
    Add('firewall', 'Firewall do Windows', 'Não verificado', ToneNeutral, 'Sem acesso às regras do firewall.')
  else if JsonBool(Firewall, 'http_open') and (not JsonBool(Https, 'enabled') or JsonBool(Firewall, 'https_open')) then
    Add('firewall', 'Firewall do Windows', 'Liberado', ToneOk, 'Regras de entrada para as portas do servidor.')
  else
    Add('firewall', 'Firewall do Windows', 'Bloqueado', ToneDanger, 'Falta regra de entrada para a porta HTTP ou HTTPS.');

  Addresses := nil;
  if AReport.GetValue('addresses') is TJSONArray then
    Addresses := TJSONArray(AReport.GetValue('addresses'));
  Text := '';
  if Addresses = nil then Exit;
  for Value in Addresses do
    if Text = '' then Text := Value.Value else Text := Text + ', ' + Value.Value;
  if Text = '' then
    Add('addresses', 'Endereços de rede', 'Nenhum', ToneDanger, 'Servidor sem IPv4 na rede local.')
  else
    Add('addresses', 'Endereços de rede', IntToStr(Addresses.Count), ToneNeutral,
      Text + ' · ' + JsonText(Obj('server'), 'host_name'));

  Ca := Obj('ca_certificate');
  if (Ca <> nil) and JsonBool(Ca, 'available') then
    Add('ca', 'CA interna (tablets)', 'Disponível', ToneOk, JsonText(Ca, 'url'))
  else
    Add('ca', 'CA interna (tablets)', 'Ausente', ToneNeutral, 'Sem CA interna (certificado de domínio próprio).');
end;

function SetupAddresses(const AReport: TJSONObject; out AHttpPort: Integer): TArray<string>;
var
  Value: TJSONValue;
  Url: string;
  I: Integer;
begin
  Result := [];
  AHttpPort := 0;
  if AReport.GetValue('http') is TJSONObject then
    AHttpPort := JsonInt(TJSONObject(AReport.GetValue('http')), 'port');
  // O endereço principal é o HTTP /setup: o aparelho escolhe plataforma e etapa no assistente.
  if AReport.GetValue('setup_urls') is TJSONArray then
  begin
    for Value in TJSONArray(AReport.GetValue('setup_urls')) do
      Result := Result + [Value.Value];
    Exit;
  end;
  // Servidores anteriores à 9.9 não enviam setup_urls: deriva do endereço dos tablets.
  if not (AReport.GetValue('tablet_urls') is TJSONArray) or (AHttpPort <= 0) then
    Exit;
  for Value in TJSONArray(AReport.GetValue('tablet_urls')) do
  begin
    Url := Value.Value;
    I := Pos('://', Url);
    if I > 0 then
    begin
      I := Pos('/', Url, I + 3);
      if I > 0 then Url := Copy(Url, 1, I - 1);
    end;
    Url := StringReplace(Url, 'https://', 'http://', [rfIgnoreCase]);
    // Remove a porta HTTPS e usa a HTTP do diagnóstico.
    I := LastDelimiter(':', Url);
    if I > 7 then Url := Copy(Url, 1, I - 1);
    Result := Result + [Url + ':' + IntToStr(AHttpPort) + '/setup'];
  end;
end;

function CaCertificateUrl(const ASetupUrl: string; const AHttpPort: Integer): string;
var
  Host: string;
  Stop: Integer;
begin
  Host := Copy(ASetupUrl, Pos('://', ASetupUrl) + 3, MaxInt);
  Stop := Pos('/', Host);
  if Stop > 0 then Host := Copy(Host, 1, Stop - 1);
  Stop := LastDelimiter(':', Host);
  if (Stop > 0) and not Host.EndsWith(']') then Host := Copy(Host, 1, Stop - 1);
  Result := Format('http://%s:%d/rhemalice-food-ca.crt', [Host, AHttpPort]);
end;

function HealthUrl(const ASetupUrl: string): string;
var
  Start, Stop: Integer;
begin
  Result := ASetupUrl;
  Start := Pos('://', Result) + 3;
  Stop := Pos('/', Result, Start);
  if Stop > 0 then
    Result := Copy(Result, 1, Stop - 1);
  Result := Result + '/health';
end;

function TestAddress(const ASetupUrl: string): string;
var
  Url: string;
  Answer: THttpResult;
  Transport: IHttpTransport;
begin
  Url := HealthUrl(ASetupUrl);
  Transport := TNetHttpTransport.Create;
  try
    Answer := Transport.Get(Url);
    if Answer.StatusCode = 200 then
      Result := 'Conexão segura confirmada em ' + Url + ' (certificado confiável neste computador).'
    else
      Result := Format('O endereço respondeu com o código %d.', [Answer.StatusCode]);
  except
    on E: Exception do
      Result := 'Falha em ' + Url + ': ' + E.Message;
  end;
end;

end.
