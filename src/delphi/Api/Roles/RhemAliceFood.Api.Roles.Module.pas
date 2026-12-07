unit RhemAliceFood.Api.Roles.Module;

// Composição da feature Roles: cada caso de uso por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TRolesModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Roles.Repository,
  RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Application.Roles.ListPermissions,
  RhemAliceFood.Application.Roles.ListRoles,
  RhemAliceFood.Application.Roles.GetRole,
  RhemAliceFood.Application.Roles.CreateRole,
  RhemAliceFood.Application.Roles.UpdateRole,
  RhemAliceFood.Application.Roles.ListRoleBindings,
  RhemAliceFood.Application.Roles.CreateRoleBinding,
  RhemAliceFood.Application.Roles.DeleteRoleBinding;

class function TRolesModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TListPermissions,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TListPermissions.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TListRoles,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TListRoles.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TGetRole,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TGetRole.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TCreateRole,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TCreateRole.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TUpdateRole,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TUpdateRole.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TListRoleBindings,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TListRoleBindings.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TCreateRoleBinding,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TCreateRoleBinding.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TDeleteRoleBinding,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TDeleteRoleBinding.Create(Work, TRoleRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
    end;
end;

end.
