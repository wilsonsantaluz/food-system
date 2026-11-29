program RhemAliceFood.AdminTool;
{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, Winapi.Windows, FireDAC.Stan.Error,
  RhemAliceFood.Domain.Exceptions in 'Domain\Exceptions\RhemAliceFood.Domain.Exceptions.pas',
  RhemAliceFood.Application.Interfaces.UnitOfWork in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.UnitOfWork.pas',
  RhemAliceFood.Application.Services.Security in 'Application\Services\RhemAliceFood.Application.Services.Security.pas',
  RhemAliceFood.Infrastructure.Context.Database in 'Infrastructure\Context\RhemAliceFood.Infrastructure.Context.Database.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Migrations.SampleData in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.SampleData.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
  RhemAliceFood.Infrastructure.Repositories.Identity in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Identity.pas',
  RhemAliceFood.Bootstrap.Security in 'Bootstrap\RhemAliceFood.Bootstrap.Security.pas';

function ReadPassword: string;
var Input: THandle; Mode: DWORD; Console: Boolean;
begin
  Input := GetStdHandle(STD_INPUT_HANDLE);
  Console := GetConsoleMode(Input, Mode);
  if Console and not SetConsoleMode(Input, Mode and not ENABLE_ECHO_INPUT) then
    RaiseLastOSError;
  try ReadLn(Result);
  finally
    if Console then
    begin
      if not SetConsoleMode(Input, Mode) then RaiseLastOSError;
      WriteLn;
    end;
  end;
end;

var
  Config: TDatabaseConfig;
  Database: TSqliteUnitOfWork;
  Factory: ISecurityServiceFactory;
  Service: TSecurityService;
  Command, Expected, Confirmation, Login, DisplayName, Password, Repeated, RequestId: string;
begin
  try
    if (ParamCount <> 1) or not ((ParamStr(1) = 'bootstrap') or (ParamStr(1) = 'recover') or
      (ParamStr(1) = 'sample')) then
      raise ESecurityValidation.Create('Uso: RhemAliceFood.AdminTool.exe bootstrap|recover|sample. Senhas somente pela entrada padrao.');
    Command := ParamStr(1);
    Config := TDatabaseConfig.FromEnvironment;
    WriteLn('Banco local: ' + Config.DatabasePath);
    if Command = 'sample' then
    begin
      // Dados sinteticos de exemplo (restaurante ficticio). Migracao versionada com historico
      // proprio (sample_migrations); repetir o comando nao duplica nada. Nao cria usuarios.
      WriteLn('Carrega dados FICTICIOS de exemplo (Restaurante Sabor da Casa) para testes e demonstracao.');
      WriteLn('Nao use em banco de producao com dados reais.');
      WriteLn('Para confirmar, digite exatamente: CARREGAR EXEMPLO');
      ReadLn(Confirmation);
      if Confirmation <> 'CARREGAR EXEMPLO' then raise ESecurityValidation.Create('confirmation_required');
      Database := TSqliteUnitOfWork.Create(Config);
      try
        TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
        TMigrationRunner.Apply(Database.Connection, TSampleMigrations.All, 'sample_migrations');
      finally Database.Free; end;
      WriteLn('Dados de exemplo disponiveis. Entre com o administrador criado pelo bootstrap.');
      Exit;
    end;
    WriteLn('Execute somente como responsavel local, com permissao Windows sobre este diretorio.');
    if Command = 'bootstrap' then Expected := 'CRIAR ADMINISTRADOR'
    else
    begin
      Expected := 'RECUPERAR ADMINISTRADOR';
      WriteLn('Recuperacao local: redefinira a senha do administrador inicial e revogara suas sessoes.');
      WriteLn('Este procedimento nao substitui a futura redefinicao por administrador autenticado.');
    end;
    WriteLn('Para confirmar, digite exatamente: ' + Expected);
    ReadLn(Confirmation);
    if Confirmation <> Expected then raise ESecurityValidation.Create('confirmation_required');
    Write('Login: '); ReadLn(Login);
    DisplayName := '';
    if Command = 'bootstrap' then begin Write('Nome de exibicao: '); ReadLn(DisplayName); end;
    Write('Nova senha (minimo 15 caracteres): '); Password := ReadPassword;
    Write('Repita a senha: '); Repeated := ReadPassword;
    if Password <> Repeated then raise ESecurityValidation.Create('password_confirmation_mismatch');
    Database := TSqliteUnitOfWork.Create(Config);
    try TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
    finally Database.Free; end;
    Factory := TIdentityServiceFactory.Create(Config, TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
    Service := Factory.CreateService;
    try
      RequestId := GUIDToString(TGUID.NewGuid);
      if Command = 'bootstrap' then
        Service.Bootstrap(Login, DisplayName, Password, RequestId)
      else Service.RecoverInitialAdministrator(Login, Password, RequestId);
      WriteLn('Operacao local concluida. Request ID: ' + RequestId);
    finally Service.Free; Password := ''; Repeated := ''; end;
  except
    on E: ESecurityValidation do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
    on E: EBootstrapUnavailable do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
    on E: EInOutError do begin WriteLn(ErrOutput, 'io_failed: ' + E.Message); ExitCode := 1; end;
    on E: EFDDBEngineException do
    begin
      if E.ErrorCount > 0 then WriteLn(ErrOutput, 'database_failed: ' + IntToStr(E.Errors[0].ErrorCode))
      else WriteLn(ErrOutput, 'database_failed');
      ExitCode := 1;
    end;
    on E: Exception do
    begin
      // Database/provider exception messages may contain parameter values.
      WriteLn(ErrOutput, 'operation_failed: ' + E.ClassName); ExitCode := 1;
    end;
  end;
end.
