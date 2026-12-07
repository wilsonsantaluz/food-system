unit RhemAliceFood.Api.Floor.Module;

// Composição da feature Floor: cada caso de uso nasce por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TFloorModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Application.Floor.RoomPorts,
  RhemAliceFood.Infrastructure.Floor.RoomRepository,
  RhemAliceFood.Application.Floor.ListRooms,
  RhemAliceFood.Application.Floor.GetRoom,
  RhemAliceFood.Application.Floor.CreateRoom,
  RhemAliceFood.Application.Floor.UpdateRoom,
  RhemAliceFood.Application.Floor.DeleteRoom,
  RhemAliceFood.Application.Floor.DiningTablePorts,
  RhemAliceFood.Infrastructure.Floor.DiningTableRepository,
  RhemAliceFood.Application.Floor.ListDiningTables,
  RhemAliceFood.Application.Floor.GetDiningTable,
  RhemAliceFood.Application.Floor.CreateDiningTable,
  RhemAliceFood.Application.Floor.UpdateDiningTable,
  RhemAliceFood.Application.Floor.DeleteDiningTable;

procedure AddRoomCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TRoomUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TRoomRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddDiningTableCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TDiningTableUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TDiningTableRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

class function TFloorModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddRoomCase(ARequest, Context, TListRooms);
      AddRoomCase(ARequest, Context, TGetRoom);
      AddRoomCase(ARequest, Context, TCreateRoom);
      AddRoomCase(ARequest, Context, TUpdateRoom);
      AddRoomCase(ARequest, Context, TDeleteRoom);
      AddDiningTableCase(ARequest, Context, TListDiningTables);
      AddDiningTableCase(ARequest, Context, TGetDiningTable);
      AddDiningTableCase(ARequest, Context, TCreateDiningTable);
      AddDiningTableCase(ARequest, Context, TUpdateDiningTable);
      AddDiningTableCase(ARequest, Context, TDeleteDiningTable);
    end;
end;

end.
