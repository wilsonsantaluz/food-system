unit RhemAliceFood.Infrastructure.Floor.Repositories;

// Cadastros do salão no Trysil, pelo repositório genérico (migrações 035 e 051).

interface

uses
  FireDAC.Comp.Client, Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Floor.Entities, RhemAliceFood.Infrastructure.Core.AppDbContext,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('rooms')]
  [TSequence('seq_rooms')]
  TRoomRow = class(TEstablishmentRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('position')]
    Position: Integer;
  end;

  [TTable('dining_tables')]
  [TSequence('seq_dining_tables')]
  TDiningTableRow = class(TEstablishmentRow)
  public
    [TColumn('room_id')]
    RoomId: String;
    [TColumn('identification')]
    Identification: String;
    [TColumn('capacity')]
    Capacity: TTNullable<Integer>;
    [TColumn('position')]
    Position: Integer;
  end;

  [TTable('tab_cards')]
  [TSequence('seq_tab_cards')]
  TTabCardRow = class(TEstablishmentRow)
  public
    [TColumn('code')]
    Code: String;
    [TColumn('code_key')]
    CodeKey: String;
  end;

  TRoomRepository = class(TRecordRepository<TRoomRow, TRoomData, TRoom>, IScopedRepository<TRoom>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TDiningTableRepository = class(TRecordRepository<TDiningTableRow, TDiningTableData, TDiningTable>,
    IScopedRepository<TDiningTable>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TTabCardRepository = class(TRecordRepository<TTabCardRow, TTabCardData, TTabCard>, IScopedRepository<TTabCard>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  // Conferência do código digitado: SQL parametrizado, só leitura.
  TTabCardLookup = class(TInterfacedObject, ITabCardLookup)
  strict private
    FConnection: TFDConnection;
    FDbRef: IInterface; // a conexão é do contexto da requisição
  public
    constructor Create(const ADb: TAppDbContext);
    function FindByKey(const AEstablishmentId, AKey: string; out ACardId, ACode: string;
      out AActive: Boolean): Boolean;
    function OpenOrder(const ACardId: string; out AOrderId, ATableName: string;
      out AOrderNumber: Integer): Boolean;
    function ActiveCodes(const AEstablishmentId: string): TArray<string>;
  end;

implementation

uses
  Data.DB, FireDAC.Stan.Param;

function TRoomRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ['name'];
  Result.SortColumns := ['name', 'position'];
  Result.NumericColumns := ['position'];
  Result.DefaultOrder := '"POSITION", name';
end;

function TDiningTableRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ['identification'];
  Result.SortColumns := ['room_id', 'identification', 'capacity', 'position'];
  Result.NumericColumns := ['capacity', 'position'];
  Result.FilterColumns := ['room_id'];
  Result.DefaultOrder := 'room_id, "POSITION", identification';
end;

function TDiningTableRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('room_id', 'rooms', True)];
end;

function TTabCardRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ['code'];
  Result.SortColumns := ['code'];
  Result.DefaultOrder := 'code_key, code';
end;

{ TTabCardLookup }

constructor TTabCardLookup.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDbRef := ADb;
  FConnection := ADb.Connection;
end;

function TTabCardLookup.FindByKey(const AEstablishmentId, AKey: string; out ACardId, ACode: string;
  out AActive: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'SELECT id, code, active FROM tab_cards WHERE establishment_id = :e AND code_key = :k';
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      ACardId := Q.FieldByName('id').AsString;
      ACode := Q.FieldByName('code').AsString;
      AActive := Q.FieldByName('active').AsInteger = 1;
    end;
  finally
    Q.Free;
  end;
end;

function TTabCardLookup.OpenOrder(const ACardId: string; out AOrderId, ATableName: string;
  out AOrderNumber: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'SELECT o.id, o.order_number, t.identification FROM orders o ' +
      'LEFT JOIN dining_tables t ON t.id = o.table_id ' +
      'WHERE o.tab_card_id = :c AND o.status IN (''open'', ''closing'')';
    Q.ParamByName('c').AsString := ACardId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AOrderId := Q.FieldByName('id').AsString;
      AOrderNumber := Q.FieldByName('order_number').AsInteger;
      ATableName := Q.FieldByName('identification').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TTabCardLookup.ActiveCodes(const AEstablishmentId: string): TArray<string>;
var
  Q: TFDQuery;
begin
  Result := nil;
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'SELECT code FROM tab_cards WHERE establishment_id = :e AND active = 1 ORDER BY code_key, code';
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [Q.FieldByName('code').AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

end.
