unit RhemAliceFood.Api.Operations.DeploymentController;

// Diagnóstico de implantação (Fase 9.6, ADR-0018), usado pelo assistente "Rede e tablets" do
// Desktop. Somente leitura; exige sessão com terminals.read na filial.
//   GET /v1/establishments/{e}/deployment
//     {server{host_name, process, config_file, data_dir}, service{name, installed, state},
//      http{bind, port}, https{enabled, port, certificate|null}, web{root, published, index,
//      manifest, service_worker, updated_at}, addresses[], tablet_url, tablet_urls[],
//      ca_certificate{available, url}, firewall{checked, http_open, https_open},
//      tablet_allow_http, request_secure, issues[]}
// As pendências (issues) são códigos estáveis de TDeploymentRules; o Desktop as traduz.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TDeploymentSettings = record
    ServiceName: string;
    BindAddress: string;
    Port: Word;
    HttpsPort: Word;
    PublicHost: string;
    WebRoot: string;
    DataDirectory: string;
    ConfigFile: string;
    CaCertificateFile: string;
    LoopbackOnly: Boolean;
    TabletAllowHttp: Boolean;
  end;

  TDeploymentController = class(TApiController)
  private
    procedure Diagnose(Req: THorseRequest; Res: THorseResponse);
    procedure Update(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

var
  // Definido pelo Composition Root a partir das configurações do servidor.
  DeploymentSettings: TDeploymentSettings;

implementation

uses
  RhemAliceFood.Application.SelfService.Services,
  System.SysUtils, System.JSON, System.IOUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Operations.DeploymentRules, RhemAliceFood.Application.SelfService.Ports,
  RhemAliceFood.Application.Operations.Ports, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Middlewares,
  RhemAliceFood.Api.Core.Json, RhemAliceFood.Application.Identity.AuthenticateSession;

function ProcessMode: string;
begin
  if SameText(ParamStr(1), '--service') or SameText(ParamStr(1), '/service') then
    Result := 'service'
  else if SameText(ParamStr(1), '--background') then
    Result := 'background'
  else
    Result := 'console';
end;

function Strings(const AValues: TArray<string>): TJSONArray;
var
  Value: string;
begin
  Result := TJSONArray.Create;
  for Value in AValues do
    Result.Add(Value);
end;

function IsoUtc(const AValue: TDateTime): TJSONValue;
begin
  if AValue = 0 then
    Result := TJSONNull.Create
  else
    Result := TJSONString.Create(FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', AValue));
end;

procedure TDeploymentController.Diagnose(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Settings: TDeploymentSettings;
  Facts: TDeploymentFacts;
  ServiceInfo: TServiceProbe;
  Certificate: TCertificateProbe;
  Firewall: TFirewallProbe;
  HostName, IndexFile, Scheme, CaUrl, CaFingerprint, Hex: string;
  Hosts, TabletUrls, SetupUrls: TArray<string>;
  Port: Word;
  Body, Item: TJSONObject;
  Host: string;
  I: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TSelfServiceService>(Req).AuthorizeDeployment(RequestCaller(Req), Req.Params['establishment_id']);
  Settings := DeploymentSettings;

  ServiceInfo := TApiScope.Resolve<TDeploymentProbe>(Req).Service(Settings.ServiceName);
  Certificate := TApiScope.Resolve<TDeploymentProbe>(Req).Certificate(Settings.HttpsPort);
  Firewall := TApiScope.Resolve<TDeploymentProbe>(Req).Firewall(Settings.Port, Settings.HttpsPort);
  HostName := TApiScope.Resolve<TDeploymentProbe>(Req).HostName;

  Facts := Default(TDeploymentFacts);
  Facts.LoopbackOnly := Settings.LoopbackOnly;
  Facts.HttpsPort := Settings.HttpsPort;
  Facts.CertificateBound := Certificate.Bound;
  Facts.CertificateFound := Certificate.Found;
  if Certificate.Found then
    Facts.CertificateDaysLeft := Trunc(Certificate.NotAfter - TTimeZone.Local.ToUniversalTime(Now));
  IndexFile := '';
  if Settings.WebRoot <> '' then
    IndexFile := TPath.Combine(Settings.WebRoot, 'index.html');
  Facts.WebPublished := (IndexFile <> '') and TFile.Exists(IndexFile) and
    TFile.Exists(TPath.Combine(Settings.WebRoot, 'manifest.webmanifest')) and
    TFile.Exists(TPath.Combine(Settings.WebRoot, 'sw.js'));
  Facts.FirewallChecked := Firewall.Checked;
  Facts.FirewallHttpOpen := Firewall.HttpOpen;
  Facts.FirewallHttpsOpen := Firewall.HttpsOpen;
  Facts.Addresses := TApiScope.Resolve<TDeploymentProbe>(Req).Addresses;
  Facts.TabletAllowHttp := Settings.TabletAllowHttp;
  Facts.CaCertificateAvailable := (Settings.CaCertificateFile <> '') and TFile.Exists(Settings.CaCertificateFile);

  if Settings.LoopbackOnly then
    Hosts := ['127.0.0.1']
  else
    Hosts := TDeploymentRules.TabletHosts(Settings.PublicHost, HostName, Facts.Addresses);
  if Settings.HttpsPort <> 0 then
  begin
    Scheme := 'https';
    Port := Settings.HttpsPort;
  end
  else
  begin
    Scheme := 'http';
    Port := Settings.Port;
  end;
  TabletUrls := nil;
  SetupUrls := nil;
  for Host in Hosts do
    TabletUrls := TabletUrls + [TDeploymentRules.BaseUrl(Scheme, Host, Port) + TDeploymentRules.TabletPath];
  // QR inicial de configuração: sempre HTTP /setup e endereço LOCAL (IP/hostname da rede),
  // sem depender de DNS público. O PublicHost continua valendo para o HTTPS dos tablets.
  for Host in TDeploymentRules.TabletHosts('', HostName, Facts.Addresses) do
    SetupUrls := SetupUrls + [TDeploymentRules.BaseUrl('http', Host, Settings.Port) + '/setup'];
  if (Length(SetupUrls) = 0) and (Length(Hosts) > 0) then
    SetupUrls := [TDeploymentRules.BaseUrl('http', Hosts[0], Settings.Port) + '/setup'];
  CaUrl := '';
  if Facts.CaCertificateAvailable and (Length(Hosts) > 0) then
    CaUrl := TDeploymentRules.BaseUrl('http', Hosts[0], Settings.Port) + CaCertificatePath;
  CaFingerprint := '';
  if Facts.CaCertificateAvailable then
  begin
    Hex := UpperCase(THashSHA2.GetHashStringFromFile(Settings.CaCertificateFile));
    for I := 1 to Length(Hex) do
    begin
      if (I > 1) and Odd(I) then CaFingerprint := CaFingerprint + ':';
      CaFingerprint := CaFingerprint + Hex[I];
    end;
  end;

  Body := TJSONObject.Create;
  try
    Item := TJSONObject.Create;
    Body.AddPair('server', Item);
    Item.AddPair('host_name', HostName);
    Item.AddPair('process', ProcessMode);
    Item.AddPair('config_file', Settings.ConfigFile);
    Item.AddPair('data_dir', Settings.DataDirectory);

    Item := TJSONObject.Create;
    Body.AddPair('service', Item);
    Item.AddPair('name', Settings.ServiceName);
    Item.AddPair('installed', TJSONBool.Create(ServiceInfo.Installed));
    Item.AddPair('state', ServiceInfo.State);

    Item := TJSONObject.Create;
    Body.AddPair('http', Item);
    Item.AddPair('bind', Settings.BindAddress);
    Item.AddPair('port', TJSONNumber.Create(Settings.Port));

    Item := TJSONObject.Create;
    Body.AddPair('https', Item);
    Item.AddPair('enabled', TJSONBool.Create(Settings.HttpsPort <> 0));
    Item.AddPair('port', TJSONNumber.Create(Settings.HttpsPort));
    if Certificate.Bound then
    begin
      Item.AddPair('certificate', TJSONObject.Create
        .AddPair('thumbprint', Certificate.Thumbprint)
        .AddPair('store', Certificate.StoreName)
        .AddPair('found', TJSONBool.Create(Certificate.Found))
        .AddPair('subject', Certificate.Subject)
        .AddPair('issuer', Certificate.Issuer)
        .AddPair('not_after', IsoUtc(Certificate.NotAfter))
        .AddPair('days_left', TJSONNumber.Create(Facts.CertificateDaysLeft))
        .AddPair('dns_names', Strings(Certificate.DnsNames)));
    end
    else
      Item.AddPair('certificate', TJSONNull.Create);

    Item := TJSONObject.Create;
    Body.AddPair('web', Item);
    Item.AddPair('root', Settings.WebRoot);
    Item.AddPair('published', TJSONBool.Create(Facts.WebPublished));
    Item.AddPair('index', TJSONBool.Create((IndexFile <> '') and TFile.Exists(IndexFile)));
    Item.AddPair('manifest', TJSONBool.Create((Settings.WebRoot <> '') and
      TFile.Exists(TPath.Combine(Settings.WebRoot, 'manifest.webmanifest'))));
    Item.AddPair('service_worker', TJSONBool.Create((Settings.WebRoot <> '') and
      TFile.Exists(TPath.Combine(Settings.WebRoot, 'sw.js'))));
    if (IndexFile <> '') and TFile.Exists(IndexFile) then
      Item.AddPair('updated_at', IsoUtc(TFile.GetLastWriteTimeUtc(IndexFile)))
    else
      Item.AddPair('updated_at', TJSONNull.Create);

    Body.AddPair('addresses', Strings(Facts.Addresses));
    if Length(TabletUrls) > 0 then
      Body.AddPair('tablet_url', TabletUrls[0])
    else
      Body.AddPair('tablet_url', TJSONNull.Create);
    Body.AddPair('tablet_urls', Strings(TabletUrls));
    if Length(SetupUrls) > 0 then
      Body.AddPair('setup_url', SetupUrls[0])
    else
      Body.AddPair('setup_url', TJSONNull.Create);
    Body.AddPair('setup_urls', Strings(SetupUrls));

    Item := TJSONObject.Create;
    Body.AddPair('ca_certificate', Item);
    Item.AddPair('available', TJSONBool.Create(Facts.CaCertificateAvailable));
    if CaUrl <> '' then
      Item.AddPair('url', CaUrl)
    else
      Item.AddPair('url', TJSONNull.Create);
    if CaFingerprint <> '' then
      Item.AddPair('fingerprint_sha256', CaFingerprint)
    else
      Item.AddPair('fingerprint_sha256', TJSONNull.Create);

    Item := TJSONObject.Create;
    Body.AddPair('firewall', Item);
    Item.AddPair('checked', TJSONBool.Create(Firewall.Checked));
    Item.AddPair('http_open', TJSONBool.Create(Firewall.HttpOpen));
    Item.AddPair('https_open', TJSONBool.Create(Firewall.HttpsOpen));

    Body.AddPair('tablet_allow_http', TJSONBool.Create(Settings.TabletAllowHttp));
    Body.AddPair('request_secure', TJSONBool.Create(Context.Secure));
    Body.AddPair('issues', Strings(TDeploymentRules.Issues(Facts)));
  except
    Body.Free;
    raise;
  end;
  WriteJson(Res, 200, Body);
end;

procedure TDeploymentController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/deployment', Diagnose);
  THorse.Get('/v1/system/update', Update);
end;

// Qualquer sessão válida: o Desktop avisa que há versão nova.
procedure TDeploymentController.Update(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Status: TUpdateStatus;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TAuthenticateSession>(Req).Authenticate(BearerToken(Req), Context.RemoteIp, Context.RequestId);
  Status := TApiScope.Resolve<TUpdateCheck>(Req).Status;
  WriteJson(Res, 200, TJson.From<TUpdateStatus>(Status));
end;

end.
