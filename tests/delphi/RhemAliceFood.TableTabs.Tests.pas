unit RhemAliceFood.TableTabs.Tests;

// Várias comandas por mesa no banco (migrações 048 e 049), em Firebird temporário: uma comanda
// principal sem nome por mesa, nomes únicos sem diferenciar caixa, nome livre ao fechar, chamado de
// conta por comanda e comanda/sessão sem funcionário.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Infrastructure.Core.Database;

type
  {$M+}
  [TestFixture]
  TTableTabsPersistenceTests = class
  private
    FDirectory: string;
    FDatabase: TDbUnitOfWork;
    FNumber: Integer;
    procedure InsertOrder(const AId, ATable, AStatus, ATabName: string; const AOpenedBy: Variant);
    procedure InsertBill(const AId, AOrder: string; const AKind: string = 'bill');
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure OnlyOneUnnamedOpenOrderPerTable;
    [Test] procedure NamedTabsCoexistWithTheMainOne;
    [Test] procedure TabNamesAreUniqueIgnoringCase;
    [Test] procedure ClosingATabFreesItsName;
    [Test] procedure TabNamesAreIndependentPerTable;
    [Test] procedure BillRequestIsOnePerOrder;
    [Test] procedure OrderAndSessionMayHaveNoEmployee;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.IOUtils, System.Variants, RhemAliceFood.Infrastructure.Migrations.Runner,
  RhemAliceFood.Infrastructure.Migrations.Schema;

const
  Admin = '33333333-3333-4333-8333-333333333333';
  Role = '00000000-0000-4000-8000-000000000001';
  Group = '44444444-4444-4444-8444-444444444444';
  Company = '55555555-5555-4555-8555-555555555555';
  Est = '77777777-7777-4777-8777-777777777777';
  RoomId = '88888888-8888-4888-8888-888888888881';
  TableA = '88888888-8888-4888-8888-888888888882';
  TableB = '88888888-8888-4888-8888-888888888883';
  Terminal = '88888888-8888-4888-8888-888888888884';

function OrderId(const AIndex: Integer): string;
begin
  Result := Format('99999999-9999-4999-8999-%.12d', [AIndex]);
end;

procedure TTableTabsPersistenceTests.Setup;
var
  Config: TDatabaseConfig;
  All, Old: TArray<TMigration>;
  I: Integer;
begin
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.TableTabs.Tests.' + GUIDToString(TGUID.NewGuid));
  Config.DatabasePath := TPath.Combine(FDirectory, 'fixture.fdb');
  FDatabase := TDbUnitOfWork.Create(Config);
  // Instalação existente na versão 004 e depois todas as migrações de produção.
  All := TProductionMigrations.All;
  SetLength(Old, 4);
  for I := 0 to 3 do Old[I] := All[I];
  TMigrationRunner.Apply(FDatabase.Connection, Old);
  FDatabase.Connection.ExecSQL('INSERT INTO users(id,login,display_name,password_hash,active,version,created_at,updated_at) ' +
    'VALUES (:id,''fixture'',''Fixture'',''$argon2id$v=19$fixture'',1,1,0,0)', [Admin]);
  FDatabase.Connection.ExecSQL('INSERT INTO roles(id,name,scope_kind) VALUES (:id,''Admin'',''installation'')', [Role]);
  FDatabase.Connection.ExecSQL('INSERT INTO bootstrap_state(id,initial_administrator_id,installation_role_id,initialized_at) ' +
    'VALUES (1,:a,:r,0)', [Admin, Role]);
  TMigrationRunner.Apply(FDatabase.Connection, All);
  FDatabase.Connection.ExecSQL('INSERT INTO economic_groups(id,name) VALUES (:g,''G'')', [Group]);
  FDatabase.Connection.ExecSQL('INSERT INTO companies(id,name,economic_group_id) VALUES (:c,''C'',:g)', [Company, Group]);
  FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,name,company_id) VALUES (:e,''E'',:c)', [Est, Company]);
  FDatabase.Connection.ExecSQL('INSERT INTO rooms(id,company_id,establishment_id,name) VALUES (:r,:c,:e,''Salão'')',
    [RoomId, Company, Est]);
  FDatabase.Connection.ExecSQL('INSERT INTO dining_tables(id,company_id,establishment_id,room_id,identification) ' +
    'VALUES (:t,:c,:e,:r,''M1'')', [TableA, Company, Est, RoomId]);
  FDatabase.Connection.ExecSQL('INSERT INTO dining_tables(id,company_id,establishment_id,room_id,identification) ' +
    'VALUES (:t,:c,:e,:r,''M2'')', [TableB, Company, Est, RoomId]);
  FDatabase.Connection.ExecSQL('INSERT INTO table_terminals(id,company_id,establishment_id,table_id,name,created_at,updated_at) ' +
    'VALUES (:id,:c,:e,:t,''Tablet'',''2026-12-09T10:00:00Z'',''2026-12-09T10:00:00Z'')',
    [Terminal, Company, Est, TableA]);
  FNumber := 0;
end;

procedure TTableTabsPersistenceTests.TearDown;
begin
  FDatabase.Free;
  if TDirectory.Exists(FDirectory) then TDirectory.Delete(FDirectory, True);
end;

procedure TTableTabsPersistenceTests.InsertOrder(const AId, ATable, AStatus, ATabName: string; const AOpenedBy: Variant);
begin
  Inc(FNumber);
  FDatabase.Connection.ExecSQL('INSERT INTO orders(id,company_id,establishment_id,business_date,order_number,channel,' +
    'table_id,status,opened_by,opened_at,tab_name,version) VALUES (:id,:c,:e,''2026-12-09'',:n,''salon'',:t,:s,:u,' +
    '''2026-12-09T10:00:00Z'',NULLIF(:tab,''''),1)', [AId, Company, Est, FNumber, ATable, AStatus, AOpenedBy, ATabName]);
end;

procedure TTableTabsPersistenceTests.InsertBill(const AId, AOrder: string; const AKind: string);
begin
  FDatabase.Connection.ExecSQL('INSERT INTO service_requests(id,company_id,establishment_id,table_id,terminal_id,order_id,' +
    'kind,created_at) VALUES (:id,:c,:e,:t,:term,:o,:k,''2026-12-09T10:00:00Z'')',
    [AId, Company, Est, TableA, Terminal, AOrder, AKind]);
end;

procedure TTableTabsPersistenceTests.OnlyOneUnnamedOpenOrderPerTable;
begin
  InsertOrder(OrderId(1), TableA, 'open', '', Admin);
  // Clientes antigos continuam recebendo table_occupied: a principal é única.
  Assert.WillRaiseAny(procedure begin InsertOrder(OrderId(2), TableA, 'open', '', Admin); end);
  Assert.WillRaiseAny(procedure begin InsertOrder(OrderId(3), TableA, 'closing', '', Admin); end);
  // Comanda principal de outra mesa não conflita.
  InsertOrder(OrderId(4), TableB, 'open', '', Admin);
  // Paga a principal, a mesa pode abrir outra.
  FDatabase.Connection.ExecSQL('UPDATE orders SET status=''paid'' WHERE id=:id', [OrderId(1)]);
  InsertOrder(OrderId(5), TableA, 'open', '', Admin);
end;

procedure TTableTabsPersistenceTests.NamedTabsCoexistWithTheMainOne;
begin
  InsertOrder(OrderId(1), TableA, 'open', '', Admin);
  InsertOrder(OrderId(2), TableA, 'open', 'Família', Admin);
  InsertOrder(OrderId(3), TableA, 'open', 'Ana', Admin);
  Assert.AreEqual(3, Integer(FDatabase.Connection.ExecSQLScalar(
    'SELECT COUNT(*) FROM orders WHERE table_id=:t AND status IN (''open'',''closing'')', [TableA])));
end;

procedure TTableTabsPersistenceTests.TabNamesAreUniqueIgnoringCase;
begin
  InsertOrder(OrderId(1), TableA, 'open', 'Ana', Admin);
  Assert.WillRaiseAny(procedure begin InsertOrder(OrderId(2), TableA, 'open', 'Ana', Admin); end);
  Assert.WillRaiseAny(procedure begin InsertOrder(OrderId(3), TableA, 'open', 'ANA', Admin); end);
  InsertOrder(OrderId(4), TableA, 'open', 'Bia', Admin);
end;

procedure TTableTabsPersistenceTests.ClosingATabFreesItsName;
begin
  InsertOrder(OrderId(1), TableA, 'open', 'Ana', Admin);
  FDatabase.Connection.ExecSQL('UPDATE orders SET status=''cancelled'' WHERE id=:id', [OrderId(1)]);
  InsertOrder(OrderId(2), TableA, 'open', 'Ana', Admin);
  // Em fechamento a comanda ainda segura o nome.
  FDatabase.Connection.ExecSQL('UPDATE orders SET status=''closing'' WHERE id=:id', [OrderId(2)]);
  Assert.WillRaiseAny(procedure begin InsertOrder(OrderId(3), TableA, 'open', 'Ana', Admin); end);
end;

procedure TTableTabsPersistenceTests.TabNamesAreIndependentPerTable;
begin
  InsertOrder(OrderId(1), TableA, 'open', 'Ana', Admin);
  InsertOrder(OrderId(2), TableB, 'open', 'Ana', Admin);
end;

procedure TTableTabsPersistenceTests.BillRequestIsOnePerOrder;
begin
  InsertOrder(OrderId(1), TableA, 'open', '', Admin);
  InsertOrder(OrderId(2), TableA, 'open', 'Ana', Admin);
  // A conta é por comanda: duas comandas pedem a conta ao mesmo tempo, a mesma não duas vezes.
  InsertBill(OrderId(11), OrderId(1));
  InsertBill(OrderId(12), OrderId(2));
  Assert.WillRaiseAny(procedure begin InsertBill(OrderId(13), OrderId(1)); end);
  // Garçom e ajuda continuam um por mesa.
  InsertBill(OrderId(14), OrderId(1), 'waiter');
  Assert.WillRaiseAny(procedure begin InsertBill(OrderId(15), OrderId(2), 'waiter'); end);
  // Resolvido o chamado, a comanda pode pedir de novo.
  FDatabase.Connection.ExecSQL('UPDATE service_requests SET status=''resolved'' WHERE id=:id', [OrderId(11)]);
  InsertBill(OrderId(16), OrderId(1));
end;

procedure TTableTabsPersistenceTests.OrderAndSessionMayHaveNoEmployee;
begin
  // Migração 049: comanda e sessão do tablet sem funcionário vinculado.
  InsertOrder(OrderId(1), TableA, 'open', '', Null);
  FDatabase.Connection.ExecSQL('INSERT INTO table_attendance_sessions(id,company_id,establishment_id,terminal_id,order_id,' +
    'table_id,employee_id,opened_at) VALUES (:id,:c,:e,:term,:o,:t,NULL,''2026-12-09T10:00:00Z'')',
    [OrderId(21), Company, Est, Terminal, OrderId(1), TableA]);
  Assert.AreEqual(1, Integer(FDatabase.Connection.ExecSQLScalar(
    'SELECT COUNT(*) FROM table_attendance_sessions WHERE employee_id IS NULL')));
end;

initialization
  TDUnitX.RegisterTestFixture(TTableTabsPersistenceTests);

end.
