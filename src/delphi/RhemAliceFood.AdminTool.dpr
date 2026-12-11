program RhemAliceFood.AdminTool;
{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, Winapi.Windows, FireDAC.Stan.Error,
  RhemAliceFood.Domain.Core.Exceptions in 'Domain\Core\RhemAliceFood.Domain.Core.Exceptions.pas',
  RhemAliceFood.Application.Core.UnitOfWork in 'Application\Core\RhemAliceFood.Application.Core.UnitOfWork.pas',
  RhemAliceFood.Application.Core.Errors in 'Application\Core\RhemAliceFood.Application.Core.Errors.pas',
  RhemAliceFood.Application.Core.Access in 'Application\Core\RhemAliceFood.Application.Core.Access.pas',
  RhemAliceFood.Application.Core.Random in 'Application\Core\RhemAliceFood.Application.Core.Random.pas',
  RhemAliceFood.Application.Identity.AuthenticateSession in 'Application\Identity\RhemAliceFood.Application.Identity.AuthenticateSession.pas',
  RhemAliceFood.Application.Identity.BootstrapAdministrator in 'Application\Identity\RhemAliceFood.Application.Identity.BootstrapAdministrator.pas',
  RhemAliceFood.Application.Identity.Credentials in 'Application\Identity\RhemAliceFood.Application.Identity.Credentials.pas',
  RhemAliceFood.Application.Identity.Ports in 'Application\Identity\RhemAliceFood.Application.Identity.Ports.pas',
  RhemAliceFood.Application.Identity.RecoverAdministrator in 'Application\Identity\RhemAliceFood.Application.Identity.RecoverAdministrator.pas',
  RhemAliceFood.Application.Identity.SignIn in 'Application\Identity\RhemAliceFood.Application.Identity.SignIn.pas',
  RhemAliceFood.Application.Identity.SignOut in 'Application\Identity\RhemAliceFood.Application.Identity.SignOut.pas',
  RhemAliceFood.Application.Identity.SessionHandoff in 'Application\Identity\RhemAliceFood.Application.Identity.SessionHandoff.pas',
  RhemAliceFood.Application.Identity.Types in 'Application\Identity\RhemAliceFood.Application.Identity.Types.pas',
  RhemAliceFood.Infrastructure.Core.Database in 'Infrastructure\Core\RhemAliceFood.Infrastructure.Core.Database.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Migrations.SampleData in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.SampleData.pas',
  RhemAliceFood.Infrastructure.Migrations.ConsumerImport in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.ConsumerImport.pas',
  RhemAliceFood.Infrastructure.Migrations.SqliteImport in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.SqliteImport.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
  RhemAliceFood.Infrastructure.Identity.Repository in 'Infrastructure\Identity\RhemAliceFood.Infrastructure.Identity.Repository.pas',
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

// Fotos de demonstracao: <exe>\demo-images\<Codigo>.jpg vira <banco>\images\<id>.bin, so para as imagens que a
// migracao de exemplo gravou na tabela e que ainda nao tem arquivo. Sem a pasta, o exemplo segue sem fotos.
function CopySampleImages(ADatabase: TDbUnitOfWork; const AConfig: TDatabaseConfig): Integer;
var
  Source, Target, ImagesDir: string;
  Image: TSampleImage;
begin
  Result := 0;
  Source := TPath.Combine(ExtractFilePath(ParamStr(0)), 'demo-images');
  if not TDirectory.Exists(Source) then
    Exit;
  ImagesDir := TPath.Combine(ExtractFileDir(AConfig.DatabasePath), 'images');
  for Image in SampleImages do
  begin
    Target := TPath.Combine(ImagesDir, Image.Id + '.bin');
    if TFile.Exists(Target) or not TFile.Exists(TPath.Combine(Source, Image.Code + '.jpg')) then
      Continue;
    if Integer(ADatabase.Connection.ExecSQLScalar('SELECT COUNT(*) FROM product_images WHERE id = :i', [Image.Id])) = 0 then
      Continue;
    TDirectory.CreateDirectory(ImagesDir);
    TFile.Copy(TPath.Combine(Source, Image.Code + '.jpg'), Target);
    Inc(Result);
  end;
end;

var
  Config: TDatabaseConfig;
  Database: TDbUnitOfWork;
  Factory: TIdentityServiceFactory;
  Owner: IIdentityFactory;
  Bootstrapper: TBootstrapAdministrator;
  Recoverer: TRecoverAdministrator;
  Command, Expected, Confirmation, Login, DisplayName, Password, Repeated, RequestId, Source: string;
  Imported: TImportSummary;
  Consumer: TConsumerImportSummary;
begin
  try
    if (ParamCount < 1) or (ParamCount > 2) or not ((ParamStr(1) = 'bootstrap') or (ParamStr(1) = 'recover') or
      (ParamStr(1) = 'sample') or (ParamStr(1) = 'import-sqlite') or (ParamStr(1) = 'import-consumer')) or
      ((ParamCount = 2) and (ParamStr(1) <> 'import-sqlite') and (ParamStr(1) <> 'import-consumer')) then
      raise ESecurityValidation.Create('Uso: RhemAliceFood.AdminTool.exe bootstrap|recover|sample|import-sqlite [arquivo]|import-consumer <CONSUMER.FDB>. ' +
        'Senhas somente pela entrada padrao.');
    Command := ParamStr(1);
    Config := TDatabaseConfig.FromEnvironment;
    WriteLn('Banco local: ' + Config.DatabasePath);
    if Command = 'import-consumer' then
    begin
      // Cardápio do Consumer para a empresa de exemplo (decisão C1): SUBSTITUI o catálogo dela.
      if ParamCount <> 2 then raise ESecurityValidation.Create('consumer_file_required');
      WriteLn('Importa o cardapio de ' + ParamStr(2) + ' (copia lida; o arquivo nao e alterado)');
      WriteLn('e SUBSTITUI todo o catalogo da empresa ' + SampleCompanyId + '.');
      WriteLn('Para confirmar, digite exatamente: IMPORTAR CONSUMER');
      ReadLn(Confirmation);
      if Confirmation <> 'IMPORTAR CONSUMER' then raise ESecurityValidation.Create('confirmation_required');
      Database := TDbUnitOfWork.Create(Config);
      try TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
      finally Database.Free; end;
      Consumer := TConsumerImporter.Import(ParamStr(2), SampleCompanyId, Config);
      WriteLn(Format('Importacao concluida: %d categorias, %d unidades, %d produtos (%d com dados fiscais), ' +
        '%d precos, %d cardapios; %d itens sem equivalente ignorados; %d imagens antigas removidas.',
        [Consumer.Categories, Consumer.Units, Consumer.Products, Consumer.FiscalRecords, Consumer.Prices,
         Consumer.Menus, Consumer.Skipped, Consumer.RemovedImages]));
      Exit;
    end;
    if Command = 'import-sqlite' then
    begin
      // Migração única do banco SQLite anterior para o Firebird (ADR-0016). O SQLite não é alterado.
      Source := TPath.Combine(ExtractFileDir(Config.DatabasePath), 'rhemalice-food.sqlite3');
      if ParamCount = 2 then Source := ParamStr(2);
      WriteLn('Importa todos os dados de ' + Source + ' para o banco Firebird vazio acima.');
      WriteLn('O arquivo SQLite e preservado sem alteracoes.');
      WriteLn('Para confirmar, digite exatamente: IMPORTAR SQLITE');
      ReadLn(Confirmation);
      if Confirmation <> 'IMPORTAR SQLITE' then raise ESecurityValidation.Create('confirmation_required');
      Imported := TSqliteImporter.Import(Source, Config);
      WriteLn(Format('Importacao concluida: %d tabelas, %d linhas.', [Imported.Tables, Imported.Rows]));
      Exit;
    end;
    if Command = 'sample' then
    begin
      // Dados sinteticos de exemplo (restaurante ficticio). Migracao versionada com historico
      // proprio (sample_migrations); repetir o comando nao duplica nada. Nao cria usuarios.
      WriteLn('Carrega dados FICTICIOS de exemplo (Restaurante Sabor da Casa) para testes e demonstracao.');
      WriteLn('Nao use em banco de producao com dados reais.');
      WriteLn('Para confirmar, digite exatamente: CARREGAR EXEMPLO');
      ReadLn(Confirmation);
      if Confirmation <> 'CARREGAR EXEMPLO' then raise ESecurityValidation.Create('confirmation_required');
      Database := TDbUnitOfWork.Create(Config);
      try
        TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
        TMigrationRunner.Apply(Database.Connection, TSampleMigrations.All, 'sample_migrations');
        WriteLn(Format('Fotos de demonstracao copiadas: %d.', [CopySampleImages(Database, Config)]));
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
    Write('Nova senha (minimo 6 caracteres): '); Password := ReadPassword;
    Write('Repita a senha: '); Repeated := ReadPassword;
    if Password <> Repeated then raise ESecurityValidation.Create('password_confirmation_mismatch');
    Database := TDbUnitOfWork.Create(Config);
    try TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
    finally Database.Free; end;
    Factory := TIdentityServiceFactory.Create(Config, TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
    Owner := Factory;
    try
      RequestId := GUIDToString(TGUID.NewGuid);
      if Command = 'bootstrap' then
      begin
        Bootstrapper := Factory.CreateBootstrapAdministrator;
        try
          Bootstrapper.Execute(Login, DisplayName, Password, RequestId);
        finally
          Bootstrapper.Free;
        end;
      end
      else
      begin
        Recoverer := Factory.CreateRecoverAdministrator;
        try
          Recoverer.Execute(Login, Password, RequestId);
        finally
          Recoverer.Free;
        end;
      end;
      WriteLn('Operacao local concluida. Request ID: ' + RequestId);
    finally
      Password := '';
      Repeated := '';
    end;
  except
    on E: ESecurityValidation do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
    on E: EBootstrapUnavailable do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
    on E: EInOutError do begin WriteLn(ErrOutput, 'io_failed: ' + E.Message); ExitCode := 1; end;
    on E: EInvalidOpException do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
    on E: EFileNotFoundException do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
    on E: EFDException do
      if not (E is EFDDBEngineException) then
      begin
        // Erro do FireDAC (não do banco): sem valores de parâmetros.
        WriteLn(ErrOutput, 'database_failed: ' + E.Message); ExitCode := 1;
      end
      else if EFDDBEngineException(E).ErrorCount > 0 then
      begin
        WriteLn(ErrOutput, 'database_failed: ' + IntToStr(EFDDBEngineException(E).Errors[0].ErrorCode)); ExitCode := 1;
      end
      else
      begin
        WriteLn(ErrOutput, 'database_failed'); ExitCode := 1;
      end;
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
