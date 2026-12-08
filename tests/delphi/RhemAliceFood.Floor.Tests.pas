unit RhemAliceFood.Floor.Tests;

// Salão: regras de campo das mesas e o serviço genérico de cadastro (TRecordService) com fakes:
// escopo da filial, auditoria, referência ao ambiente e concorrência otimista.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Application.Core.Service, RhemAliceFood.Application.Core.Dto,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Entities, RhemAliceFood.Application.Floor.Services,
  RhemAliceFood.RegistryFakes;

type
  {$M+}
  [TestFixture]
  TFloorTests = class
  private
    FWork: TWorkFake;
    FAccess: TAccessFake;
    FTables: TMemoryRepository<TDiningTable>;
    FService: TDiningTableService;
    function Valid: TRecordInput<TDiningTableData>;
  published
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure TableFieldsAreValidated;
    [Test] procedure CreateAuditsAndCommits;
    [Test] procedure CreateInInactiveRoomRollsBack;
    [Test] procedure UpdateWithStaleVersionRollsBack;
  end;
  {$M-}

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions;

const
  Room = '33333333-3333-4333-8333-333333333333';
  Caller: TCaller = (Token: 't'; RequestId: 'r'; Origin: 'o');

procedure TFloorTests.Setup;
begin
  FWork := TWorkFake.Create;
  FAccess := TAccessFake.Create;
  FTables := TMemoryRepository<TDiningTable>.Create;
  FTables.ReferenceFields := ['room_id'];
  // O serviço segura as referências; os fakes vivem até ele ser liberado.
  FService := TDiningTableService.Create(FWork, FTables, FAccess, FAccess, FAccess);
end;

procedure TFloorTests.TearDown;
begin
  FreeAndNil(FService);
end;

function TFloorTests.Valid: TRecordInput<TDiningTableData>;
begin
  Result := Default(TRecordInput<TDiningTableData>);
  Result.Data.RoomId := Room;
  Result.Data.Identification := 'M01';
  Result.Active := True;
end;

procedure TFloorTests.TableFieldsAreValidated;
var
  Input: TRecordInput<TDiningTableData>;
begin
  Input := Valid;
  Input.Data.Identification := 'M 1';
  Assert.WillRaise(procedure begin FService.Add(Caller, FakeEstablishment, Input); end, EDomainValidation);
  Input := Valid;
  Input.Data.RoomId := 'abc';
  Assert.WillRaise(procedure begin FService.Add(Caller, FakeEstablishment, Input); end, EDomainValidation);
  Input := Valid;
  Input.Data.Capacity := 1000;
  Assert.WillRaise(procedure begin FService.Add(Caller, FakeEstablishment, Input); end, EDomainValidation);
  Assert.AreEqual(0, FTables.Added);
end;

procedure TFloorTests.CreateAuditsAndCommits;
var
  Saved: TRecordDto<TDiningTableData>;
begin
  Saved := FService.Add(Caller, FakeEstablishment, Valid);
  Assert.AreEqual(FakeCompany, Saved.CompanyId);
  Assert.AreEqual(FakeEstablishment, Saved.EstablishmentId);
  Assert.AreEqual(1, Saved.Version);
  Assert.AreEqual('floor.write', FAccess.Permission);
  Assert.AreEqual('tables.create', FAccess.Audited);
  Assert.AreEqual(1, FWork.Commits);
end;

procedure TFloorTests.CreateInInactiveRoomRollsBack;
var
  Input: TRecordInput<TDiningTableData>;
begin
  FTables.ReferenceStateValue := rfInactive;
  Input := Valid;
  Assert.WillRaiseWithMessage(procedure begin FService.Add(Caller, FakeEstablishment, Input); end,
    EDomainValidation, 'inactive_reference:room_id');
  Assert.AreEqual(1, FWork.Rollbacks);
  Assert.AreEqual('', FAccess.Audited);
end;

procedure TFloorTests.UpdateWithStaleVersionRollsBack;
var
  Stored: TDiningTable;
  Input: TRecordInput<TDiningTableData>;
begin
  Input := Valid;
  Stored := FTables.New;
  Stored.RestoreState('44444444-4444-4444-8444-444444444444', FakeCompany, True, 2, '', '', FakeEstablishment);
  Assert.WillRaise(procedure
    begin
      FService.Change(Caller, FakeEstablishment, '44444444-4444-4444-8444-444444444444', Input, 1);
    end, EVersionConflict);
  Assert.AreEqual(1, FWork.Rollbacks);
end;

initialization
  TDUnitX.RegisterTestFixture(TFloorTests);

end.
