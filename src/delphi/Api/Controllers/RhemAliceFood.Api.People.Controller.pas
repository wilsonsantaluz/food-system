unit RhemAliceFood.Api.People.Controller;

// Rotas do contexto Pessoas (contratos HTTP inalterados):
//   /v1/companies/{c}/customers[/{id}]                ?q=nome, telefone ou documento; ?document=
//   /v1/companies/{c}/customer-addresses[/{id}]       ?customer_id=
//   /v1/companies/{c}/customers/{id}/account          ?limit=
//   /v1/companies/{c}/customer-accounts               saldos do fiado e total
//   /v1/establishments/{e}/customers/{id}/receipts    recebimento do fiado
//   /v1/companies/{c}/suppliers[/{id}]                ?document=
//   /v1/companies/{c}/staff-roles[/{id}]              funções da equipe (garçom, caixa...), comissão em bps
// Só transporte: lê DTOs, chama o serviço e escreve a resposta (RhemAliceFood.Api.Core.Json).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TPeopleController = class(TApiController)
  private
    procedure ListCustomers(Req: THorseRequest; Res: THorseResponse);
    procedure GetCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure CreateCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure ListAddresses(Req: THorseRequest; Res: THorseResponse);
    procedure GetAddress(Req: THorseRequest; Res: THorseResponse);
    procedure CreateAddress(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateAddress(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteAddress(Req: THorseRequest; Res: THorseResponse);
    procedure ListBalances(Req: THorseRequest; Res: THorseResponse);
    procedure ReadAccount(Req: THorseRequest; Res: THorseResponse);
    procedure ReceivePayment(Req: THorseRequest; Res: THorseResponse);
    procedure ListSuppliers(Req: THorseRequest; Res: THorseResponse);
    procedure GetSupplier(Req: THorseRequest; Res: THorseResponse);
    procedure CreateSupplier(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateSupplier(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteSupplier(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.People.Dtos, RhemAliceFood.Application.People.CustomerService,
  RhemAliceFood.Application.People.SupplierService, RhemAliceFood.Application.People.ReceiveCustomerPayment,
  RhemAliceFood.Domain.People.StaffRole, RhemAliceFood.Application.People.StaffRoleService,
  RhemAliceFood.Api.Core.RecordRoutes,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources,
  RhemAliceFood.Api.Core.Json;

function Customers(const AReq: THorseRequest): TCustomerService;
begin
  Result := TApiScope.Resolve<TCustomerService>(AReq);
end;

function Suppliers(const AReq: THorseRequest): TSupplierService;
begin
  Result := TApiScope.Resolve<TSupplierService>(AReq);
end;

type
  TBody = record
    // Corpo JSON lido como DTO; o objeto JSON é liberado aqui.
    class function Read<T: record>(const AReq: THorseRequest; const ARequireActive: Boolean): T; static;
  end;

class function TBody.Read<T>(const AReq: THorseRequest; const ARequireActive: Boolean): T;
var
  Body: TJSONObject;
begin
  Body := ReadJsonObject(AReq);
  try
    Result := TJson.Read<T>(Body, ARequireActive);
  finally
    Body.Free;
  end;
end;

procedure WriteCreated(const AReq: THorseRequest; const ARes: THorseResponse; const AId: string;
  const AVersion: Integer; const ABody: TJSONObject);
begin
  ARes.AddHeader('Location', AReq.RawWebRequest.PathInfo + '/' + AId);
  WriteEtag(ARes, AVersion);
  WriteJson(ARes, 201, ABody);
end;

procedure WriteSaved(const ARes: THorseResponse; const AVersion: Integer; const ABody: TJSONObject);
begin
  WriteEtag(ARes, AVersion);
  WriteJson(ARes, 200, ABody);
end;

procedure TPeopleController.RegisterRoutes;
begin
  TRecordRoutes<TStaffRoleData, TStaffRole>.Register('/v1/companies/:company_id/staff-roles',
    TStaffRoleService, [], []);
  TRecordRoutes<TStaffAssignmentData, TStaffAssignment>.Register('/v1/companies/:company_id/staff-assignments',
    TStaffAssignmentService, ['user_id', 'staff_role_id'], []);
  THorse.Get('/v1/companies/:company_id/customers', ListCustomers);
  THorse.Post('/v1/companies/:company_id/customers', CreateCustomer);
  THorse.Get('/v1/companies/:company_id/customers/:id', GetCustomer);
  THorse.Put('/v1/companies/:company_id/customers/:id', UpdateCustomer);
  THorse.Delete('/v1/companies/:company_id/customers/:id', DeleteCustomer);
  THorse.Get('/v1/companies/:company_id/customers/:id/account', ReadAccount);
  THorse.Get('/v1/companies/:company_id/customer-accounts', ListBalances);
  THorse.Post('/v1/establishments/:establishment_id/customers/:id/receipts', ReceivePayment);
  THorse.Get('/v1/companies/:company_id/customer-addresses', ListAddresses);
  THorse.Post('/v1/companies/:company_id/customer-addresses', CreateAddress);
  THorse.Get('/v1/companies/:company_id/customer-addresses/:id', GetAddress);
  THorse.Put('/v1/companies/:company_id/customer-addresses/:id', UpdateAddress);
  THorse.Delete('/v1/companies/:company_id/customer-addresses/:id', DeleteAddress);
  THorse.Get('/v1/companies/:company_id/suppliers', ListSuppliers);
  THorse.Post('/v1/companies/:company_id/suppliers', CreateSupplier);
  THorse.Get('/v1/companies/:company_id/suppliers/:id', GetSupplier);
  THorse.Put('/v1/companies/:company_id/suppliers/:id', UpdateSupplier);
  THorse.Delete('/v1/companies/:company_id/suppliers/:id', DeleteSupplier);
end;

{ Clientes }

procedure TPeopleController.ListCustomers(Req: THorseRequest; Res: THorseResponse);
var
  Query: TListQuery;
  Found: TListResult<TCustomerDto>;
begin
  Query := ReadListQuery(Req, [], ['document']);
  Found := Customers(Req).ListCustomers(RequestCaller(Req), Req.Params['company_id'], Query);
  WriteJson(Res, 200, ListEnvelope(TJson.FromArray<TCustomerDto>(Found.Items), Query.Page, Query.PageSize,
    Found.Total));
end;

procedure TPeopleController.GetCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Found: TCustomerDto;
begin
  Found := Customers(Req).GetCustomer(RequestCaller(Req), Req.Params['company_id'], Req.Params['id']);
  WriteSaved(Res, Found.Version, TJson.From<TCustomerDto>(Found));
end;

procedure TPeopleController.CreateCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Saved: TCustomerDto;
begin
  Saved := Customers(Req).CreateCustomer(RequestCaller(Req), Req.Params['company_id'],
    TBody.Read<TCustomerInput>(Req, False));
  WriteCreated(Req, Res, Saved.Id, Saved.Version, TJson.From<TCustomerDto>(Saved));
end;

procedure TPeopleController.UpdateCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Expected: Integer;
  Saved: TCustomerDto;
begin
  Expected := ReadIfMatch(Req);
  Saved := Customers(Req).UpdateCustomer(RequestCaller(Req), Req.Params['company_id'], Req.Params['id'],
    TBody.Read<TCustomerInput>(Req, True), Expected);
  WriteSaved(Res, Saved.Version, TJson.From<TCustomerDto>(Saved));
end;

procedure TPeopleController.DeleteCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Customers(Req).DeleteCustomer(RequestCaller(Req), Req.Params['company_id'], Req.Params['id'], Expected);
  WriteNoContent(Res);
end;

{ Endereços }

procedure TPeopleController.ListAddresses(Req: THorseRequest; Res: THorseResponse);
var
  Query: TListQuery;
  Found: TListResult<TCustomerAddressDto>;
begin
  // Filtro exato por UUID (invalid_filter:customer_id).
  Query := ReadListQuery(Req, ['customer_id'], []);
  Found := Customers(Req).ListAddresses(RequestCaller(Req), Req.Params['company_id'], Query);
  WriteJson(Res, 200, ListEnvelope(TJson.FromArray<TCustomerAddressDto>(Found.Items), Query.Page, Query.PageSize,
    Found.Total));
end;

procedure TPeopleController.GetAddress(Req: THorseRequest; Res: THorseResponse);
var
  Found: TCustomerAddressDto;
begin
  Found := Customers(Req).GetAddress(RequestCaller(Req), Req.Params['company_id'], Req.Params['id']);
  WriteSaved(Res, Found.Version, TJson.From<TCustomerAddressDto>(Found));
end;

procedure TPeopleController.CreateAddress(Req: THorseRequest; Res: THorseResponse);
var
  Saved: TCustomerAddressDto;
begin
  Saved := Customers(Req).CreateAddress(RequestCaller(Req), Req.Params['company_id'],
    TBody.Read<TCustomerAddressInput>(Req, False));
  WriteCreated(Req, Res, Saved.Id, Saved.Version, TJson.From<TCustomerAddressDto>(Saved));
end;

procedure TPeopleController.UpdateAddress(Req: THorseRequest; Res: THorseResponse);
var
  Expected: Integer;
  Saved: TCustomerAddressDto;
begin
  Expected := ReadIfMatch(Req);
  Saved := Customers(Req).UpdateAddress(RequestCaller(Req), Req.Params['company_id'], Req.Params['id'],
    TBody.Read<TCustomerAddressInput>(Req, True), Expected);
  WriteSaved(Res, Saved.Version, TJson.From<TCustomerAddressDto>(Saved));
end;

procedure TPeopleController.DeleteAddress(Req: THorseRequest; Res: THorseResponse);
var
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Customers(Req).DeleteAddress(RequestCaller(Req), Req.Params['company_id'], Req.Params['id'], Expected);
  WriteNoContent(Res);
end;

{ Conta-corrente }

procedure TPeopleController.ListBalances(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TCustomerBalancesDto>(Customers(Req).ListBalances(RequestCaller(Req),
    Req.Params['company_id'])));
end;

procedure TPeopleController.ReadAccount(Req: THorseRequest; Res: THorseResponse);
var
  Limit: Integer;
  Text: string;
begin
  Text := QueryValue(Req, 'limit');
  Limit := DefaultLedgerLimit;
  if (Text <> '') and not TryStrToInt(Text, Limit) then
    raise EResourceValidation.Create('invalid_filter');
  WriteJson(Res, 200, TJson.From<TCustomerAccountDto>(Customers(Req).GetAccount(RequestCaller(Req),
    Req.Params['company_id'], Req.Params['id'], Limit)));
end;

// Corpo do recebimento: inteiro obrigatório e textos opcionais (podem vir em branco).
function ReadReceipt(const AReq: THorseRequest): TReceivePaymentInput;
var
  Body: TJSONObject;

  function OptionalText(const AName: string): string;
  var
    Value: TJSONValue;
  begin
    Value := Body.GetValue(AName);
    if (Value = nil) or (Value is TJSONNull) then
      Exit('');
    if not (Value is TJSONString) then
      raise EResourceValidation.Create('invalid_field:' + AName);
    Result := Trim(Value.Value);
  end;

  function Amount: Int64;
  var
    Value: TJSONValue;
  begin
    Value := Body.GetValue('amount_cents');
    if (Value = nil) or (Value is TJSONNull) then
      raise EResourceValidation.Create('required_field:amount_cents');
    if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Result) then
      raise EResourceValidation.Create('invalid_field:amount_cents');
  end;

begin
  Body := ReadJsonObject(AReq);
  try
    RequireOnlyFields(Body, ['payment_method_id', 'amount_cents', 'reference', 'note', 'idempotency_key']);
    Result.PaymentMethodId := TextField(Body, 'payment_method_id');
    Result.AmountCents := Amount;
    Result.Reference := OptionalText('reference');
    Result.Note := OptionalText('note');
    Result.IdempotencyKey := TextField(Body, 'idempotency_key');
  finally
    Body.Free;
  end;
end;

procedure TPeopleController.ReceivePayment(Req: THorseRequest; Res: THorseResponse);
var
  Account: TCustomerAccountDto;
begin
  Account := TApiScope.Resolve<TReceiveCustomerPayment>(Req).Execute(RequestCaller(Req),
    Req.Params['establishment_id'], Req.Params['id'], ReadReceipt(Req));
  WriteJson(Res, 201, TJson.From<TCustomerAccountDto>(Account));
end;

{ Fornecedores }

procedure TPeopleController.ListSuppliers(Req: THorseRequest; Res: THorseResponse);
var
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TSupplierDto>;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Query := ReadListQuery(Req, [], ['document']);
  Found := Suppliers(Req).List(RequestCaller(Req), ScopeId, Query);
  WriteJson(Res, 200, ListEnvelope(TJson.FromArray<TSupplierDto>(Found.Items), Query.Page, Query.PageSize,
    Found.Total));
end;

procedure TPeopleController.GetSupplier(Req: THorseRequest; Res: THorseResponse);
var
  ScopeId: string;
  Found: TSupplierDto;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Found := Suppliers(Req).Get(RequestCaller(Req), ScopeId, Req.Params['id']);
  WriteSaved(Res, Found.Version, TJson.From<TSupplierDto>(Found));
end;

procedure TPeopleController.CreateSupplier(Req: THorseRequest; Res: THorseResponse);
var
  ScopeId: string;
  Saved: TSupplierDto;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Saved := Suppliers(Req).CreateSupplier(RequestCaller(Req), ScopeId, TBody.Read<TSupplierInput>(Req, False));
  WriteCreated(Req, Res, Saved.Id, Saved.Version, TJson.From<TSupplierDto>(Saved));
end;

procedure TPeopleController.UpdateSupplier(Req: THorseRequest; Res: THorseResponse);
var
  ScopeId: string;
  Expected: Integer;
  Saved: TSupplierDto;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Expected := ReadIfMatch(Req);
  Saved := Suppliers(Req).UpdateSupplier(RequestCaller(Req), ScopeId, Req.Params['id'],
    TBody.Read<TSupplierInput>(Req, True), Expected);
  WriteSaved(Res, Saved.Version, TJson.From<TSupplierDto>(Saved));
end;

procedure TPeopleController.DeleteSupplier(Req: THorseRequest; Res: THorseResponse);
var
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Expected := ReadIfMatch(Req);
  Suppliers(Req).DeleteSupplier(RequestCaller(Req), ScopeId, Req.Params['id'], Expected);
  WriteNoContent(Res);
end;

end.
