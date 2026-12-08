unit RhemAliceFood.Floor.Tests;

// Ambientes e mesas: regras de campo e casos de uso com fakes.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Floor.DiningTablePorts, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Floor.DiningTable, RhemAliceFood.RegistryFakes;

type
  TDiningTableRepositoryFake = class(TInterfacedObject, IDiningTableRepository)
  public
    Stored: TDiningTable;
    RoomState: TReferenceState;
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ADiningTable: TDiningTable): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TDiningTable>;
    procedure Insert(const ADiningTable: TDiningTable);
    function Update(const ADiningTable: TDiningTable; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  {$M+}
  [TestFixture]
  TFloorTests = class
  private
    FWork: TWorkFake;
    FAccess: TAccessFake;
    FRepository: TDiningTableRepositoryFake;
    // Mantêm os fakes vivos durante o teste.
    FWorkRef: IUnitOfWork;
    FDirectoryRef: IScopeDirectory;
    FRepositoryRef: IDiningTableRepository;
    function NewCase(const AClass: TDiningTableUseCaseClass): TDiningTableUseCase;
    function Valid: TDiningTable;
  published
    [Setup] procedure Setup;
    [Test] procedure TableFieldsAreValidated;
    [Test] procedure CreateAuditsAndCommits;
    [Test] procedure CreateInInactiveRoomRollsBack;
    [Test] procedure UpdateWithStaleVersionRollsBack;
  end;
  {$M-}

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Application.Floor.CreateDiningTable, RhemAliceFood.Application.Floor.UpdateDiningTable;

const
  Room = '33333333-3333-4333-8333-333333333333';

function TDiningTableRepositoryFake.Find(const ACompanyId, AEstablishmentId, AId: string;
  out ADiningTable: TDiningTable): Boolean;
begin
  Result := (AId <> '') and (AId = Stored.Id);
  if Result then
    ADiningTable := Stored;
end;

function TDiningTableRepositoryFake.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TDiningTable>;
begin
  Result := Default(TListResult<TDiningTable>);
end;

procedure TDiningTableRepositoryFake.Insert(const ADiningTable: TDiningTable);
begin
  Stored := ADiningTable;
end;

function TDiningTableRepositoryFake.Update(const ADiningTable: TDiningTable;
  const AExpectedVersion: Integer): Boolean;
begin
  Stored := ADiningTable;
  Result := True;
end;

function TDiningTableRepositoryFake.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := True;
end;

function TDiningTableRepositoryFake.ReferenceState(const AField, ACompanyId, AEstablishmentId,
  AId: string): TReferenceState;
begin
  Result := RoomState;
end;

procedure TFloorTests.Setup;
begin
  FWork := TWorkFake.Create;
  FWorkRef := FWork;
  FAccess := TAccessFake.Create;
  FDirectoryRef := FAccess;
  FRepository := TDiningTableRepositoryFake.Create;
  FRepository.RoomState := rfActive;
  FRepositoryRef := FRepository;
end;

function TFloorTests.NewCase(const AClass: TDiningTableUseCaseClass): TDiningTableUseCase;
begin
  Result := AClass.Create(FWorkRef, FRepositoryRef, FDirectoryRef, FAccess, FAccess);
end;

function TFloorTests.Valid: TDiningTable;
begin
  Result := Default(TDiningTable);
  Result.RoomId := Room;
  Result.Identification := 'M01';
  Result.Active := True;
end;

procedure TFloorTests.TableFieldsAreValidated;
var
  Input: TDiningTable;
begin
  ValidateDiningTable(Valid);
  Input := Valid;
  Input.Identification := 'M 1';
  Assert.WillRaise(procedure begin ValidateDiningTable(Input); end, EDomainValidation);
  Input := Valid;
  Input.RoomId := 'abc';
  Assert.WillRaise(procedure begin ValidateDiningTable(Input); end, EDomainValidation);
  Input := Valid;
  Input.Capacity := 1000;
  Assert.WillRaise(procedure begin ValidateDiningTable(Input); end, EDomainValidation);
end;

procedure TFloorTests.CreateAuditsAndCommits;
var
  UseCase: TCreateDiningTable;
begin
  UseCase := TCreateDiningTable(NewCase(TCreateDiningTable));
  try
    Assert.AreEqual(FakeCompany, UseCase.Execute('t', FakeEstablishment, Valid, 'r', 'o').CompanyId);
  finally
    UseCase.Free;
  end;
  Assert.AreEqual('floor.write', FAccess.Permission);
  Assert.AreEqual('tables.create', FAccess.Audited);
  Assert.AreEqual(1, FWork.Commits);
end;

procedure TFloorTests.CreateInInactiveRoomRollsBack;
var
  UseCase: TCreateDiningTable;
begin
  FRepository.RoomState := rfInactive;
  UseCase := TCreateDiningTable(NewCase(TCreateDiningTable));
  try
    Assert.WillRaise(procedure begin UseCase.Execute('t', FakeEstablishment, Valid, 'r', 'o'); end,
      EDomainValidation);
  finally
    UseCase.Free;
  end;
  Assert.AreEqual(1, FWork.Rollbacks);
  Assert.AreEqual('', FAccess.Audited);
end;

procedure TFloorTests.UpdateWithStaleVersionRollsBack;
var
  UseCase: TUpdateDiningTable;
begin
  FRepository.Stored := Valid;
  FRepository.Stored.Id := '44444444-4444-4444-8444-444444444444';
  FRepository.Stored.Version := 2;
  UseCase := TUpdateDiningTable(NewCase(TUpdateDiningTable));
  try
    Assert.WillRaise(procedure
      begin
        UseCase.Execute('t', FakeEstablishment, FRepository.Stored.Id, Valid, 1, 'r', 'o');
      end, ERecordConflict);
  finally
    UseCase.Free;
  end;
  Assert.AreEqual(1, FWork.Rollbacks);
end;

initialization
  TDUnitX.RegisterTestFixture(TFloorTests);

end.
