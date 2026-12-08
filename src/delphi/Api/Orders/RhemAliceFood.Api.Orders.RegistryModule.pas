unit RhemAliceFood.Api.Orders.RegistryModule;

// Composição da feature Orders: cada caso de uso nasce por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TOrdersRegistryModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Application.Orders.DeliveryZonePorts, RhemAliceFood.Infrastructure.Orders.DeliveryZoneRepository,
  RhemAliceFood.Application.Orders.ListDeliveryZones, RhemAliceFood.Application.Orders.GetDeliveryZone,
  RhemAliceFood.Application.Orders.CreateDeliveryZone, RhemAliceFood.Application.Orders.UpdateDeliveryZone,
  RhemAliceFood.Application.Orders.DeleteDeliveryZone;

procedure AddDeliveryZoneCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TDeliveryZoneUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TDeliveryZoneRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

class function TOrdersRegistryModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddDeliveryZoneCase(ARequest, Context, TListDeliveryZones);
      AddDeliveryZoneCase(ARequest, Context, TGetDeliveryZone);
      AddDeliveryZoneCase(ARequest, Context, TCreateDeliveryZone);
      AddDeliveryZoneCase(ARequest, Context, TUpdateDeliveryZone);
      AddDeliveryZoneCase(ARequest, Context, TDeleteDeliveryZone);
    end;
end;

end.
