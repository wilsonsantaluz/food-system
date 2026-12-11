unit RhemAliceFood.Domain.Operations.DeploymentRules;

// Regras puras do diagnóstico de implantação (Fase 9.6, ADR-0018): endereço divulgado aos
// tablets e lista de pendências a partir dos fatos coletados no Windows (serviço, HTTP.sys,
// certificado, firewall, publicação do React). Sem acesso a Windows, rede ou banco: os fatos
// chegam prontos e o resultado é testado por DUnitX.

interface

type
  TDeploymentFacts = record
    LoopbackOnly: Boolean;
    HttpsPort: Word;
    CertificateBound: Boolean;    // há associação netsh http sslcert para 0.0.0.0:HttpsPort
    CertificateFound: Boolean;    // o certificado associado existe no repositório do computador
    CertificateDaysLeft: Integer; // dias até expirar (negativo = expirado)
    WebPublished: Boolean;        // WebRoot com index.html, manifesto e sw.js
    FirewallChecked: Boolean;
    FirewallHttpOpen: Boolean;
    FirewallHttpsOpen: Boolean;
    Addresses: TArray<string>;    // IPv4 da rede local
    TabletAllowHttp: Boolean;
    CaCertificateAvailable: Boolean;
  end;

  TDeploymentRules = class
  public const
    ExpiringDays = 30;
    TabletPath = '/tablet';
  public
    // Nomes para o endereço dos tablets: o configurado (PublicHost) primeiro, depois os IPs da
    // rede e o nome do computador; sem duplicados, em minúsculas.
    class function TabletHosts(const APublicHost, AHostName: string; const AAddresses: TArray<string>): TArray<string>; static;
    // Endereço base; omite a porta padrão do esquema (80/443). IPv6 entre colchetes.
    class function BaseUrl(const AScheme, AHost: string; const APort: Word): string; static;
    // Pendências em códigos estáveis (o Desktop traduz). Vazio = pronto para os tablets.
    class function Issues(const AFacts: TDeploymentFacts): TArray<string>; static;
    class function IsUsableAddress(const AAddress: string): Boolean; static;
    // 0 = rede local comum (192.168/16, 10/8, 172.16/12); 1 = outro endereço; 2 = placa de VPN ou rede
    // sobreposta (26/8 Radmin/Hamachi, 25/8, 100.64/10 Tailscale/CGNAT, 198.18/15). Menor é melhor.
    class function AddressRank(const AAddress: string): Integer; static;
    // Mesmos endereços, a rede local primeiro e as VPNs por último (ordem original dentro de cada grupo).
    class function PreferLan(const AAddresses: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils, System.StrUtils;

class function TDeploymentRules.IsUsableAddress(const AAddress: string): Boolean;
begin
  // Loopback e APIPA (sem DHCP) não servem para os tablets.
  Result := (AAddress <> '') and not AAddress.StartsWith('127.') and not AAddress.StartsWith('169.254.') and
    (AAddress <> '0.0.0.0');
end;

class function TDeploymentRules.AddressRank(const AAddress: string): Integer;
var
  Parts: TArray<string>;
  First, Second: Integer;
begin
  Parts := AAddress.Split(['.']);
  if (Length(Parts) <> 4) or not TryStrToInt(Parts[0], First) or not TryStrToInt(Parts[1], Second) then
    Exit(1);
  if (First = 192) and (Second = 168) then
    Exit(0);
  if First = 10 then
    Exit(0);
  if (First = 172) and (Second >= 16) and (Second <= 31) then
    Exit(0);
  if (First = 26) or (First = 25) or ((First = 100) and (Second >= 64) and (Second <= 127)) or
    ((First = 198) and ((Second = 18) or (Second = 19))) then
    Exit(2);
  Result := 1;
end;

class function TDeploymentRules.PreferLan(const AAddresses: TArray<string>): TArray<string>;
var
  Rank: Integer;
  Address: string;
begin
  Result := nil;
  for Rank := 0 to 2 do
    for Address in AAddresses do
      if AddressRank(Address) = Rank then
        Result := Result + [Address];
end;

class function TDeploymentRules.TabletHosts(const APublicHost, AHostName: string;
  const AAddresses: TArray<string>): TArray<string>;

  procedure Add(const AValue: string);
  var
    Value: string;
  begin
    Value := LowerCase(Trim(AValue));
    if (Value <> '') and not MatchStr(Value, Result) then
      Result := Result + [Value];
  end;

var
  Address: string;
begin
  Result := nil;
  Add(APublicHost);
  for Address in PreferLan(AAddresses) do
    if IsUsableAddress(Address) then
      Add(Address);
  Add(AHostName);
end;

class function TDeploymentRules.BaseUrl(const AScheme, AHost: string; const APort: Word): string;
var
  Host: string;
begin
  Host := AHost;
  if (Pos(':', Host) > 0) and not Host.StartsWith('[') then
    Host := '[' + Host + ']';
  if (SameText(AScheme, 'https') and (APort = 443)) or (SameText(AScheme, 'http') and (APort = 80)) then
    Result := LowerCase(AScheme) + '://' + Host
  else
    Result := Format('%s://%s:%d', [LowerCase(AScheme), Host, APort]);
end;

class function TDeploymentRules.Issues(const AFacts: TDeploymentFacts): TArray<string>;
var
  Usable: Boolean;
  Address: string;
begin
  Result := nil;
  if AFacts.LoopbackOnly then
    Result := Result + ['loopback_only'];
  Usable := False;
  for Address in AFacts.Addresses do
    Usable := Usable or IsUsableAddress(Address);
  if not Usable then
    Result := Result + ['no_network_address'];
  if not AFacts.WebPublished then
    Result := Result + ['web_not_published'];
  if AFacts.HttpsPort = 0 then
    Result := Result + ['https_disabled']
  else if not AFacts.CertificateBound then
    Result := Result + ['certificate_not_bound']
  else if not AFacts.CertificateFound then
    Result := Result + ['certificate_not_found']
  else if AFacts.CertificateDaysLeft < 0 then
    Result := Result + ['certificate_expired']
  else if AFacts.CertificateDaysLeft <= ExpiringDays then
    Result := Result + ['certificate_expiring'];
  if AFacts.FirewallChecked and not AFacts.LoopbackOnly then
  begin
    if not AFacts.FirewallHttpOpen then
      Result := Result + ['firewall_http_closed'];
    if (AFacts.HttpsPort <> 0) and not AFacts.FirewallHttpsOpen then
      Result := Result + ['firewall_https_closed'];
  end;
  if (AFacts.HttpsPort <> 0) and not AFacts.CaCertificateAvailable then
    // Certificado público (domínio próprio) também serve; é só um aviso.
    Result := Result + ['ca_certificate_missing'];
  if AFacts.TabletAllowHttp then
    Result := Result + ['tablet_http_allowed'];
end;

end.
