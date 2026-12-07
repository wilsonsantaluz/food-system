unit RhemAliceFood.Api.Customers.Module;

// Composição da feature Customers: cada caso de uso nasce por requisição, com conexão própria,
// e os adaptadores ligam as portas da feature a caixa, escopo e auditoria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TCustomersModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records, RhemAliceFood.Application.Services.Orders,
  RhemAliceFood.Application.Customers.Ports, RhemAliceFood.Application.Customers.GetCustomerAccount,
  RhemAliceFood.Application.Customers.ReceiveCustomerPayment, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Customers.Repository, RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Infrastructure.Repositories.Orders;

type
  TCustomerScopeAdapter = class(TInterfacedObject, ICustomerScope)
  private
    FRecords: IRecordRepository;
  public
    constructor Create(const ARecords: IRecordRepository);
    function CompanyExists(const ACompanyId: string): Boolean;
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

  TCustomerCashDeskAdapter = class(TInterfacedObject, ICustomerCashDesk)
  private
    FOrders: IOrderRepository;
  public
    constructor Create(const AOrders: IOrderRepository);
    function LockOpenSession(const AEstablishmentId, AUserId: string): string;
    function FindMethod(const ACompanyId, AId: string; out AMethod: TReceiptMethod): Boolean;
  end;

constructor TCustomerScopeAdapter.Create(const ARecords: IRecordRepository);
begin
  inherited Create;
  FRecords := ARecords;
end;

function TCustomerScopeAdapter.CompanyExists(const ACompanyId: string): Boolean;
begin
  Result := FRecords.CompanyExists(ACompanyId);
end;

function TCustomerScopeAdapter.ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
begin
  Result := FRecords.ResolveEstablishment(AEstablishmentId, ACompanyId);
end;

procedure TCustomerScopeAdapter.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  FRecords.Audit(AAction, AResourceId, AContext);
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

class function TCustomersModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TGetCustomerAccount,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
          Sessions: ISessionAuthenticator;
        begin
          Sessions := TSessionAuthenticator.Create(Context.Security.CreateService);
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TGetCustomerAccount.Create(Work, TCustomerRepository.Create(Database.Connection),
            TCustomerScopeAdapter.Create(TRecordRepository.Create(Database.Connection)),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds), Sessions);
        end);
      ARequest.Services.AddFactory(TReceiveCustomerPayment,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
          Sessions: ISessionAuthenticator;
        begin
          Sessions := TSessionAuthenticator.Create(Context.Security.CreateService);
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TReceiveCustomerPayment.Create(Work, TCustomerRepository.Create(Database.Connection),
            TCustomerScopeAdapter.Create(TRecordRepository.Create(Database.Connection)),
            TCustomerCashDeskAdapter.Create(TOrderRepository.Create(Database.Connection)),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds), Sessions);
        end);
    end;
end;

end.
