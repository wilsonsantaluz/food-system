unit RhemAliceFood.Application.Floor.Services;

// Serviços do salão (por filial): ambientes, mesas e cartões-comanda. Consulta com floor.read (quem
// está vinculado à filial alcança); gravação com floor.write.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.RecordService,
  RhemAliceFood.Application.Core.Service, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Entities;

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

  // Faixa de códigos: Prefixo + número com Width dígitos, de FromNumber a ToNumber (máx. 500).
  TTabCardBatchInput = record
    Prefix: string;
    FromNumber, ToNumber, Width: Integer;
  end;

  TTabCardBatchResult = record
    Created, Skipped: Integer;
  end;

  // Cartões-comanda da filial. O código é guardado em maiúsculas e com a chave comparável; a
  // conferência (Check) responde se um código digitado existe, está livre ou em uso.
  TTabCardService = class(TRecordService<TTabCardData, TTabCard>)
  strict private
    FLookup: ITabCardLookup;
  strict protected
    procedure BeforeSave(const AContext: TAccessContext; const AEntity: TTabCard; const AIsNew: Boolean); override;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TTabCard>;
      const ALookup: ITabCardLookup; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
      const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    // Cadastra a faixa; o que já existe (mesma chave) é ignorado, então repetir é seguro.
    function Generate(const ACaller: TCaller; const AEstablishmentId: string;
      const AInput: TTabCardBatchInput): TTabCardBatchResult;
    function Check(const ACaller: TCaller; const AEstablishmentId, ACode: string): TTabCardCheck;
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

function TabCardPolicy: TRecordPolicy;
begin
  Result := FloorPolicy('tab-cards', ['code']);
end;

constructor TTabCardService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TTabCard>;
  const ALookup: ITabCardLookup; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
  const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, TabCardPolicy, ADirectory, AAuthorizer, ASessions);
  FLookup := ALookup;
end;

destructor TTabCardService.Destroy;
begin
  FLookup := nil;
  inherited;
end;

procedure TTabCardService.BeforeSave(const AContext: TAccessContext; const AEntity: TTabCard; const AIsNew: Boolean);
var
  Data: TTabCardData;
begin
  Data := AEntity.Data;
  Data.Code := TTabCardRules.Normalize(Data.Code);
  Data.CodeKey := TTabCardRules.Key(Data.Code);
  AEntity.Restore(Data);
end;

function TTabCardService.Generate(const ACaller: TCaller; const AEstablishmentId: string;
  const AInput: TTabCardBatchInput): TTabCardBatchResult;
var
  Codes: TArray<string>;
  Found: TTabCardBatchResult;
begin
  Codes := TTabCardRules.Expand(AInput.Prefix, AInput.FromNumber, AInput.ToNumber, AInput.Width);
  Found := Default(TTabCardBatchResult);
  RunEstablishment(ACaller, AEstablishmentId, 'floor.write', False,
    procedure(AContext: TAccessContext)
    var
      Code, CardId, Stored: string;
      Active: Boolean;
      Card: TTabCard;
      Data: TTabCardData;
    begin
      for Code in Codes do
      begin
        if FLookup.FindByKey(AContext.Scope.EstablishmentId, TTabCardRules.Key(Code), CardId, Stored, Active) then
        begin
          Inc(Found.Skipped);
          Continue;
        end;
        Data.Code := Code;
        Data.CodeKey := TTabCardRules.Key(Code);
        Card := Repository.New;
        Card.Define(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Data, True);
        Repository.Add(Card);
        Inc(Found.Created);
      end;
      Audit('tab-cards.generate', AContext.Scope.EstablishmentId, AContext);
    end);
  Result := Found;
end;

function TTabCardService.Check(const ACaller: TCaller; const AEstablishmentId, ACode: string): TTabCardCheck;
var
  Found: TTabCardCheck;
begin
  Found := Default(TTabCardCheck);
  RunEstablishment(ACaller, AEstablishmentId, 'floor.read', True,
    procedure(AContext: TAccessContext)
    var
      Key, Stored: string;
      Active: Boolean;
    begin
      Key := TTabCardRules.Key(ACode);
      if (Key = '') or not FLookup.FindByKey(AContext.Scope.EstablishmentId, Key, Found.CardId, Stored, Active) then
      begin
        Found.State := tcUnknown;
        Found.CardId := '';
        Found.Suggestions := TTabCardRules.Suggest(Key, FLookup.ActiveCodes(AContext.Scope.EstablishmentId));
        Exit;
      end;
      Found.Code := Stored;
      if not Active then
        Found.State := tcInactive
      else if FLookup.OpenOrder(Found.CardId, Found.OrderId, Found.TableName, Found.OrderNumber) then
        Found.State := tcInUse
      else
        Found.State := tcFree;
    end);
  Result := Found;
end;

end.
