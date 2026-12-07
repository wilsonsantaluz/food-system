unit RhemAliceFood.Api.Organization.Module;

// Composição da feature Organization: cada caso de uso com contexto de persistência próprio
// (Trysil/TAppDbContext) e repositórios por entidade.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TOrganizationModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Organization.UseCase,
  RhemAliceFood.Application.Organization.GetOrganization,
  RhemAliceFood.Application.Organization.ListOrganizations,
  RhemAliceFood.Application.Organization.CreateOrganization,
  RhemAliceFood.Application.Organization.UpdateOrganization,
  RhemAliceFood.Infrastructure.Context.AppDbContext,
  RhemAliceFood.Infrastructure.Organization.Access,
  RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository,
  RhemAliceFood.Infrastructure.Organization.CompanyRepository,
  RhemAliceFood.Infrastructure.Organization.EstablishmentRepository,
  RhemAliceFood.Infrastructure.Audit.Log;

procedure Register(const ARequest: THorseRequest; const AClass: TOrganizationUseCaseClass;
  const AContext: TModuleContext);
var
  Context: TModuleContext;
  UseCaseClass: TOrganizationUseCaseClass;
begin
  Context := AContext;
  UseCaseClass := AClass;
  ARequest.Services.AddFactory(UseCaseClass,
    function: TObject
    var
      Db: TAppDbContext;
      Work: IUnitOfWork;
    begin
      Db := TAppDbContext.Create(Context.Config);
      Work := Db;
      Result := UseCaseClass.Create(Work,
        TEconomicGroupRepository.Create(Db),
        TCompanyRepository.Create(Db),
        TEstablishmentRepository.Create(Db),
        TOrganizationAccessService.Create(Db, Context.Clock, Context.IdleSeconds),
        TAuditRepository.Create(Db),
        Context.Security.CreateAuthenticator);
    end);
end;

class function TOrganizationModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  TAppDbContext.RegisterDatabase(Context.Config);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      Register(ARequest, TGetOrganization, Context);
      Register(ARequest, TListOrganizations, Context);
      Register(ARequest, TCreateOrganization, Context);
      Register(ARequest, TUpdateOrganization, Context);
    end;
end;

end.
