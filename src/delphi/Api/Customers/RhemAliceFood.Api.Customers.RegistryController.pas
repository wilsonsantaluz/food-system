unit RhemAliceFood.Api.Customers.RegistryController;

// Rotas do cadastro, sempre no escopo da empresa:
//   /v1/companies/{c}/customers[/{id}]            ?q=nome, telefone ou documento; ?document=
//   /v1/companies/{c}/customer-addresses[/{id}]   ?customer_id=

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TCustomerRegistryController = class(TApiController)
  private
    procedure ListCustomers(Req: THorseRequest; Res: THorseResponse);
    procedure CreateCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure GetCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure ListCustomerAddresses(Req: THorseRequest; Res: THorseResponse);
    procedure CreateCustomerAddress(Req: THorseRequest; Res: THorseResponse);
    procedure GetCustomerAddress(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateCustomerAddress(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteCustomerAddress(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Domain.Customers.Customer, RhemAliceFood.Domain.Customers.Registry,
  RhemAliceFood.Application.Customers.ListCustomers,
  RhemAliceFood.Application.Customers.GetCustomer,
  RhemAliceFood.Application.Customers.CreateCustomer,
  RhemAliceFood.Application.Customers.UpdateCustomer,
  RhemAliceFood.Application.Customers.DeleteCustomer,
  RhemAliceFood.Application.Customers.ListCustomerAddresses,
  RhemAliceFood.Application.Customers.GetCustomerAddress,
  RhemAliceFood.Application.Customers.CreateCustomerAddress,
  RhemAliceFood.Application.Customers.UpdateCustomerAddress,
  RhemAliceFood.Application.Customers.DeleteCustomerAddress,
  RhemAliceFood.Api.Customers.RegistryContracts, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

// sort=campo (ascendente) ou sort=-campo (descendente).
function ReadQuery(const ARequest: THorseRequest; const AFilter: string): TRegistryQuery;
begin
  Result := Default(TRegistryQuery);
  ReadPaging(ARequest, Result.Page, Result.PageSize, Result.Active);
  Result.Search := QueryValue(ARequest, 'q');
  Result.Filter := LowerCase(QueryValue(ARequest, AFilter));
  Result.SortField := QueryValue(ARequest, 'sort');
  if Result.SortField.StartsWith('-') then
  begin
    Result.SortDescending := True;
    Result.SortField := Result.SortField.Substring(1);
  end;
end;

procedure TCustomerRegistryController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/customers', ListCustomers);
  THorse.Post('/v1/companies/:company_id/customers', CreateCustomer);
  THorse.Get('/v1/companies/:company_id/customers/:id', GetCustomer);
  THorse.Put('/v1/companies/:company_id/customers/:id', UpdateCustomer);
  THorse.Delete('/v1/companies/:company_id/customers/:id', DeleteCustomer);
  THorse.Get('/v1/companies/:company_id/customer-addresses', ListCustomerAddresses);
  THorse.Post('/v1/companies/:company_id/customer-addresses', CreateCustomerAddress);
  THorse.Get('/v1/companies/:company_id/customer-addresses/:id', GetCustomerAddress);
  THorse.Put('/v1/companies/:company_id/customer-addresses/:id', UpdateCustomerAddress);
  THorse.Delete('/v1/companies/:company_id/customer-addresses/:id', DeleteCustomerAddress);
end;

procedure TCustomerRegistryController.ListCustomers(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Query: TRegistryQuery;
  Found: TCustomerList;
  Item: TCustomer;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Query := ReadQuery(Req, 'document');
  Found := TApiScope.Resolve<TListCustomers>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Query,
    Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(CustomerResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TCustomerRegistryController.CreateCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Saved: TCustomer;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateCustomer>(Req).Execute(BearerToken(Req), Req.Params['company_id'],
      ParseCustomer(Body, False), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, CustomerResponse(Saved));
end;

procedure TCustomerRegistryController.GetCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Found: TCustomer;
begin
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetCustomer>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, CustomerResponse(Found));
end;

procedure TCustomerRegistryController.UpdateCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TCustomer;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateCustomer>(Req).Execute(BearerToken(Req), Req.Params['company_id'],
      Req.Params['id'], ParseCustomer(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, CustomerResponse(Saved));
end;

procedure TCustomerRegistryController.DeleteCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Expected: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteCustomer>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Req.Params['id'],
    Expected, Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TCustomerRegistryController.ListCustomerAddresses(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Query: TRegistryQuery;
  Found: TAddressList;
  Item: TCustomerAddress;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Query := ReadQuery(Req, 'customer_id');
  // Filtro exato: UUID.
  if (Query.Filter <> '') and not IsCanonicalId(Query.Filter) then
    raise EDomainValidation.Create('invalid_filter:customer_id');
  Found := TApiScope.Resolve<TListCustomerAddresses>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Query,
    Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(CustomerAddressResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TCustomerRegistryController.CreateCustomerAddress(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Saved: TCustomerAddress;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateCustomerAddress>(Req).Execute(BearerToken(Req), Req.Params['company_id'],
      ParseCustomerAddress(Body, False), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, CustomerAddressResponse(Saved));
end;

procedure TCustomerRegistryController.GetCustomerAddress(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Found: TCustomerAddress;
begin
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetCustomerAddress>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, CustomerAddressResponse(Found));
end;

procedure TCustomerRegistryController.UpdateCustomerAddress(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TCustomerAddress;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateCustomerAddress>(Req).Execute(BearerToken(Req), Req.Params['company_id'],
      Req.Params['id'], ParseCustomerAddress(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, CustomerAddressResponse(Saved));
end;

procedure TCustomerRegistryController.DeleteCustomerAddress(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Expected: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteCustomerAddress>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Req.Params['id'],
    Expected, Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
