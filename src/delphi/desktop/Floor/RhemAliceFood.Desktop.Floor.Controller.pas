unit RhemAliceFood.Desktop.Floor.Controller;

// Salão: validação de ambientes e mesas, indicadores, mapa e ações dos terminais.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Floor.Gateway;

type
  TRoomForm = record
    Name, Position: string;
    Active: Boolean;
  end;

  TTableForm = record
    RoomId, Identification, Capacity, Position: string;
    Active: Boolean;
  end;

  TFloorMetrics = record
    Rooms, ActiveRooms, Tables, Seats: Integer;
  end;

  TTerminalActions = record
    Edit, Pair, Revoke, Activate, Deactivate, Delete: Boolean;
  end;

  TFloorController = class
  private
    FLookupTasks, FMapTasks, FActionTasks: ITaskRunner;
    FGateway: TFunc<IFloorGateway>;
    FRoomNames: TDictionary<string, string>;
    FTableCounts: TDictionary<string, Integer>;
    procedure Load(const ATasks: ITaskRunner; const ADone: TProc<TJSONArray, TJSONArray>;
      const AFailed: TProc<string>);
  public
    OnStatus: TProc<string>;
    OnRooms: TProc<TJSONArray, TFloorMetrics>;
    // nil quando não há o que desenhar.
    OnMap: TProc<TJSONArray, TJSONArray>;
    // Recarrega a lista de terminais mantendo o selecionado ('' sem seleção).
    OnTerminalsChanged: TProc<string>;
    constructor Create(const ALookupTasks, AMapTasks, AActionTasks: ITaskRunner;
      const AGateway: TFunc<IFloorGateway>);
    destructor Destroy; override;
    function RoomBody(const AForm: TRoomForm; const AIsNew: Boolean): TJSONObject;
    function TableBody(const AForm: TTableForm; const AIsNew: Boolean): TJSONObject;
    procedure LoadLookups;
    procedure LoadMap;
    function RoomName(const ARoomId: string): string;
    // Coluna calculada "Mesas" dos ambientes.
    procedure ApplyTableCounts(const ARooms: TArray<TJSONObject>);
    procedure DeleteTerminal(const AId: string; const AVersion: Integer);
    procedure RevokeTerminal(const AId: string);
  end;

// AStatus = '' quando não há terminal selecionado.
function TerminalActions(const AStatus: string; const ACanWrite: Boolean): TTerminalActions;
function PairingStatusText(const AStatus: string): string;
// Instante UTC da API no horário local; '' quando vazio ou inválido.
function LocalText(const AUtc, AFormat: string): string;

implementation

uses
  System.DateUtils, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

function TerminalActions(const AStatus: string; const ACanWrite: Boolean): TTerminalActions;
var
  Usable: Boolean;
begin
  Usable := (AStatus <> '') and ACanWrite;
  Result.Edit := Usable;
  Result.Pair := Usable and (AStatus <> 'inactive');
  Result.Revoke := Usable and ((AStatus = 'paired') or (AStatus = 'pending'));
  Result.Activate := Usable and (AStatus = 'inactive');
  Result.Deactivate := Usable and (AStatus <> 'inactive');
  Result.Delete := Usable;
end;

function PairingStatusText(const AStatus: string): string;
begin
  if AStatus = 'paired' then Result := 'Pareado'
  else if AStatus = 'pending' then Result := 'Código pendente'
  else if AStatus = 'inactive' then Result := 'Inativo'
  else Result := 'Sem aparelho';
end;

function LocalText(const AUtc, AFormat: string): string;
var
  Value: TDateTime;
begin
  Result := '';
  if (AUtc <> '') and TryISO8601ToDate(AUtc, Value, False) then
    Result := FormatDateTime(AFormat, Value);
end;

// Vazio vira null; fora do intervalo é erro.
function OptionalNumber(const AText: string; const AMin, AMax: Integer; const AMessage: string): TJSONValue;
var
  Value: Integer;
begin
  if Trim(AText) = '' then
    Exit(TJSONNull.Create);
  if not TryStrToInt(AText, Value) or (Value < AMin) or (Value > AMax) then
    raise EFieldError.Create(AMessage, []);
  Result := TJSONNumber.Create(Value);
end;

constructor TFloorController.Create(const ALookupTasks, AMapTasks, AActionTasks: ITaskRunner;
  const AGateway: TFunc<IFloorGateway>);
begin
  inherited Create;
  FLookupTasks := ALookupTasks;
  FMapTasks := AMapTasks;
  FActionTasks := AActionTasks;
  FGateway := AGateway;
  FRoomNames := TDictionary<string, string>.Create;
  FTableCounts := TDictionary<string, Integer>.Create;
end;

destructor TFloorController.Destroy;
begin
  FLookupTasks := nil;
  FMapTasks := nil;
  FActionTasks := nil;
  FRoomNames.Free;
  FTableCounts.Free;
  inherited;
end;

function TFloorController.RoomBody(const AForm: TRoomForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
  Body: TJSONObject;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Name, 'name', 'Informe o nome do ambiente.');
  Check.Done;
  Body := TJSONObject.Create.AddPair('name', Trim(AForm.Name));
  try
    Body.AddPair('position', OptionalNumber(AForm.Position, 0, 9999, 'A ordem deve estar entre 0 e 9999.'));
    Body.AddPair('active', TJSONBool.Create(AForm.Active or AIsNew));
    Result := Body;
  except
    Body.Free;
    raise;
  end;
end;

function TFloorController.TableBody(const AForm: TTableForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
  Body: TJSONObject;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.RoomId, 'room', 'Selecione o ambiente.');
  Check.Require(AForm.Identification, 'identification', 'Informe a identificação da mesa.');
  Check.Done;
  Body := TJSONObject.Create
    .AddPair('room_id', AForm.RoomId)
    .AddPair('identification', Trim(AForm.Identification));
  try
    Body.AddPair('capacity', OptionalNumber(AForm.Capacity, 1, 999, 'Lugares deve estar entre 1 e 999 (ou vazio).'));
    Body.AddPair('position', OptionalNumber(AForm.Position, 0, 9999, 'A ordem deve estar entre 0 e 9999.'));
    Body.AddPair('active', TJSONBool.Create(AForm.Active or AIsNew));
    Result := Body;
  except
    Body.Free;
    raise;
  end;
end;

procedure TFloorController.Load(const ATasks: ITaskRunner; const ADone: TProc<TJSONArray, TJSONArray>;
  const AFailed: TProc<string>);
var
  Gateway: IFloorGateway;
  Data: TJSONObject;
  Done: TProc<TJSONArray, TJSONArray>;
  Failed: TProc<string>;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Done := ADone;
  Failed := AFailed;
  Data := nil;
  ATasks.Run(
    procedure
    begin
      Data := Gateway.RoomsAndTables;
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
          Failed(AError)
        else
          Done((Data.GetValue('rooms') as TJSONObject).GetValue('data') as TJSONArray,
            (Data.GetValue('tables') as TJSONObject).GetValue('data') as TJSONArray);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TFloorController.LoadLookups;
begin
  Load(FLookupTasks,
    procedure(ARooms, ATables: TJSONArray)
    var
      Item: TJSONValue;
      Row: TJSONObject;
      Metrics: TFloorMetrics;
      RoomId, Name: string;
      Count: Integer;
    begin
      Metrics := Default(TFloorMetrics);
      Metrics.Rooms := ARooms.Count;
      Metrics.Tables := ATables.Count;
      FRoomNames.Clear;
      FTableCounts.Clear;
      for Item in ARooms do
      begin
        Row := Item as TJSONObject;
        FRoomNames.AddOrSetValue(JsonText(Row, 'id'), JsonText(Row, 'name'));
        if JsonBool(Row, 'active') then
          Inc(Metrics.ActiveRooms);
      end;
      for Item in ATables do
      begin
        Row := Item as TJSONObject;
        RoomId := JsonText(Row, 'room_id');
        if not FTableCounts.TryGetValue(RoomId, Count) then
          Count := 0;
        FTableCounts.AddOrSetValue(RoomId, Count + 1);
        if JsonBool(Row, 'active') then
          Inc(Metrics.Seats, JsonInt(Row, 'capacity'));
        // Mesa do terminal exibida como "Ambiente - Mesa".
        if FRoomNames.TryGetValue(RoomId, Name) then
          Row.AddPair('room_name', Name);
      end;
      OnRooms(ARooms, Metrics);
    end,
    procedure(AError: string)
    begin
      OnStatus(AError);
    end);
end;

procedure TFloorController.LoadMap;
begin
  if FGateway() = nil then
  begin
    OnMap(nil, nil);
    OnStatus('Entre e selecione o estabelecimento para ver o mapa.');
    Exit;
  end;
  Load(FMapTasks,
    procedure(ARooms, ATables: TJSONArray)
    begin
      OnMap(ARooms, ATables);
      if ARooms.Count = 0 then
        OnStatus('Nenhum ambiente cadastrado neste estabelecimento.')
      else
        OnStatus(Format('%d ambiente(s) e %d mesa(s) cadastrados.', [ARooms.Count, ATables.Count]));
    end,
    procedure(AError: string)
    begin
      OnMap(nil, nil);
      OnStatus(AError);
    end);
end;

function TFloorController.RoomName(const ARoomId: string): string;
begin
  if not FRoomNames.TryGetValue(ARoomId, Result) then
    Result := '';
end;

procedure TFloorController.ApplyTableCounts(const ARooms: TArray<TJSONObject>);
var
  Row: TJSONObject;
  Count: Integer;
begin
  for Row in ARooms do
  begin
    if not FTableCounts.TryGetValue(JsonText(Row, 'id'), Count) then
      Count := 0;
    Row.RemovePair('table_count').Free;
    Row.AddPair('table_count', TJSONNumber.Create(Count));
  end;
end;

procedure TFloorController.DeleteTerminal(const AId: string; const AVersion: Integer);
var
  Gateway: IFloorGateway;
  Id: string;
  Version: Integer;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := AId;
  Version := AVersion;
  FActionTasks.Run(
    procedure
    begin
      Gateway.DeleteTerminal(Id, Version);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus(AError);
        Exit;
      end;
      OnStatus('Terminal excluído.');
      OnTerminalsChanged('');
    end);
end;

procedure TFloorController.RevokeTerminal(const AId: string);
var
  Gateway: IFloorGateway;
  Id: string;
begin
  Gateway := FGateway();
  if (Gateway = nil) or (AId = '') then
    Exit;
  Id := AId;
  FActionTasks.Run(
    procedure
    begin
      Gateway.RevokeTerminal(Id);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus('Credencial não revogada: ' + AError);
        Exit;
      end;
      OnStatus('Credencial revogada. O tablet precisa ser pareado de novo.');
      OnTerminalsChanged(Id);
    end);
end;

end.
