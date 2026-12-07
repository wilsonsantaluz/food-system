unit RhemAliceFood.Api.Users.Module;

// Composição da feature Users: cada caso de uso por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TUsersModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Users.Repository,
  RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Infrastructure.Security.AccountRecovery,
  RhemAliceFood.Infrastructure.Security.Random,
  RhemAliceFood.Application.Users.ListUsers,
  RhemAliceFood.Application.Users.GetUser,
  RhemAliceFood.Application.Users.DeleteUser,
  RhemAliceFood.Application.Users.GetMyContexts,
  RhemAliceFood.Application.Users.CreateUser,
  RhemAliceFood.Application.Users.InviteUser,
  RhemAliceFood.Application.Users.UpdateUser,
  RhemAliceFood.Application.Users.ResetUserPassword,
  RhemAliceFood.Application.Users.RequestPasswordReset,
  RhemAliceFood.Application.Users.CompletePasswordReset,
  RhemAliceFood.Application.Users.GeneratePin,
  RhemAliceFood.Application.Users.SetPin,
  RhemAliceFood.Application.Users.ClearPin;

class function TUsersModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TListUsers,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TListUsers.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TGetUser,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TGetUser.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TDeleteUser,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TDeleteUser.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TGetMyContexts,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TGetMyContexts.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
      ARequest.Services.AddFactory(TCreateUser,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TCreateUser.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Security.PasswordHasher, Context.Clock);
        end);
      ARequest.Services.AddFactory(TInviteUser,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TInviteUser.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Security.PasswordHasher, Context.Clock, TSystemSecureRandom.Create, TAccountRecovery.Create);
        end);
      ARequest.Services.AddFactory(TUpdateUser,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TUpdateUser.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Clock);
        end);
      ARequest.Services.AddFactory(TResetUserPassword,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TResetUserPassword.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Security.PasswordHasher, Context.Clock);
        end);
      ARequest.Services.AddFactory(TRequestPasswordReset,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TRequestPasswordReset.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, TAccountRecovery.Create);
        end);
      ARequest.Services.AddFactory(TCompletePasswordReset,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TCompletePasswordReset.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Security.PasswordHasher, Context.Clock, TAccountRecovery.Create);
        end);
      ARequest.Services.AddFactory(TGeneratePin,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TGeneratePin.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Security.PasswordHasher, Context.Clock, Context.PinKey, TSystemSecureRandom.Create);
        end);
      ARequest.Services.AddFactory(TSetPin,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TSetPin.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Security.PasswordHasher, Context.Clock, Context.PinKey);
        end);
      ARequest.Services.AddFactory(TClearPin,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TClearPin.Create(Work, TUserRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator, Context.Clock);
        end);
    end;
end;

end.
