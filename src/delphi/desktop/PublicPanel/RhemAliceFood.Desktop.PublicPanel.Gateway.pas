unit RhemAliceFood.Desktop.PublicPanel.Gateway;

// Contrato HTTP/JSON do painel público: configuração por filial e terminais de exibição.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IPublicPanelGateway = interface
    ['{E1C7A4B2-5F89-4D36-90AE-2B4C8F17D653}']
    // settings, terminals (array), deployment (objeto ou null) e logo (base64, se houver).
    function Load: TJSONObject;
    function SaveSettings(const ABody: string; const AVersion: Integer): TJSONObject;
    procedure CreateTerminal(const ABody: string);
    procedure UpdateTerminal(const AId, ABody: string; const AVersion: Integer);
    procedure Revoke(const AId: string);
  end;

  THttpPublicPanelGateway = class(TInterfacedObject, IPublicPanelGateway)
  private
    FClient: TApiClient;
    FToken, FCompanyId, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
    function Load: TJSONObject;
    function SaveSettings(const ABody: string; const AVersion: Integer): TJSONObject;
    procedure CreateTerminal(const ABody: string);
    procedure UpdateTerminal(const AId, ABody: string; const AVersion: Integer);
    procedure Revoke(const AId: string);
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewPublicPanelGateway(const ASession: TDesktopSession): IPublicPanelGateway;

implementation

uses
  System.NetEncoding;

function NewPublicPanelGateway(const ASession: TDesktopSession): IPublicPanelGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpPublicPanelGateway.Create(ASession.Client, ASession.Token, ASession.CompanyId,
    ASession.EstablishmentId);
end;

constructor THttpPublicPanelGateway.Create(const AClient: TApiClient; const AToken, ACompanyId,
  AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FCompanyId := ACompanyId;
  FBase := '/v1/establishments/' + AEstablishmentId + '/';
end;

function THttpPublicPanelGateway.Load: TJSONObject;
var
  Page: TJSONObject;
  Logo: TBytes;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('settings', FClient.Get(FToken, FBase + 'public-panel/settings'));
    Page := FClient.Get(FToken, FBase + 'table-terminals?page_size=100');
    try
      if Page.GetValue('data') is TJSONArray then
        Result.AddPair('terminals', TJSONArray(Page.GetValue('data').Clone))
      else
        Result.AddPair('terminals', TJSONArray.Create);
    finally
      Page.Free;
    end;
    try
      Result.AddPair('deployment', FClient.Get(FToken, FBase + 'deployment'));
    except
      Result.AddPair('deployment', TJSONNull.Create);
    end;
    try
      if (FCompanyId <> '') and FClient.TryGetBytes(FToken, '/v1/companies/' + FCompanyId + '/logo', Logo) then
        Result.AddPair('logo', TNetEncoding.Base64.EncodeBytesToString(Logo));
    except
      // Sem logotipo não impede configurar o painel.
    end;
  except
    Result.Free;
    raise;
  end;
end;

function THttpPublicPanelGateway.SaveSettings(const ABody: string; const AVersion: Integer): TJSONObject;
begin
  Result := FClient.Put(FToken, FBase + 'public-panel/settings', ABody, AVersion);
end;

procedure THttpPublicPanelGateway.CreateTerminal(const ABody: string);
begin
  FClient.Post(FToken, FBase + 'table-terminals', ABody).Free;
end;

procedure THttpPublicPanelGateway.UpdateTerminal(const AId, ABody: string; const AVersion: Integer);
begin
  FClient.Put(FToken, FBase + 'table-terminals/' + AId, ABody, AVersion).Free;
end;

procedure THttpPublicPanelGateway.Revoke(const AId: string);
begin
  FClient.PostAction(FToken, FBase + 'table-terminals/' + AId + '/revoke', '{}', 0).Free;
end;

end.
