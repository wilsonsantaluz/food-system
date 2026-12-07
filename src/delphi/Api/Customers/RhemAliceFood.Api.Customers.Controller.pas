unit RhemAliceFood.Api.Customers.Controller;

// Conta-corrente do cliente (fiado, Fase 3). O cadastro é declarativo:
//   /v1/companies/{c}/customers[?q=nome, telefone ou documento]   e   /v1/companies/{c}/customer-addresses
// Aqui ficam:
//   GET  /v1/companies/{c}/customers/{id}/account[?limit=50]   extrato: limite, saldo, disponível
//                                                               e os últimos lançamentos (customers.read)
//   POST /v1/establishments/{e}/customers/{id}/receipts        {payment_method_id, amount_cents,
//                                                               reference?, note?, idempotency_key}
// O recebimento exige o caixa aberto de quem recebe (409 cash_not_open) e a permissão
// payments.write; entra no caixa na forma usada e abate o saldo (422 amount_exceeds_balance).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TCustomersController = class(TApiController)
  private
    procedure ReadAccount(Req: THorseRequest; Res: THorseResponse);
    procedure Receive(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Application.Customers.Types,
  RhemAliceFood.Application.Customers.GetCustomerAccount, RhemAliceFood.Application.Customers.ReceiveCustomerPayment,
  RhemAliceFood.Api.Customers.Contracts, RhemAliceFood.Api.Common, RhemAliceFood.Api.Core.RequestContext;

procedure TCustomersController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/customers/:id/account', ReadAccount);
  THorse.Post('/v1/establishments/:establishment_id/customers/:id/receipts', Receive);
end;

procedure TCustomersController.ReadAccount(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Limit: Integer;
  Text: string;
begin
  Context := TApiRequestContext.Current(Req);
  Text := QueryValue(Req, 'limit');
  Limit := DefaultLedgerLimit;
  if (Text <> '') and not TryStrToInt(Text, Limit) then
    raise EResourceValidation.Create('invalid_filter');
  WriteJson(Res, 200, CustomerAccountResponse(TApiScope.Resolve<TGetCustomerAccount>(Req).Execute(BearerToken(Req), Req.Params['company_id'],
    Req.Params['id'], Limit, Context.RequestId, Context.RemoteIp)));
end;

procedure TCustomersController.Receive(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Account: TCustomerAccount;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Account := TApiScope.Resolve<TReceiveCustomerPayment>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], Req.Params['id'], ParseReceivePayment(Body), Context.RequestId,
      Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteJson(Res, 201, CustomerAccountResponse(Account));
end;

end.
