unit RhemAliceFood.Desktop.Printing.Gateway;

// Contrato HTTP/JSON da impressão e da NFC-e da filial. Os objetos devolvidos são do chamador.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IPrintingGateway = interface
    ['{4A1D9C72-E5B3-4F68-9D20-7C8A1B6E3F05}']
    // categories e sectors.
    function Lookups: TJSONObject;
    function Jobs(const AStatus: string): TJSONObject;
    procedure ReportJob(const AJobId, ABody: string);
    procedure Reprint(const AJobId: string);
    function DocumentXml(const ADocumentId: string): string;
    // False quando a filial não tem logotipo.
    function TryLogo(out ALogo: TBytes): Boolean;
    function Documents(const AStatus: string): TJSONObject;
    // POST em fiscal/<APath>; ACreated usa 201.
    procedure Fiscal(const APath, ABody: string; const ACreated: Boolean);
  end;

  THttpPrintingGateway = class(TInterfacedObject, IPrintingGateway)
  private
    FClient: TApiClient;
    FToken, FCompany, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
    function Lookups: TJSONObject;
    function Jobs(const AStatus: string): TJSONObject;
    procedure ReportJob(const AJobId, ABody: string);
    procedure Reprint(const AJobId: string);
    function DocumentXml(const ADocumentId: string): string;
    function TryLogo(out ALogo: TBytes): Boolean;
    function Documents(const AStatus: string): TJSONObject;
    procedure Fiscal(const APath, ABody: string; const ACreated: Boolean);
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewPrintingGateway(const ASession: TDesktopSession): IPrintingGateway;

// Rota de um cadastro em grade da filial; '' sem filial.
function PrintingRoute(const ASession: TDesktopSession; const AResource: string): string;

implementation

function NewPrintingGateway(const ASession: TDesktopSession): IPrintingGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpPrintingGateway.Create(ASession.Client, ASession.Token, ASession.CompanyId, ASession.EstablishmentId);
end;

constructor THttpPrintingGateway.Create(const AClient: TApiClient; const AToken, ACompanyId,
  AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FCompany := '/v1/companies/' + ACompanyId;
  FBase := '/v1/establishments/' + AEstablishmentId + '/';
end;

function THttpPrintingGateway.Lookups: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('categories', FClient.Get(FToken, FCompany + '/categories?page_size=100'));
    Result.AddPair('sectors', FClient.Get(FToken, FBase + 'production-sectors?page_size=100'));
  except
    Result.Free;
    raise;
  end;
end;

function THttpPrintingGateway.Jobs(const AStatus: string): TJSONObject;
var
  Path: string;
begin
  Path := FBase + 'print-jobs?limit=100';
  if AStatus <> '' then
    Path := Path + '&status=' + AStatus;
  Result := FClient.Get(FToken, Path);
end;

procedure THttpPrintingGateway.ReportJob(const AJobId, ABody: string);
begin
  FClient.PostAction(FToken, FBase + 'print-jobs/' + AJobId + '/result', ABody, 0).Free;
end;

procedure THttpPrintingGateway.Reprint(const AJobId: string);
begin
  FClient.Post(FToken, FBase + 'print-jobs/' + AJobId + '/reprint', '{}').Free;
end;

function THttpPrintingGateway.DocumentXml(const ADocumentId: string): string;
begin
  Result := TEncoding.UTF8.GetString(FClient.GetBytes(FToken, FBase + 'fiscal/documents/' + ADocumentId + '/xml'));
end;

function THttpPrintingGateway.TryLogo(out ALogo: TBytes): Boolean;
begin
  Result := FClient.TryGetBytes(FToken, FBase + 'fiscal/logo', ALogo);
end;

function THttpPrintingGateway.Documents(const AStatus: string): TJSONObject;
var
  Path: string;
begin
  Path := FBase + 'fiscal/documents?limit=100';
  if AStatus <> '' then
    Path := Path + '&status=' + AStatus;
  Result := FClient.Get(FToken, Path);
end;

procedure THttpPrintingGateway.Fiscal(const APath, ABody: string; const ACreated: Boolean);
begin
  if ACreated then
    FClient.Post(FToken, FBase + 'fiscal/' + APath, ABody).Free
  else
    FClient.PostAction(FToken, FBase + 'fiscal/' + APath, ABody, 0).Free;
end;

function PrintingRoute(const ASession: TDesktopSession; const AResource: string): string;
begin
  Result := '';
  if (ASession <> nil) and (ASession.Token <> '') and (ASession.EstablishmentId <> '') then
    Result := '/v1/establishments/' + ASession.EstablishmentId + '/' + AResource;
end;

end.
