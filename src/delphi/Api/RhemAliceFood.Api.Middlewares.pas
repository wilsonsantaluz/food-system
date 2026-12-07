unit RhemAliceFood.Api.Middlewares;

// Pipeline HTTP sobre o Horse (equivalente ao app.Use... do ASP.NET Core). Ordem:
//   1. Context   — contexto da requisição (Request ID, IP) e cabeçalhos comuns;
//   2. Errors    — exceções → {"error","request_id"} com o status do contrato;
//   3. Limits    — corpo por Content-Length (16 KiB; upload de imagem 720 000 B), sem
//                  Transfer-Encoding nem cabeçalhos de override de método;
//   4. Security  — Host permitido (DNS rebinding) e Origin/CORS configuráveis;
//   5. Static    — build do React (SPA) fora de /v1 e /health, quando WebRoot configurado; o
//                  certificado da CA interna (/rhemalice-food-ca.crt) e, com HTTPS ligado, o
//                  redirecionamento das páginas pedidas por HTTP na rede para a porta HTTPS;
//   6. Scope     — factories dos serviços da requisição (Composition Root).
// Finish (hook OnResponse) põe 404/405 do roteador no envelope JSON e grava a linha de log.
// Nenhum middleware contém regra de negócio. Autenticação, autorização e auditoria seguem
// nos serviços de aplicação, na mesma transação curta (ADR-0013).

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Application.Interfaces.ServerLog;

type
  TApiPolicy = record
    Port: Word;
    HttpsPort: Word; // 0 = sem HTTPS nativo
    AllowedHosts: TArray<string>;
    AllowedOrigins: TArray<string>;
    WebRoot: string;
    CaCertificateFile: string;
    TrustProxy: Boolean;
    EstablishmentName: string;
    InstallationId: string;
    ServerIp: string;
    PublicHost: string;
  end;

  TScopeRegistrar = reference to procedure(const ARequest: THorseRequest);

  TApiPipeline = class
  private
    FPolicy: TApiPolicy;
    FLog: IServerLog;
    FScope: TScopeRegistrar;
    function RemoteIp(const ARequest: THorseRequest): string;
    function IsApiPath(const APath: string): Boolean;
    function HostAllowed(const AHost: string): Boolean;
    function OriginAllowed(const ARequest: THorseRequest; const AOrigin: string; out ACrossOrigin: Boolean): Boolean;
    procedure HandleException(const E: Exception; const ARequest: THorseRequest; const AResponse: THorseResponse);
  public
    constructor Create(const APolicy: TApiPolicy; const ALog: IServerLog; const AScope: TScopeRegistrar);
    procedure Context(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Errors(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Limits(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Security(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure StaticFiles(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Scope(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    // Hook OnResponse do Horse: roda após toda a cadeia (inclusive o 404/405 do roteador).
    procedure Finish(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    // Registra os middlewares acima no Horse, na ordem documentada.
    procedure Install;
  end;

const
  CaCertificatePath = '/rhemalice-food-ca.crt';
  DeviceSetupPath = '/setup';
  MobileConfigPath = '/setup/rhemalice-food-ca.mobileconfig';
  MobileConfigMediaType = 'application/x-apple-aspen-config';

// Tipo de conteúdo dos arquivos publicados (independente da tabela MIME do Horse).
function StaticMediaType(const AExtension: string): string;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  Winapi.Windows, System.IOUtils, System.StrUtils, System.Hash, System.NetEncoding,
  FireDAC.Stan.Error, FireDAC.Stan.Intf,
  RhemAliceFood.Api.Core.HttpSys,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Organization,
  RhemAliceFood.Application.Services.Records, RhemAliceFood.Api.Common,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Organization.Controller,
  RhemAliceFood.Api.Fiscal.Controller, RhemAliceFood.Application.Services.FiscalSettings,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Application.Services.FiscalDocuments,
  RhemAliceFood.Application.Services.Cash, RhemAliceFood.Application.Services.TableTerminals,
  RhemAliceFood.Application.Services.Production, RhemAliceFood.Domain.Rules.Production,
  RhemAliceFood.Application.Services.PublicPanel, RhemAliceFood.Api.SelfService.Controller;

function StaticMediaType(const AExtension: string): string;
var
  Extension: string;
begin
  Extension := LowerCase(AExtension);
  if (Extension = '.js') or (Extension = '.mjs') then Result := 'text/javascript; charset=utf-8'
  else if Extension = '.css' then Result := 'text/css; charset=utf-8'
  else if Extension = '.html' then Result := 'text/html; charset=utf-8'
  else if Extension = '.webmanifest' then Result := 'application/manifest+json'
  else if (Extension = '.json') or (Extension = '.map') then Result := 'application/json'
  else if Extension = '.svg' then Result := 'image/svg+xml'
  else if Extension = '.png' then Result := 'image/png'
  else if (Extension = '.jpg') or (Extension = '.jpeg') then Result := 'image/jpeg'
  else if Extension = '.webp' then Result := 'image/webp'
  else if Extension = '.ico' then Result := 'image/x-icon'
  else if Extension = '.woff2' then Result := 'font/woff2'
  else if Extension = '.woff' then Result := 'font/woff'
  else if Extension = '.txt' then Result := 'text/plain; charset=utf-8'
  else if Extension = '.crt' then Result := 'application/x-x509-ca-cert'
  else Result := 'application/octet-stream';
end;

function HtmlEscape(const AText: string): string;
begin
  Result := AText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
    .Replace('"', '&quot;').Replace('''', '&#39;');
end;

function FileSha256Fingerprint(const APath: string): string;
var
  Hex: string;
  I: Integer;
begin
  Result := '';
  if not TFile.Exists(APath) then
    Exit;
  Hex := UpperCase(THashSHA2.GetHashStringFromFile(APath));
  for I := 1 to Length(Hex) do
  begin
    if (I > 1) and Odd(I) then
      Result := Result + ':';
    Result := Result + Hex[I];
  end;
end;

function SetupHost(const APolicy: TApiPolicy; const ARequestHost: string): string;
var
  Host: string;
  Separator: Integer;
begin
  if APolicy.ServerIp <> '' then
    Exit(APolicy.ServerIp);
  Host := ARequestHost;
  Separator := Host.LastIndexOf(':');
  if (Separator >= 0) and not Host.EndsWith(']') then
    Host := Host.Substring(0, Separator);
  if (Host = '') or (Host = '127.0.0.1') or (Host = '::1') then
    Host := APolicy.PublicHost;
  if Host = '' then
    Host := 'localhost';
  Result := Host;
end;

function NormalizePlatform(const APlatform: string): string;
begin
  Result := LowerCase(Trim(APlatform));
  if (Result = 'ios') or (Result = 'iphone') or (Result = 'ipad') then
    Result := 'ios'
  else if Result = 'windows' then
    Result := 'windows'
  else
    Result := 'android';
end;

function PlatformFromAgent(const AUserAgent: string): string;
begin
  if (Pos('iPhone', AUserAgent) > 0) or (Pos('iPad', AUserAgent) > 0) or (Pos('iPod', AUserAgent) > 0) then
    Result := 'ios'
  else if Pos('Windows', AUserAgent) > 0 then
    Result := 'windows'
  else
    Result := 'android';
end;

function HostForUrl(const AHost: string): string;
begin
  Result := AHost;
  if (Pos(':', Result) > 0) and not Result.StartsWith('[') then
    Result := '[' + Result + ']';
end;

function DeviceSetupPage(const APolicy: TApiPolicy; const AHost, APlatform: string;
  const AStep: Integer; const ASecure: Boolean): string;
var
  Name, Platform, PlatformLabel, UrlHost, HttpsBase, HttpBase, HttpsUrl, Fingerprint: string;
  Content, Steps, NextButton, BackButton, CertButton, PlatformLinks, Security: string;
  Step: Integer;

  function Chip(const AKey, ALabel: string): string;
  begin
    if Platform = AKey then
      Result := '<a class="chip active" href="?platform=' + AKey + '&step=1">' + ALabel + '</a>'
    else
      Result := '<a class="chip" href="?platform=' + AKey + '&step=1">' + ALabel + '</a>';
  end;

  function ProgressBars(const AActive: Integer): string;
  var
    I: Integer;
  begin
    Result := '';
    for I := 1 to 3 do
      if I <= AActive then
        Result := Result + '<span class="active"></span>'
      else
        Result := Result + '<span></span>';
  end;

begin
  Platform := NormalizePlatform(APlatform);
  if Platform = 'ios' then PlatformLabel := 'iPhone / iPad'
  else if Platform = 'windows' then PlatformLabel := 'Windows'
  else PlatformLabel := 'Android';
  Step := AStep;
  if (Step < 1) or (Step > 3) then
    Step := 1;
  Name := HtmlEscape(APolicy.EstablishmentName);
  if Name = '' then Name := 'RhemAlice-Food';
  UrlHost := HostForUrl(AHost);
  HttpsBase := Format('https://%s:%d', [UrlHost, APolicy.HttpsPort]);
  HttpBase := Format('http://%s:%d', [UrlHost, APolicy.Port]);
  HttpsUrl := HttpsBase + '/tablet/menu';
  Fingerprint := HtmlEscape(FileSha256Fingerprint(APolicy.CaCertificateFile));
  PlatformLinks := Chip('android', 'Android') + Chip('ios', 'iPhone / iPad') + Chip('windows', 'Windows');

  if Fingerprint = '' then
    CertButton := '<p class="note">Esta instalação usa um certificado público já confiável; não há CA local para instalar.</p>'
  else if Platform = 'ios' then
    CertButton := '<a class="button" href="' + MobileConfigPath + '">Baixar perfil de segurança</a>'
  else
    CertButton := '<a class="button" href="' + CaCertificatePath + '">Baixar certificado de segurança</a>';

  if Step = 1 then
  begin
    if Platform = 'android' then
    begin
      Content := '<div class="center"><svg class="shield" viewBox="0 0 24 24" width="56" height="56" ' +
        'aria-hidden="true"><path d="M12 2l8 3v6c0 5-3.4 8.7-8 11-4.6-2.3-8-6-8-11V5l8-3z" ' +
        'fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/>' +
        '<path d="M8 12l3 3 5-6" fill="none" stroke="currentColor" stroke-width="2" ' +
        'stroke-linecap="round" stroke-linejoin="round"/></svg><h1>Instale o certificado</h1>' +
        '<p>Faça isso uma única vez para acessar o sistema pela rede do restaurante.</p></div>' +
        CertButton +
        '<div class="card"><strong>Como instalar no Android</strong><ol>' +
        '<li>Toque em <strong>Baixar certificado</strong> acima.</li>' +
        '<li>Abra as configurações de segurança do aparelho e procure <strong>Instalar certificado</strong> ou ' +
        '<strong>Instalar certificado de CA</strong>.</li>' +
        '<li>Escolha o arquivo baixado e confirme.</li></ol>' +
        '<p class="note">O caminho muda conforme o fabricante e a versão do Android.</p>' +
        '<details><summary>Samsung</summary><p>Configurações &gt; Segurança e privacidade &gt; Mais configurações ' +
        'de segurança &gt; Instalar certificados &gt; Certificado de CA.</p></details>' +
        '<details><summary>Xiaomi, Redmi e POCO</summary><p>Configurações &gt; Senhas e segurança &gt; Privacidade ' +
        '&gt; Instalar certificado &gt; Certificado de CA.</p></details>' +
        '<details><summary>Motorola</summary><p>Configurações &gt; Segurança &gt; Criptografia e credenciais &gt; ' +
        'Instalar certificado &gt; Certificado de CA.</p></details>' +
        '<details><summary>Android padrão</summary><p>Configurações &gt; Segurança &gt; Criptografia e credenciais ' +
        '&gt; Instalar certificado &gt; Certificado de CA.</p></details>' +
        '<details><summary>Outros fabricantes</summary><p>Pesquise por "certificado" nas configurações e escolha ' +
        'a opção de instalar certificado de CA. Em algumas versões ela fica em Segurança ou Senhas e segurança. ' +
        'Nenhum sistema instala a CA sozinho: a confirmação é sempre sua.</p></details></div>';
    end
    else if Platform = 'ios' then
    begin
      Content := '<div class="center"><div class="symbol">&#9670;</div><h1>Instale o perfil</h1>' +
        '<p>O perfil contém somente o certificado público desta instalação.</p></div>' + CertButton +
        '<div class="card"><strong>Como instalar no iPhone ou iPad</strong><ol>' +
        '<li>Toque em <strong>Baixar perfil de segurança</strong> e permita o download.</li>' +
        '<li>Ajustes &gt; Geral &gt; VPN e Gerenciamento de Dispositivo &gt; instale o perfil.</li>' +
        '<li>Ajustes &gt; Geral &gt; Sobre &gt; Ajustes de Confiança de Certificados &gt; habilite a confiança total.</li>' +
        '</ol><p class="note">Sem a confiança total, o Safari continua avisando sobre o certificado.</p></div>';
    end
    else
    begin
      Content := '<div class="center"><div class="symbol">&#9635;</div><h1>Instale o certificado</h1>' +
        '<p>Faça isso uma única vez neste computador.</p></div>' + CertButton +
        '<div class="card"><strong>Como instalar no Windows</strong><ol>' +
        '<li>Abra o arquivo .crt baixado.</li><li>Escolha <strong>Instalar certificado</strong> e ' +
        '<strong>Computador local</strong>.</li><li>Coloque em <strong>Autoridades de Certificação Raiz ' +
        'Confiáveis</strong> e confirme.</li></ol><p class="note">Confira a impressão digital nas informações ' +
        'técnicas antes de confirmar.</p></div>';
    end;
    NextButton := '<a class="button" href="?platform=' + Platform + '&step=2">Já instalei o certificado</a>';
    BackButton := '';
  end
  else if Step = 2 then
  begin
    if APolicy.HttpsPort = 0 then
      Security := '<p class="warn">HTTPS está desligado neste servidor. Ative pelo Setup antes de continuar.</p>'
    else if ASecure then
      Security := '<p class="ok">&#10003; Conexão segura confirmada. O certificado deste servidor é válido para este aparelho.</p>'
    else
      Security := '<p>Toque no botão abaixo para abrir a mesma página pelo endereço HTTPS. ' +
        'Não continue se o navegador mostrar aviso de certificado.</p>' +
        '<p><a class="button" href="' + HttpsBase + '/setup?platform=' + Platform + '&step=2">Verificar conexão segura</a></p>';
    Content := '<div class="center"><div class="symbol">&#128274;</div><h1>Verifique a conexão</h1>' +
      '<p>Abra o sistema pelo endereço seguro abaixo.</p></div>' +
      '<div class="card">' + Security + '<p class="url">' + HtmlEscape(HttpsUrl) + '</p>' +
      '<p><a class="button secondary" href="' + HttpsUrl + '">Abrir o sistema</a></p></div>';
    NextButton := '<a class="button" href="?platform=' + Platform + '&step=3">A conexão está segura</a>';
    BackButton := '<a class="button secondary" href="?platform=' + Platform + '&step=1">Voltar</a>';
  end
  else
  begin
    if Platform = 'android' then
      Content := '<div class="center"><div class="symbol">&#9638;</div><h1>Instale o aplicativo</h1></div>' +
        '<div class="card"><strong>No Chrome</strong><ol><li>Abra o sistema pelo botão abaixo.</li>' +
        '<li>Toque no menu (três pontos) e escolha <strong>Instalar aplicativo</strong> ou <strong>Adicionar à tela ' +
        'inicial</strong>.</li><li>Confirme a instalação.</li></ol>' +
        '<details><summary>Usar como quiosque (opcional)</summary><p>Ative a fixação de tela nas configurações ' +
        'do Android e fixe o aplicativo. Para sair, use o gesto ou PIN configurado no aparelho.</p></details></div>'
    else if Platform = 'ios' then
      Content := '<div class="center"><div class="symbol">&#9638;</div><h1>Instale o aplicativo</h1></div>' +
        '<div class="card"><strong>No Safari</strong><ol><li>Abra o sistema pelo botão abaixo.</li>' +
        '<li>Toque em Compartilhar e escolha <strong>Adicionar à Tela de Início</strong>.</li>' +
        '<li>Confirme o nome e adicione.</li></ol>' +
        '<details><summary>Usar como quiosque (opcional)</summary><p>Ative o Acesso Guiado em Ajustes &gt; ' +
        'Acessibilidade e inicie o aplicativo pela Tela de Início.</p></details></div>'
    else
      Content := '<div class="center"><div class="symbol">&#9638;</div><h1>Abra o sistema</h1></div>' +
        '<div class="card"><p>Use o navegador para abrir o sistema com a conexão segura já validada.</p>' +
        '<p><a class="button" href="' + HttpsUrl + '">Abrir o sistema</a></p></div>';
    NextButton := '<a class="button" href="' + HttpsUrl + '">Concluir e abrir o sistema</a>';
    BackButton := '<a class="button secondary" href="?platform=' + Platform + '&step=2">Voltar</a>';
  end;

  if Fingerprint <> '' then
    Steps := '<details class="card"><summary>Segurança e informações técnicas</summary>' +
      '<p>Impressão digital SHA-256 da CA:</p><code class="fingerprint">' + Fingerprint + '</code>' +
      '<p class="note">Confira esta impressão com a tela final do Setup ou com o Desktop (Rede e tablets). ' +
      'Esta página HTTP não tem autenticação criptográfica.</p>' +
      '<p class="note">Endereço HTTPS: ' + HtmlEscape(HttpsUrl) + '<br>Endereço desta configuração: ' +
      HtmlEscape(HttpBase + '/setup') + '</p></details>'
  else
    Steps := '';

  Result := '<!doctype html><html lang="pt-BR"><head><meta charset="utf-8">' +
    '<meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>' + Name + ' - configurar dispositivo</title><style>' +
    ':root{color-scheme:light dark;--bg:#f6f7f9;--card:#fff;--text:#111827;--muted:#4b5563;--primary:#0f766e;' +
    '--border:#e5e7eb;--warn:#92400e;--warnbg:#fef3c7;--ok:#047857}' +
    '@media (prefers-color-scheme:dark){:root{--bg:#0b1220;--card:#111a2b;--text:#e5e7eb;--muted:#9ca3af;' +
    '--border:#1f2a3d;--primary:#2dd4bf;--warn:#fde68a;--warnbg:#3f2d0a;--ok:#6ee7b7}}' +
    '*{box-sizing:border-box}body{margin:0;font:17px/1.5 system-ui,Segoe UI,Roboto,sans-serif;' +
    'background:var(--bg);color:var(--text)}main{max-width:480px;margin:0 auto;padding:16px 16px 40px}' +
    'header{display:flex;align-items:center;gap:12px;margin:8px 0 16px}.logo{width:48px;height:48px;' +
    'border-radius:12px;background:var(--primary);color:#04121a;display:grid;place-items:center;' +
    'font-weight:800;font-size:22px}h1{font-size:23px;margin:0 0 8px}.brand{font-weight:700;color:var(--primary);' +
    'font-size:20px}.center{text-align:center}.symbol{font-size:44px;color:var(--primary);margin:8px 0}' +
    '.shield{width:56px;height:56px;color:var(--primary);margin:8px 0}' +
    '.platforms{display:flex;gap:8px;flex-wrap:wrap;margin:12px 0}.chip{padding:9px 12px;border-radius:999px;' +
    'border:1px solid var(--border);color:var(--text);text-decoration:none;font-size:15px}.chip.active{' +
    'background:var(--primary);color:#04121a;border-color:var(--primary);font-weight:700}' +
    '.progress{display:flex;gap:6px;margin:14px 0 6px}.progress span{height:6px;background:var(--border);flex:1;' +
    'border-radius:4px}.progress .active{background:var(--primary)}.counter{color:var(--muted);font-size:14px}' +
    '.card{background:var(--card);border:1px solid var(--border);border-radius:14px;padding:16px;margin:12px 0}' +
    'p{margin:10px 0}ol,ul{padding-left:22px}li{margin:8px 0}.button{display:block;width:100%;text-align:center;' +
    'background:var(--primary);color:#04121a;text-decoration:none;font-weight:700;padding:16px;border-radius:12px;' +
    'margin:10px 0;font-size:17px}.button.secondary{background:transparent;color:var(--primary);' +
    'border:1px solid var(--primary)}.ok{color:var(--ok);font-weight:700}.warn{background:var(--warnbg);' +
    'color:var(--warn);padding:10px 12px;border-radius:10px}.note{color:var(--muted);font-size:14px}' +
    '.url{word-break:break-all;font-family:ui-monospace,Consolas,monospace;font-size:15px}' +
    'details{border-top:1px solid var(--border);padding-top:8px;margin-top:8px}summary{cursor:pointer;' +
    'font-weight:600;color:var(--muted)}.fingerprint{display:block;word-break:break-all;font-size:13px;' +
    'background:rgba(127,127,127,.12);padding:8px;border-radius:8px}footer{color:var(--muted);font-size:13px;' +
    'margin-top:16px}</style></head><body><main><header><div class="logo">R</div><div><div class="brand">' + Name +
    '</div><div class="note">Configurar dispositivo</div></div></header>' +
    '<div class="platforms">' + PlatformLinks + '</div>' +
    '<div class="progress">' + ProgressBars(Step) + '</div><div class="counter">Passo ' + IntToStr(Step) +
    ' de 3 · ' + PlatformLabel + '</div>' + Content + NextButton + BackButton + Steps +
    '<footer>Esta página não autentica, não mostra dados comerciais e não executa operações administrativas. ' +
    'Ela apenas entrega o certificado público e as instruções de configuração.</footer></main></body></html>';
end;

function MobileConfig(const APolicy: TApiPolicy; const AHost: string): string;
var
  Name, Fingerprint, Payload, Organization, Identifier: string;
begin
  Name := APolicy.EstablishmentName;
  if Name = '' then
    Name := 'RhemAlice-Food';
  Organization := HtmlEscape(Name);
  Identifier := APolicy.InstallationId;
  if Identifier = '' then
    Identifier := 'rhemalice-food';
  Fingerprint := FileSha256Fingerprint(APolicy.CaCertificateFile);
  Payload := TNetEncoding.Base64.EncodeBytesToString(TFile.ReadAllBytes(APolicy.CaCertificateFile));
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + sLineBreak +
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' +
    sLineBreak + '<plist version="1.0"><dict>' + sLineBreak +
    '<key>PayloadContent</key><array><dict>' + sLineBreak +
    '<key>PayloadCertificateFileName</key><string>rhemalice-food-ca.crt</string>' + sLineBreak +
    '<key>PayloadContent</key><data>' + Payload + '</data>' + sLineBreak +
    '<key>PayloadDescription</key><string>Autoridade certificadora local do ' + Organization + '</string>' + sLineBreak +
    '<key>PayloadDisplayName</key><string>' + Organization + ' - CA local</string>' + sLineBreak +
    '<key>PayloadIdentifier</key><string>br.rhemalice.food.ca.' + HtmlEscape(Identifier) + '</string>' + sLineBreak +
    '<key>PayloadType</key><string>com.apple.security.root</string>' + sLineBreak +
    '<key>PayloadUUID</key><string>' + LowerCase(TGUID.NewGuid.ToString) + '</string>' + sLineBreak +
    '<key>PayloadVersion</key><integer>1</integer></dict></array>' + sLineBreak +
    '<key>PayloadDisplayName</key><string>' + Organization + ' - confiança HTTPS</string>' + sLineBreak +
    '<key>PayloadDescription</key><string>Instale e confie nesta CA para acessar ' + HtmlEscape(AHost) +
    ' por HTTPS na rede local. Impressão digital SHA-256: ' + HtmlEscape(Fingerprint) + '</string>' + sLineBreak +
    '<key>PayloadIdentifier</key><string>br.rhemalice.food.setup.' + HtmlEscape(Identifier) + '</string>' + sLineBreak +
    '<key>PayloadOrganization</key><string>' + Organization + '</string>' + sLineBreak +
    '<key>PayloadType</key><string>Configuration</string>' + sLineBreak +
    '<key>PayloadUUID</key><string>' + LowerCase(TGUID.NewGuid.ToString) + '</string>' + sLineBreak +
    '<key>PayloadVersion</key><integer>1</integer>' + sLineBreak + '</dict></plist>';
end;

constructor TApiPipeline.Create(const APolicy: TApiPolicy; const ALog: IServerLog; const AScope: TScopeRegistrar);begin
  inherited Create;
  FPolicy := APolicy;
  FLog := ALog;
  FScope := AScope;
end;

procedure TApiPipeline.Install;
begin
  THorse.Use(Context);
  THorse.Use(Errors);
  THorse.Use(Limits);
  THorse.Use(Security);
  THorse.Use(StaticFiles);
  THorse.Use(Scope);
  THorse.AddOnResponse(Finish);
end;

function TApiPipeline.IsApiPath(const APath: string): Boolean;
begin
  Result := (APath = '/health') or (APath = '/v1') or APath.StartsWith('/v1/');
end;

function TApiPipeline.RemoteIp(const ARequest: THorseRequest): string;
var
  Forwarded: TArray<string>;
begin
  Result := ARequest.RawWebRequest.RemoteAddr;
  if FPolicy.TrustProxy then
  begin
    // O reverse proxy confiável acrescenta o cliente ao fim da lista.
    Forwarded := Header(ARequest, 'X-Forwarded-For').Split([',']);
    if Length(Forwarded) > 0 then
      Result := Trim(Forwarded[High(Forwarded)]);
  end;
end;

procedure TApiPipeline.Context(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Context_: TApiRequestContext;
  Path: string;
begin
  // HTTPS: TLS no próprio HTTP.sys ou, só com TrustProxy, o protocolo informado pelo proxy.
  Context_ := TApiRequestContext.Create(RemoteIp(Req), RequestIsTls(Req) or
    (FPolicy.TrustProxy and SameText(Header(Req, 'X-Forwarded-Proto'), 'https')));
  Req.Services.Add(TApiRequestContext, Context_, True);
  Path := Req.RawWebRequest.PathInfo;
  Res.AddHeader('X-Request-ID', Context_.RequestId);
  if IsApiPath(Path) then
    Res.AddHeader('Cache-Control', 'no-store');
  Next;
end;

procedure TApiPipeline.Finish(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Context_: TApiRequestContext;
begin
  Context_ := TApiRequestContext(Req.Services.Resolve(TApiRequestContext));
  if Context_ = nil then
    Exit;
  // O roteador do Horse responde rota inexistente/método não registrado em texto puro,
  // depois da cadeia de middlewares; aqui saem no envelope JSON do contrato. Os 404/405
  // da própria API já são JSON e são reescritos de forma idêntica.
  if Res.Status = 404 then
    WriteError(Res, 404, 'not_found', Context_.RequestId)
  else if Res.Status = 405 then
    WriteError(Res, 405, 'method_not_allowed', Context_.RequestId);
  // Somente método, caminho (sem query), status, duração, request ID e IP.
  FLog.Request(Format('%s %s %d %dms rid=%s ip=%s', [Req.RawWebRequest.Method, Req.RawWebRequest.PathInfo,
    Res.Status, GetTickCount64 - Context_.StartedAt, Context_.RequestId, Context_.RemoteIp]));
end;

procedure TApiPipeline.HandleException(const E: Exception; const ARequest: THorseRequest;
  const AResponse: THorseResponse);
var
  RequestId: string;

  procedure Fail(const AStatus: Integer; const ACode: string);
  begin
    WriteError(AResponse, AStatus, ACode, RequestId);
  end;

begin
  RequestId := TApiRequestContext.Current(ARequest).RequestId;
  if E is ESignInDenied then
  begin
    AResponse.AddHeader('WWW-Authenticate', 'Bearer');
    Fail(401, 'invalid_credentials');
  end
  else if E is ESessionDenied then
  begin
    AResponse.AddHeader('WWW-Authenticate', 'Bearer');
    Fail(401, 'invalid_session');
  end
  else if E is ESignInThrottled then
  begin
    AResponse.AddHeader('Retry-After', IntToStr(ESignInThrottled(E).RetryAfter));
    Fail(429, 'login_temporarily_limited');
  end
  else if E is ESecurityBusy then
  begin
    AResponse.AddHeader('Retry-After', '1');
    Fail(503, 'security_busy');
  end
  else if E is ETerminalDenied then
  begin
    // Credencial do tablet ausente ou revogada: apaga o cookie; o tablet volta ao pareamento.
    ClearTerminalCookie(ARequest, AResponse);
    Fail(401, 'invalid_terminal');
  end
  else if E is EPairingThrottled then
  begin
    AResponse.AddHeader('Retry-After', IntToStr(EPairingThrottled(E).RetryAfter));
    Fail(429, 'pairing_temporarily_limited');
  end
  else if E is EPairingRejected then Fail(422, E.Message)
  else if E is EAttendanceThrottled then
  begin
    AResponse.AddHeader('Retry-After', IntToStr(EAttendanceThrottled(E).RetryAfter));
    Fail(429, 'attendance_temporarily_limited');
  end
  else if E is EAttendanceRejected then Fail(422, E.Message)
  else if E is ETerminalConflict then Fail(409, E.Message)
  else if E is ESecurityValidation then Fail(422, E.Message)
  else if E is EBootstrapUnavailable then Fail(409, E.Message)
  else if E is ETabletLineRejected then
    // Fase 9.4: linha do carrinho recusada; o tablet aponta o item pelo índice.
    WriteTabletLineError(AResponse, E.Message, ETabletLineRejected(E).Index, RequestId)
  else if E is EDomainValidation then Fail(422, E.Message)
  else if E is EOrganizationForbidden then Fail(403, E.Message)
  else if E is EOrganizationNotFound then Fail(404, 'not_found')
  else if E is EDuplicateRecord then Fail(409, E.Message)
  else if E is ERecordInUse then Fail(409, E.Message)
  else if E is EVersionConflict then Fail(412, E.Message)
  else if E is EOrganizationBadRequest then Fail(400, E.Message)
  else if E is EOrganizationPreconditionRequired then Fail(428, E.Message)
  else if E is EResourceValidation then Fail(422, E.Message)
  else if E is EAccessForbidden then Fail(403, 'permission_denied')
  else if E is EApiForbidden then Fail(403, E.Message)
  else if E is ERecordNotFound then Fail(404, 'not_found')
  else if E is EApiNotFound then Fail(404, 'not_found')
  else if E is ERecordDuplicate then Fail(409, E.Message)
  else if E is ERecordConflict then Fail(412, 'version_conflict')
  else if E is EApiBadRequest then Fail(400, E.Message)
  else if E is EApiPreconditionRequired then Fail(428, E.Message)
  else if E is EFiscalPreconditionRequired then Fail(428, E.Message)
  else if E is EStateConflict then Fail(409, E.Message)
  else if E is EOrderConflict then Fail(409, E.Message)
  else if E is ECashConflict then Fail(409, E.Message)
  else if E is EProductionConflict then Fail(409, E.Message)
  else if E is EProductionRule then Fail(422, E.Message)
  else if E is EPublicPanelNotFound then Fail(404, 'public_unavailable')
  else if E is EPublicPanelConflict then Fail(409, E.Message)
  else if E is EPublicPanelThrottled then
  begin
    AResponse.AddHeader('Retry-After', IntToStr(EPublicPanelThrottled(E).RetryAfter));
    Fail(429, 'tracking_temporarily_limited');
  end
  else if E is EFiscalEventRejected then Fail(422, E.Message)
  else if E is EFiscalBuildFailed then Fail(422, 'fiscal_build_failed')
  else if E is EFiscalProviderUnavailable then
  begin
    // Detalhe técnico (SEFAZ/TLS/tempo) só no log; nunca contém certificado, senha ou CSC.
    FLog.Error(Format('%s fiscal_provider_unavailable: %s', [RequestId, EFiscalProviderUnavailable(E).Detail]));
    Fail(502, 'fiscal_provider_unavailable');
  end
  else if E is EApiUnsupportedMedia then Fail(415, E.Message)
  else if E is EApiMethodNotAllowed then Fail(405, E.Message)
  else if E is EApiPayloadTooLarge then Fail(413, E.Message)
  else if (E is EFDDBEngineException) and (EFDDBEngineException(E).Kind in [ekRecordLocked, ekServerGone]) then
  begin
    // Banco temporariamente ocupado/indisponível: o cliente pode repetir; não é erro interno.
    FLog.Error(Format('%s %s kind=%d code=%d', [RequestId, E.ClassName,
      Ord(EFDDBEngineException(E).Kind), EFDDBEngineException(E).ErrorCode]));
    AResponse.AddHeader('Retry-After', '1');
    Fail(503, 'database_busy');
  end
  else if E is EFDDBEngineException then
  begin
    // Somente tipo/código do driver: nunca SQL, parâmetros ou dados.
    FLog.Error(Format('%s %s kind=%d code=%d', [RequestId, E.ClassName,
      Ord(EFDDBEngineException(E).Kind), EFDDBEngineException(E).ErrorCode]));
    Fail(500, 'internal_error');
  end
  else if E is EFDException then
  begin
    // Erro do FireDAC fora do driver (parâmetro, comando): só o código numérico.
    FLog.Error(Format('%s %s fdcode=%d', [RequestId, E.ClassName, EFDException(E).FDCode]));
    Fail(500, 'internal_error');
  end
  else
  begin
    // Não registrar corpo, credenciais nem conteúdo do banco.
    FLog.Error(RequestId + ' ' + E.ClassName);
    Fail(500, 'internal_error');
  end;
end;

procedure TApiPipeline.Errors(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  try
    Next;
  except
    on E: Exception do
      HandleException(E, Req, Res);
  end;
end;

procedure TApiPipeline.Limits(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  LengthText, Path: string;
  Size, Limit: Int64;
begin
  if Header(Req, 'Transfer-Encoding') <> '' then
    raise EApiBadRequest.Create('invalid_body');
  if (Header(Req, 'X-HTTP-Method-Override') <> '') or (Header(Req, 'X-HTTP-Method') <> '') or
    (Header(Req, 'X-METHOD-OVERRIDE') <> '') then
    raise EApiBadRequest.Create('method_override_not_allowed');
  // Uploads de imagens, logotipos e certificados aceitam corpo maior que 16 KiB.
  Limit := MaxJsonBytes;
  Path := Req.RawWebRequest.PathInfo;
  if Path.StartsWith('/v1/companies/') and
    (Path.EndsWith('/images') or Path.EndsWith('/logo')) then
    Limit := MaxImageUploadBytes;
  if Path.StartsWith('/v1/establishments/') and Path.EndsWith('/fiscal-settings/certificate') then
    Limit := MaxCertificateUploadBytes;
  LengthText := Header(Req, 'Content-Length');
  if (LengthText <> '') and (not TryStrToInt64(LengthText, Size) or (Size < 0)) then
    raise EApiBadRequest.Create('invalid_body');
  if (LengthText <> '') and (Size > Limit) then
    raise EApiPayloadTooLarge.Create('payload_too_large');
  Next;
end;

function TApiPipeline.HostAllowed(const AHost: string): Boolean;
var
  Name, Port: string;
  Separator: Integer;
begin
  Name := LowerCase(Trim(AHost));
  Port := '';
  if Name.StartsWith('[') then
    Exit(MatchStr('*', FPolicy.AllowedHosts)); // IPv6 literal: somente com '*'
  Separator := Name.LastIndexOf(':');
  if Separator >= 0 then
  begin
    Port := Name.Substring(Separator + 1);
    Name := Name.Substring(0, Separator);
  end;
  // Porta: a do servidor (HTTP ou HTTPS) ou ausente (porta padrão, inclusive atrás de reverse proxy).
  if (Port <> '') and (Port <> IntToStr(FPolicy.Port)) and
    ((FPolicy.HttpsPort = 0) or (Port <> IntToStr(FPolicy.HttpsPort))) and not FPolicy.TrustProxy then
    Exit(False);
  Result := (Name <> '') and (MatchStr(Name, FPolicy.AllowedHosts) or MatchStr('*', FPolicy.AllowedHosts));
end;

function TApiPipeline.OriginAllowed(const ARequest: THorseRequest; const AOrigin: string;
  out ACrossOrigin: Boolean): Boolean;
var
  Scheme: string;
begin
  ACrossOrigin := MatchStr(LowerCase(AOrigin), FPolicy.AllowedOrigins);
  if ACrossOrigin then
    Exit(True);
  // Mesma origem: o React publicado por este servidor (POST do navegador envia Origin).
  Scheme := 'http';
  if TApiRequestContext.Current(ARequest).Secure then
    Scheme := 'https';
  Result := (FPolicy.WebRoot <> '') and
    SameText(AOrigin, Scheme + '://' + Header(ARequest, 'Host'));
end;

procedure TApiPipeline.Security(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Path, Origin, Ip: string;
  CrossOrigin: Boolean;
begin
  Path := Req.RawWebRequest.PathInfo;
  if Path = '/health' then
  begin
    Next;
    Exit;
  end;
  Origin := Header(Req, 'Origin');
  if (Origin <> '') and IsApiPath(Path) then
  begin
    if not OriginAllowed(Req, Origin, CrossOrigin) then
      raise EApiForbidden.Create('browser_integration_not_enabled');
    // Autoatendimento (cookie do terminal): somente a mesma origem, nunca AllowedOrigins.
    if CrossOrigin and Path.StartsWith('/v1/tablet/') then
      raise EApiForbidden.Create('cross_origin_not_allowed');
    if CrossOrigin then
    begin
      Res.AddHeader('Access-Control-Allow-Origin', Origin);
      Res.AddHeader('Vary', 'Origin');
      Res.AddHeader('Access-Control-Expose-Headers', 'ETag, Location, X-Request-ID, Retry-After');
      if SameText(Req.RawWebRequest.Method, 'OPTIONS') and
        (Header(Req, 'Access-Control-Request-Method') <> '') then
      begin
        Res.AddHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE');
        Res.AddHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type, If-Match');
        Res.AddHeader('Access-Control-Max-Age', '600');
        WriteNoContent(Res);
        Exit;
      end;
    end;
  end;
  if not HostAllowed(Header(Req, 'Host')) then
    raise EApiBadRequest.Create('invalid_host');
  // Fase 9.9: operações de API (login, PIN, CPF, pedidos, administração) exigem HTTPS quando
  // vêm da rede. Loopback continua em HTTP para o Desktop local; /setup e o certificado da CA
  // são servidos pelo middleware de arquivos estáticos e permanecem acessíveis por HTTP.
  if IsApiPath(Path) and not TApiRequestContext.Current(Req).Secure then
  begin
    Ip := RemoteIp(Req);
    if (Ip <> '127.0.0.1') and (Ip <> '::1') then
      raise EApiForbidden.Create('https_required');
  end;
  Next;
end;

procedure TApiPipeline.StaticFiles(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Path, Relative, FullPath, Name, Ip, Target, Platform, StepText: string;
  Method: string;
  Separator, Step: Integer;
  Secure: Boolean;
begin
  Path := Req.RawWebRequest.PathInfo;
  Method := Req.RawWebRequest.Method;
  if IsApiPath(Path) or not (SameText(Method, 'GET') or SameText(Method, 'HEAD')) then
  begin
    Next;
    Exit;
  end;
  // Certificado público da CA interna (Fase 9.6): o tablet o baixa por HTTP para instalar e
  // passar a confiar no HTTPS. Nunca é o certificado fiscal; não contém chave privada.
  if SameText(Path, CaCertificatePath) and (FPolicy.CaCertificateFile <> '') and
    TFile.Exists(FPolicy.CaCertificateFile) then
  begin
    Res.AddHeader('Cache-Control', 'no-cache');
    Res.AddHeader('X-Content-Type-Options', 'nosniff');
    Res.AddHeader('Content-Disposition', 'attachment; filename="rhemalice-food-ca.crt"');
    Res.ContentType(StaticMediaType('.crt'));
    Res.Status(200).Send(TFile.ReadAllBytes(FPolicy.CaCertificateFile));
    Exit;
  end;
  if SameText(Path, DeviceSetupPath) or SameText(Path, DeviceSetupPath + '/') then
  begin
    // Página HTTP local de configuração (Fase 9.8): assistente de três etapas por dispositivo.
    Platform := '';
    if not Req.Query.TryGetValue('platform', Platform) then
      Platform := PlatformFromAgent(Header(Req, 'User-Agent'));
    Step := 1;
    if Req.Query.TryGetValue('step', StepText) then
      TryStrToInt(StepText, Step);
    Secure := TApiRequestContext.Current(Req).Secure;
    Res.AddHeader('Cache-Control', 'no-store');
    Res.AddHeader('X-Content-Type-Options', 'nosniff');
    Res.AddHeader('X-Robots-Tag', 'noindex, nofollow');
    Res.AddHeader('Content-Security-Policy',
      'default-src ''none''; style-src ''unsafe-inline''; img-src data:; base-uri ''none''; form-action ''none''');
    Res.ContentType('text/html; charset=utf-8');
    Res.Status(200).Send(DeviceSetupPage(FPolicy, SetupHost(FPolicy, Header(Req, 'Host')), Platform, Step, Secure));
    Exit;
  end;
  if SameText(Path, MobileConfigPath) then
  begin
    if (FPolicy.CaCertificateFile = '') or not TFile.Exists(FPolicy.CaCertificateFile) then
      raise EApiNotFound.Create('not_found');
    Res.AddHeader('Cache-Control', 'no-store');
    Res.AddHeader('X-Content-Type-Options', 'nosniff');
    Res.AddHeader('Content-Disposition', 'attachment; filename="rhemalice-food-ca.mobileconfig"');
    Res.ContentType(MobileConfigMediaType);
    Res.Status(200).Send(MobileConfig(FPolicy, SetupHost(FPolicy, Header(Req, 'Host'))));
    Exit;
  end;
  if FPolicy.WebRoot = '' then
  begin
    Next;
    Exit;
  end;
  // Com HTTPS ligado, páginas pedidas por HTTP de outro dispositivo vão para a porta HTTPS
  // (Service Worker, instalação da PWA e cookie Secure só funcionam em HTTPS). O próprio
  // servidor (loopback) continua com HTTP.
  Ip := TApiRequestContext.Current(Req).RemoteIp;
  if (FPolicy.HttpsPort <> 0) and not TApiRequestContext.Current(Req).Secure and
    (Ip <> '127.0.0.1') and (Ip <> '::1') then
  begin
    Name := Header(Req, 'Host');
    Separator := Name.LastIndexOf(':');
    if (Separator >= 0) and not Name.EndsWith(']') then
      Name := Name.Substring(0, Separator);
    Target := Format('https://%s:%d%s', [Name, FPolicy.HttpsPort, Path]);
    if Req.RawWebRequest.Query <> '' then
      Target := Target + '?' + Req.RawWebRequest.Query;
    Res.AddHeader('Location', Target);
    Res.AddHeader('Cache-Control', 'no-cache');
    Res.Status(308).Send('');
    Exit;
  end;
  Relative := Path.Substring(1).Replace('/', PathDelim);
  // Sem travessia de diretório, fluxos alternativos (:) nem caminhos absolutos.
  if (Pos('..', Relative) > 0) or (Pos(':', Relative) > 0) or (Pos(#0, Relative) > 0) or
    Relative.StartsWith(PathDelim) or (Pos(PathDelim + PathDelim, Relative) > 0) then
    raise EApiNotFound.Create('not_found');
  FullPath := TPath.GetFullPath(TPath.Combine(FPolicy.WebRoot, Relative));
  if not FullPath.StartsWith(FPolicy.WebRoot, True) then
    raise EApiNotFound.Create('not_found');
  if (Relative = '') or not TFile.Exists(FullPath) then
  begin
    // Arquivo com extensão inexistente é 404; demais rotas são da SPA (index.html).
    if (Relative <> '') and (TPath.GetExtension(Relative) <> '') then
      raise EApiNotFound.Create('not_found');
    FullPath := TPath.Combine(FPolicy.WebRoot, 'index.html');
    if not TFile.Exists(FullPath) then
      raise EApiNotFound.Create('not_found');
    Res.AddHeader('Cache-Control', 'no-cache');
  end
  else if Relative.StartsWith('assets' + PathDelim) then
    // Vite gera nomes com hash: conteúdo imutável.
    Res.AddHeader('Cache-Control', 'public, max-age=31536000, immutable')
  else
    Res.AddHeader('Cache-Control', 'no-cache');
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  // Tabela própria: a do Horse não conhece .webmanifest e mapeia .json para o formato do FireDAC.
  Res.SendFile(FullPath, StaticMediaType(TPath.GetExtension(FullPath)));
end;

procedure TApiPipeline.Scope(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  FScope(Req);
  Next;
end;

end.
