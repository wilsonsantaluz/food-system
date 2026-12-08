unit RhemAliceFood.Bootstrap.Services;

// Composição dos serviços de aplicação dos contextos migrados (ADR-0028). Uma factory por
// serviço, não por operação. Cada serviço nasce por requisição com o próprio TAppDbContext
// (conexão, transação e entidades), e o Horse o libera ao fim da requisição.
// Contextos ainda não migrados continuam em Api.<Feature>.Module.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TServiceRegistry = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.People.CustomerService, RhemAliceFood.Application.People.SupplierService,
  RhemAliceFood.Application.People.ReceiveCustomerPayment,
  RhemAliceFood.Infrastructure.Core.AppDbContext, RhemAliceFood.Infrastructure.Organization.ScopeDirectory,
  RhemAliceFood.Infrastructure.Organization.Authorizer, RhemAliceFood.Infrastructure.Orders.Repository,
  RhemAliceFood.Infrastructure.People.Repositories, RhemAliceFood.Infrastructure.People.CustomerLedger;

type
  // Dependências comuns de um serviço no escopo empresa/filial, todas sobre o mesmo contexto.
  TScopedDeps = record
    Db: TAppDbContext;
    Work: IUnitOfWork;
    Directory: IScopeDirectory;
    Authorizer: IAuthorizer;
    Sessions: ISessionAuthenticator;
    class function Create(const AContext: TModuleContext): TScopedDeps; static;
  end;

  // Caixa e formas de pagamento vistos pelo recebimento do fiado (repositório de pedidos).
  TCustomerCashDeskAdapter = class(TInterfacedObject, ICustomerCashDesk)
  private
    FOrders: IOrderRepository;
  public
    constructor Create(const AOrders: IOrderRepository);
    function LockOpenSession(const AEstablishmentId, AUserId: string): string;
    function FindMethod(const ACompanyId, AId: string; out AMethod: TReceiptMethod): Boolean;
  end;

class function TScopedDeps.Create(const AContext: TModuleContext): TScopedDeps;
begin
  Result.Db := TAppDbContext.Create(AContext.Config);
  Result.Work := Result.Db;
  Result.Directory := TScopeDirectory.Create(Result.Db.Connection);
  Result.Authorizer := TScopedAuthorizer.Create(Result.Db.Connection, AContext.IdleSeconds);
  Result.Sessions := AContext.Security.CreateAuthenticator;
end;

constructor TCustomerCashDeskAdapter.Create(const AOrders: IOrderRepository);
begin
  inherited Create;
  FOrders := AOrders;
end;

function TCustomerCashDeskAdapter.LockOpenSession(const AEstablishmentId, AUserId: string): string;
begin
  Result := FOrders.LockOpenCashSession(AEstablishmentId, AUserId);
end;

function TCustomerCashDeskAdapter.FindMethod(const ACompanyId, AId: string; out AMethod: TReceiptMethod): Boolean;
var
  Info: TPaymentMethodInfo;
begin
  Result := FOrders.FindPaymentMethod(ACompanyId, AId, Info);
  AMethod := Default(TReceiptMethod);
  if not Result then
    Exit;
  AMethod.Id := Info.Id;
  AMethod.Active := Info.Active;
  AMethod.RequiresReference := Info.RequiresReference;
  AMethod.OnAccount := Info.OnAccount;
end;

class function TServiceRegistry.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  TAppDbContext.RegisterDatabase(Context.Config);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      // Pessoas
      ARequest.Services.AddFactory(TCustomerService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TCustomerService.Create(Deps.Work, TCustomerRepository.Create(Deps.Db),
            TCustomerAddressRepository.Create(Deps.Db), TCustomerLedger.Create(Deps.Db), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
      ARequest.Services.AddFactory(TSupplierService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TSupplierService.Create(Deps.Work, TSupplierRepository.Create(Deps.Db), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
      ARequest.Services.AddFactory(TReceiveCustomerPayment,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TReceiveCustomerPayment.Create(Deps.Work, TCustomerLedger.Create(Deps.Db),
            TCustomerCashDeskAdapter.Create(TOrderRepository.Create(Deps.Db.Connection)), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
    end;
end;

end.
