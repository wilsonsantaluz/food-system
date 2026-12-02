unit RhemAliceFood.Desktop.Floor;

// Tela "Salão e mesas" do estabelecimento selecionado: indicadores, ambientes, mesas, um
// mapa visual somente da organização física (sem ocupação ou atendimento) e os terminais de
// autoatendimento (tablet fixo por mesa, Fase 9.2: cadastro, código de pareamento, revogação).
// Layout inteiro no .dfm (componentes RhemAlice-Food); cada aba de cadastro usa um
// TGridCrudController. Apenas os cartões do mapa (um por ambiente/mesa) são criados em
// tempo de execução, porque dependem dos dados cadastrados.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Winapi.Messages,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels,
  RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TFloorFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonHeaderNew: TRhemButton;
    MetricsRow: TRhemCard;
    MetricRooms: TRhemCard;
    MetricActiveRooms: TRhemCard;
    MetricTables: TRhemCard;
    MetricSeats: TRhemCard;
    TabsMain: TRhemTabBar;
    CardPanelMain: TCardPanel;
    CardRooms: TCard;
    RoomsBody: TRhemCard;
    RoomEditor: TRhemCard;
    FieldRoomName: TRhemFormField;
    EditRoomName: TEdit;
    FieldRoomPosition: TRhemFormField;
    EditRoomPosition: TEdit;
    CheckRoomActive: TCheckBox;
    RoomEditorActions: TRhemCard;
    ButtonRoomSave: TRhemButton;
    ButtonRoomCancel: TRhemButton;
    RoomList: TRhemCard;
    RoomToolbar: TRhemCard;
    SearchRoom: TRhemSearchBox;
    StatusRoom: TRhemTabBar;
    ButtonRoomRefresh: TRhemButton;
    ButtonRoomExport: TRhemButton;
    ButtonRoomColumns: TRhemButton;
    ButtonRoomFilter: TRhemButton;
    PagerRoom: TRhemPagination;
    GridRoom: TRhemDataGrid;
    CardTables: TCard;
    TablesBody: TRhemCard;
    TableEditor: TRhemCard;
    FieldTableRoom: TRhemFormField;
    ComboTableRoom: TComboBox;
    FieldTableIdentification: TRhemFormField;
    TableNumbersRow: TRhemCard;
    EditTableIdentification: TEdit;
    TableCodeCard: TRhemCard;
    LabelTableCodeCaption: TLabel;
    LabelTableCode: TLabel;
    ButtonTableCode: TRhemButton;
    FieldTableCapacity: TRhemFormField;
    EditTableCapacity: TEdit;
    FieldTablePosition: TRhemFormField;
    EditTablePosition: TEdit;
    CheckTableActive: TCheckBox;
    TableEditorActions: TRhemCard;
    ButtonTableSave: TRhemButton;
    ButtonTableCancel: TRhemButton;
    TableList: TRhemCard;
    TableToolbar: TRhemCard;
    SearchTable: TRhemSearchBox;
    StatusTable: TRhemTabBar;
    ButtonTableRefresh: TRhemButton;
    ButtonTableExport: TRhemButton;
    ButtonTableColumns: TRhemButton;
    ButtonTableFilter: TRhemButton;
    PagerTable: TRhemPagination;
    GridTable: TRhemDataGrid;
    CardMap: TCard;
    MapBody: TRhemCard;
    MapToolbar: TRhemCard;
    ButtonMapRefresh: TRhemButton;
    ScrollBoxMap: TScrollBox;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    PopupRoomActions: TPopupMenu;
    MenuRoomEdit: TMenuItem;
    MenuRoomDeactivate: TMenuItem;
    MenuRoomActivate: TMenuItem;
    PopupTableActions: TPopupMenu;
    MenuTableEdit: TMenuItem;
    MenuTableDeactivate: TMenuItem;
    MenuTableActivate: TMenuItem;
    CardTerminals: TCard;
    TerminalsBody: TRhemCard;
    TerminalEditor: TRhemCard;
    FieldTerminalName: TRhemFormField;
    EditTerminalName: TEdit;
    FieldTerminalTable: TRhemFormField;
    ComboTerminalTable: TComboBox;
    CheckTerminalActive: TCheckBox;
    PairingCard: TRhemCard;
    TabletModeCard: TRhemCard;
    CheckTabletSelfOpen: TCheckBox;
    LabelPairingCode: TLabel;
    LabelPairingInfo: TLabel;
    PairingActions: TRhemCard;
    ButtonTerminalCode: TRhemButton;
    ButtonTerminalRevoke: TRhemButton;
    TerminalEditorActions: TRhemCard;
    ButtonTerminalSave: TRhemButton;
    ButtonTerminalCancel: TRhemButton;
    TerminalList: TRhemCard;
    TerminalToolbar: TRhemCard;
    SearchTerminal: TRhemSearchBox;
    StatusTerminal: TRhemTabBar;
    ButtonTerminalRefresh: TRhemButton;
    ButtonTerminalExport: TRhemButton;
    ButtonTerminalColumns: TRhemButton;
    ButtonTerminalFilter: TRhemButton;
    ButtonTerminalNetwork: TRhemButton;
    PagerTerminal: TRhemPagination;
    GridTerminal: TRhemDataGrid;
    PopupTerminalActions: TPopupMenu;
    MenuTerminalEdit: TMenuItem;
    MenuTerminalCode: TMenuItem;
    MenuTerminalRevoke: TMenuItem;
    MenuTerminalDeactivate: TMenuItem;
    MenuTerminalActivate: TMenuItem;
    procedure ButtonHeaderNewClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonExportClick(Sender: TObject);
    procedure ButtonColumnsClick(Sender: TObject);
    procedure ButtonFilterClick(Sender: TObject);
    procedure MenuEditClick(Sender: TObject);
    procedure MenuDeactivateClick(Sender: TObject);
    procedure MenuActivateClick(Sender: TObject);
    procedure GridRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure GridTableGetCellText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure TabsMainChange(Sender: TObject);
    procedure ButtonMapRefreshClick(Sender: TObject);
    procedure GridTerminalGetCellText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure ButtonTerminalCodeClick(Sender: TObject);
    procedure ButtonTableCodeClick(Sender: TObject);
    procedure ButtonTerminalRevokeClick(Sender: TObject);
    procedure ButtonTerminalNetworkClick(Sender: TObject);
    procedure CheckTabletSelfOpenClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FLookups: TLookups;
    FLookupRunner, FMapRunner, FActionRunner: TApiRunner;
    FRooms, FTables, FTerminals: TGridCrudController;
    // Último código gerado nesta tela (só aparece na resposta da API; no banco fica o hash).
    FLastCode, FLastCodeTerminal: string;
    FLastCodeExpires: TDateTime;
    // Fase 9.7: último código de mesa gerado nesta sessão da tela (não pode ser consultado de novo).
    FLastTableCode, FLastTableCodeTable: string;
    FRoomNames: TDictionary<string, string>;
    FTableCounts: TDictionary<string, Integer>;
    // Chamado aberto por mesa (table_id -> texto), recebido do sino do cabeçalho.
    FTableCalls: TDictionary<string, string>;
    // Autoatendimento da filial (GET/PUT tablet-settings); FSettingsLoading ignora o OnClick da carga.
    FSettingsRunner: TApiRunner;
    FSettingsLoading: Boolean;
    procedure LoadTabletSettings;
    procedure ShowTabletSelfOpen(const AValue: Boolean);
    procedure CMStyleChanged(var Message: TMessage); message CM_STYLECHANGED;
    procedure ApplyTheme;
    function Controller(Sender: TObject): TGridCrudController;
    function ControllerAt(const AIndex: Integer): TGridCrudController;
    function GridAt(const AIndex: Integer): TRhemDataGrid;
    function EstablishmentPath(const ARoute: string): string;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure ShowMetrics(const ARooms, ATables: TJSONArray);
    procedure ClearMap;
    procedure BuildMap(const ARooms, ATables: TJSONArray);
    procedure ApplyRoomCounts;
    procedure ShowPairing(const ARow: TJSONObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Atalho do dashboard: abre a aba e inicia um novo registro.
    procedure StartNewTable;
    // O sino (Main) informa os chamados abertos; a coluna Chamado dos terminais é redesenhada.
    procedure ShowServiceCalls(const ACalls: TDictionary<string, string>);
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, System.DateUtils, Vcl.Graphics, Vcl.Dialogs, RhemAliceFood.Desktop.Network;

// Instante UTC da API ('AAAA-MM-DDThh:mm:ssZ') no horário local.
function LocalText(const AUtc, AFormat: string): string;
var Value: TDateTime;
begin
  Result := '';
  if (AUtc <> '') and TryISO8601ToDate(AUtc, Value, False) then Result := FormatDateTime(AFormat, Value);
end;

function PairingStatusText(const AStatus: string): string;
begin
  if AStatus = 'paired' then Result := 'Pareado'
  else if AStatus = 'pending' then Result := 'C' + #243 + 'digo pendente'
  else if AStatus = 'inactive' then Result := 'Inativo'
  else Result := 'Sem aparelho';
end;

function OptionalNumber(const AEdit: TEdit; const AMin, AMax: Integer; const AMessage: string): TJSONValue;
var Value: Integer;
begin
  if Trim(AEdit.Text) = '' then Exit(TJSONNull.Create);
  if not TryStrToInt(AEdit.Text, Value) or (Value < AMin) or (Value > AMax) then
    raise EInputError.Create(AMessage);
  Result := TJSONNumber.Create(Value);
end;

constructor TFloorFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FMapRunner := TApiRunner.Create(Self);
  FActionRunner := TApiRunner.Create(Self);
  FSettingsRunner := TApiRunner.Create(Self);
  FRoomNames := TDictionary<string, string>.Create;
  FTableCalls := TDictionary<string, string>.Create;
  FTableCounts := TDictionary<string, Integer>.Create;

  // Aba 0: ambientes
  FRooms := TGridCrudController.Create(Self);
  FRooms.Grid := GridRoom; FRooms.Editor := RoomEditor; FRooms.EditorCard := RoomEditor;
  FRooms.NewButton := ButtonHeaderNew; FRooms.SaveButton := ButtonRoomSave; FRooms.CancelButton := ButtonRoomCancel;
  FRooms.NewTitle := 'Novo ambiente'; FRooms.EditTitle := 'Dados do ambiente';
  FRooms.OnStatus := ShowStatus;
  FRooms.OnPath := function: string begin Result := EstablishmentPath('rooms'); end;
  FRooms.OnClear := procedure
    begin
      EditRoomName.Clear; EditRoomPosition.Text := '0'; CheckRoomActive.Checked := True;
      FieldRoomName.ErrorText := '';
    end;
  FRooms.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditRoomName.Text := JsonText(ARow, 'name');
      EditRoomPosition.Text := JsonText(ARow, 'position');
      CheckRoomActive.Checked := JsonBool(ARow, 'active');
      FieldRoomName.ErrorText := '';
    end;
  FRooms.OnBuild := function: TJSONObject
    begin
      if Trim(EditRoomName.Text) = '' then
      begin
        FieldRoomName.ErrorText := 'Informe o nome do ambiente.';
        raise EInputError.Create('Informe o nome do ambiente.');
      end;
      FieldRoomName.ErrorText := '';
      Result := TJSONObject.Create.AddPair('name', Trim(EditRoomName.Text));
      try
        Result.AddPair('position', OptionalNumber(EditRoomPosition, 0, 9999, 'A ordem deve estar entre 0 e 9999.'));
      except
        Result.Free; raise;
      end;
      Result.AddPair('active', TJSONBool.Create(CheckRoomActive.Checked or FRooms.IsNew));
    end;
  FRooms.OnSaved := procedure begin LoadLookups; end;
  FRooms.OnRowsLoaded := procedure begin ApplyRoomCounts; end;

  // Aba 1: mesas
  FTables := TGridCrudController.Create(Self);
  FTables.Grid := GridTable; FTables.Editor := TableEditor; FTables.EditorCard := TableEditor;
  FTables.NewButton := ButtonHeaderNew; FTables.SaveButton := ButtonTableSave; FTables.CancelButton := ButtonTableCancel;
  FTables.NewTitle := 'Nova mesa'; FTables.EditTitle := 'Dados da mesa';
  FTables.OnStatus := ShowStatus;
  FTables.OnPath := function: string begin Result := EstablishmentPath('tables'); end;
  FTables.OnClear := procedure
    begin
      ComboTableRoom.ItemIndex := -1; EditTableIdentification.Clear; EditTableCapacity.Clear;
      EditTablePosition.Text := '0'; CheckTableActive.Checked := True;
      FieldTableRoom.ErrorText := ''; FieldTableIdentification.ErrorText := '';
      // Código da mesa: só é exibido no instante da geração.
      FLastTableCode := ''; FLastTableCodeTable := '';
      LabelTableCode.Caption := #8212;
      ButtonTableCode.Enabled := False;
    end;
  FTables.OnLoad := procedure(ARow: TJSONObject)
    begin
      FLookups.Select(ComboTableRoom, JsonText(ARow, 'room_id'));
      EditTableIdentification.Text := JsonText(ARow, 'identification');
      EditTableCapacity.Text := JsonText(ARow, 'capacity');
      EditTablePosition.Text := JsonText(ARow, 'position');
      CheckTableActive.Checked := JsonBool(ARow, 'active');
      FieldTableRoom.ErrorText := ''; FieldTableIdentification.ErrorText := '';
      // Fase 9.7: o código da mesa (hash no banco) só pode ser gerado; nunca consultado.
      ButtonTableCode.Enabled := FTables.CurrentId <> '';
      if (FTables.CurrentId <> '') and (FTables.CurrentId = FLastTableCodeTable) then
        LabelTableCode.Caption := FLastTableCode
      else
        LabelTableCode.Caption := #8212;
    end;
  FTables.OnBuild := function: TJSONObject
    begin
      FieldTableRoom.ErrorText := ''; FieldTableIdentification.ErrorText := '';
      if FLookups.SelectedId(ComboTableRoom) = '' then
      begin
        FieldTableRoom.ErrorText := 'Selecione o ambiente.';
        raise EInputError.Create('Selecione o ambiente.');
      end;
      if Trim(EditTableIdentification.Text) = '' then
      begin
        FieldTableIdentification.ErrorText := 'Informe a identificação da mesa.';
        raise EInputError.Create('Informe a identificação da mesa.');
      end;
      Result := TJSONObject.Create
        .AddPair('room_id', FLookups.SelectedId(ComboTableRoom))
        .AddPair('identification', Trim(EditTableIdentification.Text));
      try
        Result.AddPair('capacity', OptionalNumber(EditTableCapacity, 1, 999, 'Lugares deve estar entre 1 e 999 (ou vazio).'));
        Result.AddPair('position', OptionalNumber(EditTablePosition, 0, 9999, 'A ordem deve estar entre 0 e 9999.'));
      except
        Result.Free; raise;
      end;
      Result.AddPair('active', TJSONBool.Create(CheckTableActive.Checked or FTables.IsNew));
    end;
  FTables.OnSaved := procedure begin LoadLookups; end;

  // Aba 3: terminais de autoatendimento (Fase 9.2).
  FTerminals := TGridCrudController.Create(Self);
  FTerminals.Grid := GridTerminal; FTerminals.Editor := TerminalEditor; FTerminals.EditorCard := TerminalEditor;
  FTerminals.NewButton := ButtonHeaderNew; FTerminals.SaveButton := ButtonTerminalSave;
  FTerminals.CancelButton := ButtonTerminalCancel;
  FTerminals.NewTitle := 'Novo terminal'; FTerminals.EditTitle := 'Dados do terminal';
  FTerminals.OnStatus := ShowStatus;
  FTerminals.OnPath := function: string begin Result := EstablishmentPath('table-terminals'); end;
  FTerminals.OnClear := procedure
    begin
      EditTerminalName.Clear; ComboTerminalTable.ItemIndex := -1; CheckTerminalActive.Checked := True;
      FieldTerminalName.ErrorText := ''; FieldTerminalTable.ErrorText := '';
      ShowPairing(nil);
    end;
  FTerminals.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditTerminalName.Text := JsonText(ARow, 'name');
      FLookups.Select(ComboTerminalTable, JsonText(ARow, 'table_id'));
      CheckTerminalActive.Checked := JsonBool(ARow, 'active');
      FieldTerminalName.ErrorText := ''; FieldTerminalTable.ErrorText := '';
      ShowPairing(ARow);
    end;
  FTerminals.OnBuild := function: TJSONObject
    begin
      FieldTerminalName.ErrorText := ''; FieldTerminalTable.ErrorText := '';
      if Trim(EditTerminalName.Text) = '' then
      begin
        FieldTerminalName.ErrorText := 'Informe o nome do terminal.';
        raise EInputError.Create('Informe o nome do terminal.');
      end;
      Result := TJSONObject.Create
        .AddPair('name', Trim(EditTerminalName.Text))
        .AddPair('table_id', FLookups.SelectedId(ComboTerminalTable))
        .AddPair('active', TJSONBool.Create(CheckTerminalActive.Checked or FTerminals.IsNew));
    end;
  ShowPairing(nil);
  ApplyTheme;
end;

destructor TFloorFrame.Destroy;
begin
  FRoomNames.Free;
  FTableCalls.Free;
  FTableCounts.Free;
  inherited;
end;

procedure TFloorFrame.CMStyleChanged(var Message: TMessage);
begin
  inherited;
  ApplyTheme;
end;

procedure TFloorFrame.ApplyTheme;
begin
  // O fundo do mapa (área rolável) acompanha o token de fundo do tema ativo.
  ScrollBoxMap.Color := TRhemTheme.Tokens.Background;
end;

function TFloorFrame.Controller(Sender: TObject): TGridCrudController;
begin
  Result := ControllerAt(TComponent(Sender).Tag); // Tag definido no .dfm = índice da aba
end;

function TFloorFrame.ControllerAt(const AIndex: Integer): TGridCrudController;
begin
  case AIndex of
    0: Result := FRooms;
    1: Result := FTables;
    3: Result := FTerminals;
  else Result := nil; // aba 2: mapa
  end;
end;

function TFloorFrame.GridAt(const AIndex: Integer): TRhemDataGrid;
begin
  case AIndex of
    0: Result := GridRoom;
    3: Result := GridTerminal;
  else Result := GridTable;
  end;
end;

function TFloorFrame.EstablishmentPath(const ARoute: string): string;
begin
  Result := '';
  if (FSession <> nil) and (FSession.EstablishmentId <> '') then
    Result := '/v1/establishments/' + FSession.EstablishmentId + '/' + ARoute;
end;

procedure TFloorFrame.ShowStatus(AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TFloorFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FRooms.Session := ASession; FTables.Session := ASession; FTerminals.Session := ASession;
end;

procedure TFloorFrame.SessionChanged;
begin
  ClearMap;
  LoadLookups;
  LoadTabletSettings;
end;

procedure TFloorFrame.ShowTabletSelfOpen(const AValue: Boolean);
begin
  FSettingsLoading := True;
  try
    CheckTabletSelfOpen.Checked := AValue;
  finally
    FSettingsLoading := False;
  end;
end;

procedure TFloorFrame.LoadTabletSettings;
var Path, Token: string; Client: TApiClient;
begin
  Path := EstablishmentPath('tablet-settings');
  CheckTabletSelfOpen.Enabled := False;
  if (Path = '') or FSettingsRunner.Busy then Exit;
  Token := FSession.Token; Client := FSession.Client;
  FSettingsRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then Exit; // sem terminals.read ou API fora: a opção fica desabilitada
      ShowTabletSelfOpen(JsonBool(AResult as TJSONObject, 'self_open'));
      CheckTabletSelfOpen.Enabled := FSession.HasPermission('terminals.write');
    end);
end;

procedure TFloorFrame.CheckTabletSelfOpenClick(Sender: TObject);
var Path, Token, Body: string; Client: TApiClient; Wanted: Boolean;
begin
  if FSettingsLoading then Exit;
  Path := EstablishmentPath('tablet-settings');
  Wanted := CheckTabletSelfOpen.Checked;
  if (Path = '') or FSettingsRunner.Busy then
  begin
    ShowTabletSelfOpen(not Wanted);
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  Body := TJSONObject.Create.AddPair('self_open', TJSONBool.Create(Wanted)).ToJSON;
  CheckTabletSelfOpen.Enabled := False;
  FSettingsRunner.Run(
    function: TJSONValue begin Result := Client.PutUpsert(Token, Path, Body, 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      CheckTabletSelfOpen.Enabled := True;
      if AError <> '' then
      begin
        ShowTabletSelfOpen(not Wanted);
        ShowStatus(AError);
        Exit;
      end;
      ShowTabletSelfOpen(JsonBool(AResult as TJSONObject, 'self_open'));
      if CheckTabletSelfOpen.Checked then
        ShowStatus('Autoatendimento ligado: o tablet abre a mesa no primeiro pedido.')
      else
        ShowStatus('Autoatendimento desligado: o atendente abre a mesa em Pedidos.');
    end);
end;

procedure TFloorFrame.ShowMetrics(const ARooms, ATables: TJSONArray);
var Item: TJSONValue; Active, Seats: Integer;
begin
  Active := 0; Seats := 0;
  if ARooms <> nil then
    for Item in ARooms do if JsonBool(Item as TJSONObject, 'active') then Inc(Active);
  if ATables <> nil then
    for Item in ATables do
      if JsonBool(Item as TJSONObject, 'active') then Inc(Seats, JsonInt(Item as TJSONObject, 'capacity'));
  if ARooms = nil then MetricRooms.Title := '—' else MetricRooms.Title := IntToStr(ARooms.Count);
  MetricActiveRooms.Title := IntToStr(Active);
  if ATables = nil then MetricTables.Title := '—' else MetricTables.Title := IntToStr(ATables.Count);
  MetricSeats.Title := IntToStr(Seats);
end;

procedure TFloorFrame.ApplyRoomCounts;
var Row: TJSONObject; Count: Integer;
begin
  // Coluna calculada "Mesas" (ordenável): quantidade de mesas cadastradas no ambiente.
  for Row in GridRoom.Model.Rows do
  begin
    if not FTableCounts.TryGetValue(JsonText(Row, 'id'), Count) then Count := 0;
    Row.RemovePair('table_count').Free;
    Row.AddPair('table_count', TJSONNumber.Create(Count));
  end;
  GridRoom.Rebuild;
end;

procedure TFloorFrame.LoadLookups;
var Token, Base: string; Client: TApiClient;
begin
  Base := EstablishmentPath('');
  if (FSession = nil) or (FSession.Token = '') or (Base = '') then
  begin
    FRooms.Clear; FTables.Clear; FTerminals.Clear;
    ShowMetrics(nil, nil);
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre no sistema para consultar os cadastros.')
    else ShowStatus('Selecione o estabelecimento no cabeçalho.');
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  FLookupRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('rooms', Client.Get(Token, Base + 'rooms?page_size=100'));
        Data.AddPair('tables', Client.Get(Token, Base + 'tables?page_size=100'));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Rooms, Tables: TJSONArray; Item: TJSONValue; Count: Integer; RoomId, RoomName: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Rooms := (TJSONObject(AResult).GetValue('rooms') as TJSONObject).GetValue('data') as TJSONArray;
      Tables := (TJSONObject(AResult).GetValue('tables') as TJSONObject).GetValue('data') as TJSONArray;
      FLookups.Fill(ComboTableRoom, Rooms, ['name']);
      FRoomNames.Clear; FTableCounts.Clear;
      for Item in Rooms do FRoomNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
      for Item in Tables do
      begin
        RoomId := JsonText(Item as TJSONObject, 'room_id');
        if not FTableCounts.TryGetValue(RoomId, Count) then Count := 0;
        FTableCounts.AddOrSetValue(RoomId, Count + 1);
        // Mesa do terminal exibida como "Ambiente - Mesa".
        if FRoomNames.TryGetValue(RoomId, RoomName) then
          (Item as TJSONObject).AddPair('room_name', RoomName);
      end;
      // Fase 9.7: "(nenhum)" = terminal da filial, sem mesa fixa (o garçom inicia no tablet).
      FLookups.Fill(ComboTerminalTable, Tables, ['room_name', 'identification'], True);
      ShowMetrics(Rooms, Tables);
      TabsMainChange(nil);
    end);
end;

procedure TFloorFrame.GridTableGetCellText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var AText: string);
begin
  if AColumn.FieldName = 'room_id' then
    if not FRoomNames.TryGetValue(JsonText(ARow, 'room_id'), AText) then AText := '';
end;

procedure TFloorFrame.ClearMap;
begin
  while ScrollBoxMap.ControlCount > 0 do ScrollBoxMap.Controls[0].Free;
end;

procedure TFloorFrame.BuildMap(const ARooms, ATables: TJSONArray);
var
  Room, Table: TJSONValue; Section, Tile: TRhemCard; Flow: TFlowPanel;
  RoomId: string; Count, Seats, Top, PerRow, TileW, TileH, Gap: Integer;
begin
  ClearMap;
  Top := 0;
  TileW := MulDiv(148, CurrentPPI, 96); TileH := MulDiv(84, CurrentPPI, 96); Gap := MulDiv(12, CurrentPPI, 96);
  for Room in ARooms do
  begin
    if not JsonBool(Room as TJSONObject, 'active') then Continue;
    RoomId := JsonText(Room as TJSONObject, 'id');
    Section := TRhemCard.Create(ScrollBoxMap);
    Section.Parent := ScrollBoxMap;
    Section.Align := alTop; Section.Top := Top; Inc(Top, 10000);
    Section.AlignWithMargins := True;
    Section.Margins.SetBounds(0, 0, MulDiv(8, CurrentPPI, 96), MulDiv(16, CurrentPPI, 96));
    Section.Title := JsonText(Room as TJSONObject, 'name');
    Section.TitleIcon := 'layers';
    Flow := TFlowPanel.Create(Section);
    Flow.Parent := Section; Flow.Align := alClient;
    Flow.BevelOuter := bvNone; Flow.ShowCaption := False;
    Flow.ParentBackground := False; Flow.StyleElements := []; Flow.Color := Section.SurfaceColor;
    Count := 0; Seats := 0;
    for Table in ATables do
      if (JsonText(Table as TJSONObject, 'room_id') = RoomId) and JsonBool(Table as TJSONObject, 'active') then
      begin
        Tile := TRhemCard.Create(Flow);
        Tile.Parent := Flow;
        Tile.Variant := cvSubtle;
        Tile.Width := TileW; Tile.Height := TileH;
        Tile.AlignWithMargins := True;
        Tile.Margins.SetBounds(0, 0, Gap, Gap);
        Tile.Padding.SetBounds(Gap, Gap, Gap, Gap);
        Tile.TitleIcon := 'seat';
        Tile.Title := JsonText(Table as TJSONObject, 'identification');
        if JsonText(Table as TJSONObject, 'capacity') <> '' then
        begin
          Tile.Description := JsonText(Table as TJSONObject, 'capacity') + ' lugares';
          Inc(Seats, JsonInt(Table as TJSONObject, 'capacity'));
        end
        else Tile.Description := 'Lugares não informados';
        Tile.Hint := 'Mesa ' + Tile.Title + ' - cadastro físico, sem ocupação';
        Tile.ShowHint := True;
        Inc(Count);
      end;
    Section.Description := Format('%d mesa(s) ativa(s) · %d lugar(es)', [Count, Seats]);
    if Count = 0 then Section.Description := 'Nenhuma mesa ativa neste ambiente.';
    // Altura da seção pelo número de linhas de cartões que cabem na largura disponível.
    PerRow := (ScrollBoxMap.ClientWidth - MulDiv(56, CurrentPPI, 96)) div (TileW + Gap);
    if PerRow < 1 then PerRow := 1;
    if Count = 0 then Section.Height := MulDiv(96, CurrentPPI, 96)
    else Section.Height := ((Count + PerRow - 1) div PerRow) * (TileH + Gap) + MulDiv(16 + 26 + 22 + 8 + 12, CurrentPPI, 96);
  end;
  if ARooms.Count = 0 then ShowStatus('Nenhum ambiente cadastrado neste estabelecimento.')
  else ShowStatus(Format('%d ambiente(s) e %d mesa(s) cadastrados.', [ARooms.Count, ATables.Count]));
end;

procedure TFloorFrame.ButtonMapRefreshClick(Sender: TObject);
var Token, Base: string; Client: TApiClient;
begin
  Base := EstablishmentPath('');
  if (FSession = nil) or (FSession.Token = '') or (Base = '') then
  begin
    ClearMap; ShowStatus('Entre e selecione o estabelecimento para ver o mapa.'); Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  FMapRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('rooms', Client.Get(Token, Base + 'rooms?page_size=100'));
        Data.AddPair('tables', Client.Get(Token, Base + 'tables?page_size=100'));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ClearMap; ShowStatus(AError); Exit; end;
      BuildMap((TJSONObject(AResult).GetValue('rooms') as TJSONObject).GetValue('data') as TJSONArray,
        (TJSONObject(AResult).GetValue('tables') as TJSONObject).GetValue('data') as TJSONArray);
    end);
end;

procedure TFloorFrame.TabsMainChange(Sender: TObject);
begin
  // O botão "Novo" do cabeçalho acompanha a aba ativa (oculto no mapa).
  ButtonHeaderNew.Visible := TabsMain.TabIndex in [0, 1, 3];
  case TabsMain.TabIndex of
    1: ButtonHeaderNew.Caption := 'Nova mesa';
    3: ButtonHeaderNew.Caption := 'Novo terminal';
  else ButtonHeaderNew.Caption := 'Novo ambiente';
  end;
  if ControllerAt(TabsMain.TabIndex) <> nil then ControllerAt(TabsMain.TabIndex).Refresh
  else ButtonMapRefreshClick(nil);
end;

procedure TFloorFrame.ButtonHeaderNewClick(Sender: TObject);
begin
  if ControllerAt(TabsMain.TabIndex) = nil then Exit;
  ControllerAt(TabsMain.TabIndex).NewRecord;
  case TabsMain.TabIndex of
    0: if EditRoomName.CanFocus then EditRoomName.SetFocus;
    3: if EditTerminalName.CanFocus then EditTerminalName.SetFocus;
  else if ComboTableRoom.CanFocus then ComboTableRoom.SetFocus;
  end;
end;

procedure TFloorFrame.ButtonSaveClick(Sender: TObject);
begin
  Controller(Sender).Save;
end;

procedure TFloorFrame.ButtonCancelClick(Sender: TObject);
begin
  Controller(Sender).Cancel;
end;

procedure TFloorFrame.ButtonRefreshClick(Sender: TObject);
begin
  if TComponent(Sender).Tag = 0 then LoadLookups else Controller(Sender).Refresh;
end;

procedure TFloorFrame.ButtonExportClick(Sender: TObject);
begin
  if GridAt(TComponent(Sender).Tag).ExportWithDialog then ShowStatus('Lista exportada em CSV.');
end;

procedure TFloorFrame.ButtonColumnsClick(Sender: TObject);
begin
  GridAt(TComponent(Sender).Tag).ShowColumnChooser(TControl(Sender));
end;

procedure TFloorFrame.ButtonFilterClick(Sender: TObject);
begin
  GridAt(TComponent(Sender).Tag).ShowFilterPanel(TControl(Sender));
end;

procedure TFloorFrame.MenuEditClick(Sender: TObject);
begin
  case TComponent(Sender).Tag of
    0: if EditRoomName.CanFocus then EditRoomName.SetFocus;
    3: if EditTerminalName.CanFocus then EditTerminalName.SetFocus;
  else if EditTableIdentification.CanFocus then EditTableIdentification.SetFocus;
  end;
end;

procedure TFloorFrame.MenuDeactivateClick(Sender: TObject);
var Rows: TArray<TJSONObject>;
begin
  Rows := GridAt(TComponent(Sender).Tag).SelectedRows;
  if Length(Rows) = 0 then Exit;
  if MessageDlg(Format('Inativar %d registro(s)? Eles deixam de aparecer nas operações, mas o histórico é mantido.',
    [Length(Rows)]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  Controller(Sender).SetActive(Rows, False);
end;

procedure TFloorFrame.MenuActivateClick(Sender: TObject);
begin
  Controller(Sender).SetActive(GridAt(TComponent(Sender).Tag).SelectedRows, True);
end;

procedure TFloorFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  MenuEditClick(Sender);
end;

procedure TFloorFrame.GridTerminalGetCellText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var AText: string);
begin
  if AColumn.FieldName = 'status' then AText := PairingStatusText(JsonText(ARow, 'status'))
  else if AColumn.FieldName = 'service_call' then
  begin
    if not FTableCalls.TryGetValue(JsonText(ARow, 'table_id'), AText) then AText := #8212;
  end
  else if AColumn.FieldName = 'last_seen_at' then
  begin
    AText := LocalText(JsonText(ARow, 'last_seen_at'), 'dd/mm/yyyy hh:nn');
    if AText = '' then AText := 'Nunca';
  end;
end;

procedure TFloorFrame.ShowServiceCalls(const ACalls: TDictionary<string, string>);
var Pair: TPair<string, string>;
begin
  FTableCalls.Clear;
  if ACalls <> nil then
    for Pair in ACalls do FTableCalls.AddOrSetValue(Pair.Key, Pair.Value);
  GridTerminal.Invalidate;
end;

procedure TFloorFrame.ShowPairing(const ARow: TJSONObject);
var Id, Status, Info: string;
begin
  Id := ''; Status := '';
  if ARow <> nil then begin Id := JsonText(ARow, 'id'); Status := JsonText(ARow, 'status'); end;
  ButtonTerminalCode.Enabled := (Id <> '') and (Status <> 'inactive');
  ButtonTerminalRevoke.Enabled := (Status = 'paired') or (Status = 'pending');
  if Status = 'paired' then ButtonTerminalCode.Caption := 'Reparear'
  else ButtonTerminalCode.Caption := 'Gerar c' + #243 + 'digo';
  if (Id <> '') and (Id = FLastCodeTerminal) and (Status = 'pending') and (FLastCodeExpires > Now) then
    LabelPairingCode.Caption := FLastCode
  else
    LabelPairingCode.Caption := #8212;
  if Id = '' then Info := 'Salve o terminal para gerar o c' + #243 + 'digo.'
  else if Status = 'inactive' then Info := 'Terminal inativo: ative para parear.'
  else if Status = 'pending' then
    Info := 'Informe em /tablet/pair at' + #233 + ' ' + LocalText(JsonText(ARow, 'code_expires_at'), 'hh:nn') +
      ' (uso ' + #250 + 'nico).'
  else if Status = 'paired' then
    Info := 'Pareado em ' + LocalText(JsonText(ARow, 'paired_at'), 'dd/mm hh:nn') + '. ' + #218 + 'ltimo acesso: ' +
      LocalText(JsonText(ARow, 'last_seen_at'), 'dd/mm hh:nn') + '.'
  else Info := 'Nenhum aparelho vinculado. Gere um c' + #243 + 'digo.';
  if (Status = 'paired') and not JsonBool(ARow, 'table_active') then
    Info := Info + ' Mesa inativa.';
  if (Id <> '') and (JsonText(ARow, 'table_id') = '') then
    Info := Info + ' Sem mesa fixa: o gar' + #231 + 'om inicia o atendimento no tablet com PIN e c' + #243 + 'digo da mesa.';
  LabelPairingInfo.Caption := Info;
end;

procedure TFloorFrame.ButtonTableCodeClick(Sender: TObject);
var Id, Path, Token: string; Client: TApiClient;
begin
  Id := FTables.CurrentId;
  if (FSession = nil) or (FSession.Token = '') or (Id = '') then
  begin
    ShowStatus('Selecione uma mesa salva para gerar o c' + #243 + 'digo.');
    Exit;
  end;
  Path := EstablishmentPath('tables/' + Id + '/access-code');
  Token := FSession.Token; Client := FSession.Client;
  FActionRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Post(Token, Path, '{}');
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus('C' + #243 + 'digo da mesa n' + #227 + 'o gerado: ' + AError); Exit; end;
      FLastTableCodeTable := Id;
      FLastTableCode := JsonText(TJSONObject(AResult), 'code_display');
      LabelTableCode.Caption := FLastTableCode;
      ShowStatus(Format('C' + #243 + 'digo %s da mesa %s gerado. Ele s' + #243 + ' aparece agora: imprima e afixe na mesa.',
        [FLastTableCode, JsonText(TJSONObject(AResult), 'table_identification')]));
    end);
end;

procedure TFloorFrame.ButtonTerminalCodeClick(Sender: TObject);
var Id, Path, Token: string; Client: TApiClient;
begin
  Id := FTerminals.CurrentId;
  if (FSession = nil) or (FSession.Token = '') or (Id = '') then
  begin
    ShowStatus('Selecione um terminal salvo para gerar o c' + #243 + 'digo.');
    Exit;
  end;
  Path := EstablishmentPath('table-terminals/' + Id + '/pairing-code');
  Token := FSession.Token; Client := FSession.Client;
  FActionRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Post(Token, Path, '{}');
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus('C' + #243 + 'digo n' + #227 + 'o gerado: ' + AError); Exit; end;
      FLastCode := JsonText(TJSONObject(AResult), 'code_display');
      FLastCodeTerminal := Id;
      FLastCodeExpires := IncSecond(Now, JsonInt(TJSONObject(AResult), 'expires_in'));
      LabelPairingCode.Caption := FLastCode;
      ShowStatus(Format('C' + #243 + 'digo %s gerado. Informe no tablet at' + #233 + ' %s (uso ' + #250 + 'nico).',
        [FLastCode, LocalText(JsonText(TJSONObject(AResult), 'expires_at'), 'hh:nn')]));
      FTerminals.Refresh(Id);
    end);
end;

procedure TFloorFrame.ButtonTerminalNetworkClick(Sender: TObject);
begin
  // Fase 9.6: assistente de implantação (endereço/QR Code da PWA, HTTPS, certificado, firewall).
  if (FSession = nil) or (FSession.Token = '') then Exit;
  TNetworkForm.Execute(FSession);
end;

procedure TFloorFrame.ButtonTerminalRevokeClick(Sender: TObject);
var Id, Path, Token: string; Client: TApiClient;
begin
  Id := FTerminals.CurrentId;
  if (FSession = nil) or (FSession.Token = '') or (Id = '') then Exit;
  if MessageDlg('Revogar a credencial deste terminal? O tablet volta ' + #224 + ' tela de pareamento na pr' + #243 +
    'xima comunica' + #231 + #227 + 'o e precisar' + #225 + ' de um novo c' + #243 + 'digo.',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  Path := EstablishmentPath('table-terminals/' + Id + '/revoke');
  Token := FSession.Token; Client := FSession.Client;
  FActionRunner.Run(
    function: TJSONValue
    begin
      Result := Client.PostAction(Token, Path, '{}', 0); // revoke responde 200
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus('Credencial n' + #227 + 'o revogada: ' + AError); Exit; end;
      FLastCodeTerminal := '';
      ShowStatus('Credencial revogada. O tablet precisa ser pareado de novo.');
      FTerminals.Refresh(Id);
    end);
end;

procedure TFloorFrame.StartNewTable;
begin
  TabsMain.TabIndex := 1;
  FTables.NewRecord;
end;

end.
