unit RhemAliceFood.Api.Cash.RegistryModule;

// Composição da feature Cash: cada caso de uso nasce por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TCashRegistryModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Application.Cash.PaymentMethodPorts, RhemAliceFood.Infrastructure.Cash.PaymentMethodRepository,
  RhemAliceFood.Application.Cash.ListPaymentMethods, RhemAliceFood.Application.Cash.GetPaymentMethod,
  RhemAliceFood.Application.Cash.CreatePaymentMethod, RhemAliceFood.Application.Cash.UpdatePaymentMethod,
  RhemAliceFood.Application.Cash.DeletePaymentMethod;

procedure AddPaymentMethodCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TPaymentMethodUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TPaymentMethodRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

class function TCashRegistryModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddPaymentMethodCase(ARequest, Context, TListPaymentMethods);
      AddPaymentMethodCase(ARequest, Context, TGetPaymentMethod);
      AddPaymentMethodCase(ARequest, Context, TCreatePaymentMethod);
      AddPaymentMethodCase(ARequest, Context, TUpdatePaymentMethod);
      AddPaymentMethodCase(ARequest, Context, TDeletePaymentMethod);
    end;
end;

end.
