unit RhemAliceFood.Application.Floor.Services;

// Serviços do salão (por filial): ambientes e mesas. Consulta com floor.read (quem está
// vinculado à filial alcança); gravação com floor.write.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.RecordService,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Entities;

type
  TRoomService = class(TRecordService<TRoomData, TRoom>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TRoom>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TDiningTableService = class(TRecordService<TDiningTableData, TDiningTable>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TDiningTable>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

implementation

function FloorPolicy(const AAudit: string; const ASortFields: TArray<string>): TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := 'floor.read';
  Result.WritePermission := 'floor.write';
  Result.Audit := AAudit;
  Result.BranchRead := True;
  Result.ByEstablishment := True;
  Result.SortFields := ASortFields;
end;

constructor TRoomService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TRoom>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, FloorPolicy('rooms', ['name', 'position']), ADirectory, AAuthorizer,
    ASessions);
end;

constructor TDiningTableService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TDiningTable>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, FloorPolicy('tables', ['room_id', 'identification', 'capacity', 'position']),
    ADirectory, AAuthorizer, ASessions);
end;

end.
