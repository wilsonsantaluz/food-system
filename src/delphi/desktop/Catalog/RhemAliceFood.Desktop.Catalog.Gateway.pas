unit RhemAliceFood.Desktop.Catalog.Gateway;

// Contrato HTTP/JSON do catálogo (produtos, imagens e opções). Objetos devolvidos são do chamador.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Desktop.Core.Api;

type
  ICatalogGateway = interface
    ['{2C7E9B14-6A3D-4F85-A0C2-9D1B5E7F3A68}']
    // Identifica a sessão e a empresa: respostas de um contexto antigo são descartadas.
    function Context: string;
    // Primeira página (100) de categories, units e products.
    function Lookups: TJSONObject;
    // Todas as páginas de um recurso da empresa.
    function ListAll(const AResource: string): TJSONArray;
    procedure Save(const AResource, AId, ABody: string; const AVersion: Integer);
    // Imagem principal do produto: {"id","width",...,"content_base64"} ou nil sem imagem.
    function MainImage(const AProductId: string): TJSONObject;
    // Envia a nova imagem e remove a anterior, quando houver.
    procedure ReplaceImage(const AProductId, AMediaType: string; const ABytes: TBytes; const APreviousId: string);
    procedure DeleteImage(const AImageId: string);
  end;

  THttpCatalogGateway = class(TInterfacedObject, ICatalogGateway)
  private
    FClient: TApiClient;
    FToken, FCompanyId, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, ACompanyId: string);
    function Context: string;
    function Lookups: TJSONObject;
    function ListAll(const AResource: string): TJSONArray;
    procedure Save(const AResource, AId, ABody: string; const AVersion: Integer);
    function MainImage(const AProductId: string): TJSONObject;
    procedure ReplaceImage(const AProductId, AMediaType: string; const ABytes: TBytes; const APreviousId: string);
    procedure DeleteImage(const AImageId: string);
  end;

function CompanyPath(const ASession: TDesktopSession; const ARoute: string): string;
function EstablishmentPath(const ASession: TDesktopSession; const ARoute: string): string;
// Fotografia da sessão; nil sem login ou sem empresa.
function NewCatalogGateway(const ASession: TDesktopSession): ICatalogGateway;

implementation

function CompanyPath(const ASession: TDesktopSession; const ARoute: string): string;
begin
  Result := '';
  if (ASession <> nil) and (ASession.CompanyId <> '') then
    Result := '/v1/companies/' + ASession.CompanyId + '/' + ARoute;
end;

function EstablishmentPath(const ASession: TDesktopSession; const ARoute: string): string;
begin
  Result := '';
  if (ASession <> nil) and (ASession.EstablishmentId <> '') then
    Result := '/v1/establishments/' + ASession.EstablishmentId + '/' + ARoute;
end;

function NewCatalogGateway(const ASession: TDesktopSession): ICatalogGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.CompanyId = '') then
    Exit(nil);
  Result := THttpCatalogGateway.Create(ASession.Client, ASession.Token, ASession.CompanyId);
end;

constructor THttpCatalogGateway.Create(const AClient: TApiClient; const AToken, ACompanyId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FCompanyId := ACompanyId;
  FBase := '/v1/companies/' + ACompanyId + '/';
end;

function THttpCatalogGateway.Context: string;
begin
  Result := FToken + '|' + FCompanyId;
end;

function THttpCatalogGateway.Lookups: TJSONObject;
var
  Resource: string;
begin
  Result := TJSONObject.Create;
  try
    for Resource in ['categories', 'units', 'products'] do
      Result.AddPair(Resource, FClient.Get(FToken, FBase + Resource + '?page_size=100'));
  except
    Result.Free;
    raise;
  end;
end;

function THttpCatalogGateway.ListAll(const AResource: string): TJSONArray;
var
  Page, Size, Total: Int64;
  Data: TJSONObject;
  Value: TJSONValue;
begin
  Result := TJSONArray.Create;
  try
    Page := 1;
    repeat
      Data := FClient.Get(FToken, FBase + AResource + '?page_size=100&page=' + IntToStr(Page));
      try
        Size := 0;
        for Value in Data.GetValue('data') as TJSONArray do
        begin
          Result.AddElement(TJSONValue(Value.Clone));
          Inc(Size);
        end;
        Total := JsonInt(Data.GetValue('meta') as TJSONObject, 'total');
      finally
        Data.Free;
      end;
      Inc(Page);
    until (Size = 0) or (Result.Count >= Total);
  except
    Result.Free;
    raise;
  end;
end;

procedure THttpCatalogGateway.Save(const AResource, AId, ABody: string; const AVersion: Integer);
begin
  if AId = '' then
    FClient.Post(FToken, FBase + AResource, ABody).Free
  else
    FClient.Put(FToken, FBase + AResource + '/' + AId, ABody, AVersion).Free;
end;

function THttpCatalogGateway.MainImage(const AProductId: string): TJSONObject;
var
  List: TJSONObject;
  Items: TJSONArray;
begin
  Result := nil;
  List := FClient.Get(FToken, FBase + 'products/' + AProductId + '/images');
  try
    Items := List.GetValue('data') as TJSONArray;
    if Items.Count = 0 then
      Exit;
    Result := TJSONObject(Items.Items[0].Clone);
    try
      Result.AddPair('content_base64', EncodeBase64(FClient.GetBytes(FToken,
        FBase + 'product-images/' + JsonText(Result, 'id') + '/content')));
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    List.Free;
  end;
end;

procedure THttpCatalogGateway.ReplaceImage(const AProductId, AMediaType: string; const ABytes: TBytes;
  const APreviousId: string);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create.AddPair('media_type', AMediaType).AddPair('data_base64', EncodeBase64(ABytes));
  try
    FClient.Post(FToken, FBase + 'products/' + AProductId + '/images', Body.ToJSON).Free;
  finally
    Body.Free;
  end;
  // Substituição: a nova passa a ser a principal e a anterior é removida pela API.
  if APreviousId <> '' then
    DeleteImage(APreviousId);
end;

procedure THttpCatalogGateway.DeleteImage(const AImageId: string);
begin
  FClient.Delete(FToken, FBase + 'product-images/' + AImageId);
end;

end.
