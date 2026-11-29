unit RhemAliceFood.Desktop.Floor;

// Tela "Salão e mesas" do estabelecimento selecionado: ambientes, mesas e um
// mapa visual somente da organização física (sem ocupação ou atendimento).
// O layout está no .dfm; apenas os blocos do mapa (um por mesa) são criados
// em tempo de execução, porque dependem dos dados cadastrados.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud;

type
  TFloorFrame = class(TFrame, IDesktopPage)
    TabMap: TTabSheet;
    PanelMapToolbar: TPanel;
    ButtonMapRefresh: TButton;
    ScrollBoxMap: TScrollBox;
    LabelMapInfo: TLabel;
    ButtonRoomNew: TButton;
    ButtonRoomSave: TButton;
    ButtonRoomCancel: TButton;
    ButtonRoomRefresh: TButton;
    EditRoomSearch: TEdit;
    CheckRoomActiveOnly: TCheckBox;
    PanelRoomToolbar: TPanel;
    LabelEditRoomName: TLabel;
    EditRoomName: TEdit;
    LabelEditRoomPosition: TLabel;
    EditRoomPosition: TEdit;
    CheckRoomActive: TCheckBox;
    GroupBoxRoomEditor: TGroupBox;
    ListViewRoom: TListView;
    TabRoom: TTabSheet;
    ButtonTableNew: TButton;
    ButtonTableSave: TButton;
    ButtonTableCancel: TButton;
    ButtonTableRefresh: TButton;
    EditTableSearch: TEdit;
    CheckTableActiveOnly: TCheckBox;
    PanelTableToolbar: TPanel;
    LabelComboTableRoom: TLabel;
    ComboTableRoom: TComboBox;
    LabelEditTableIdentification: TLabel;
    EditTableIdentification: TEdit;
    LabelEditTableCapacity: TLabel;
    EditTableCapacity: TEdit;
    LabelEditTablePosition: TLabel;
    EditTablePosition: TEdit;
    CheckTableActive: TCheckBox;
    GroupBoxTableEditor: TGroupBox;
    ListViewTable: TListView;
    TabTable: TTabSheet;
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    PageControlMain: TPageControl;
    PanelFooter: TPanel;
    LabelMessage: TLabel;
    procedure ButtonNewClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure EditSearchKeyPress(Sender: TObject; var Key: Char);
    procedure ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure PageControlMainChange(Sender: TObject);
    procedure ButtonMapRefreshClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FLookups: TLookups;
    FLookupRunner, FMapRunner: TApiRunner;
    FRooms, FTables: TCrudController;
    function Controller(Sender: TObject): TCrudController;
    function ControllerAt(const AIndex: Integer): TCrudController;
    function NewController(const AListView: TListView; const AEditor: TWinControl;
      const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
      const AColumns: TArray<string>): TCrudController;
    function EstablishmentPath(const ARoute: string): string;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure ClearMap;
    procedure BuildMap(const ARooms, ATables: TJSONArray);
  public
    constructor Create(AOwner: TComponent); override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Atalho do dashboard: abre a aba e inicia um novo registro.
    procedure StartNewTable;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows;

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

  // Aba 0: ambientes
  FRooms := NewController(ListViewRoom, GroupBoxRoomEditor, ButtonRoomNew, ButtonRoomSave, ButtonRoomCancel,
    EditRoomSearch, CheckRoomActiveOnly, ['name', 'position', 'active']);
  FRooms.OnPath := function: string begin Result := EstablishmentPath('rooms'); end;
  FRooms.OnClear := procedure
    begin
      EditRoomName.Clear; EditRoomPosition.Text := '0'; CheckRoomActive.Checked := True;
    end;
  FRooms.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditRoomName.Text := JsonText(ARow, 'name');
      EditRoomPosition.Text := JsonText(ARow, 'position');
      CheckRoomActive.Checked := JsonBool(ARow, 'active');
    end;
  FRooms.OnBuild := function: TJSONObject
    begin
      if Trim(EditRoomName.Text) = '' then raise EInputError.Create('Informe o nome do ambiente.');
      Result := TJSONObject.Create.AddPair('name', Trim(EditRoomName.Text));
      try
        Result.AddPair('position', OptionalNumber(EditRoomPosition, 0, 9999, 'A ordem deve estar entre 0 e 9999.'));
      except
        Result.Free; raise;
      end;
      Result.AddPair('active', TJSONBool.Create(CheckRoomActive.Checked or FRooms.IsNew));
    end;
  FRooms.OnSaved := procedure begin LoadLookups; end;

  // Aba 1: mesas
  FTables := NewController(ListViewTable, GroupBoxTableEditor, ButtonTableNew, ButtonTableSave, ButtonTableCancel,
    EditTableSearch, CheckTableActiveOnly, ['room_id', 'identification', 'capacity', 'position', 'active']);
  FTables.OnPath := function: string begin Result := EstablishmentPath('tables'); end;
  FTables.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'room_id' then Result := FLookups.NameOf(ComboTableRoom, JsonText(ARow, AField)) + ' '
      else if (AField = 'capacity') and (JsonText(ARow, AField) = '') then Result := '-';
    end;
  FTables.OnClear := procedure
    begin
      ComboTableRoom.ItemIndex := -1; EditTableIdentification.Clear; EditTableCapacity.Clear;
      EditTablePosition.Text := '0'; CheckTableActive.Checked := True;
    end;
  FTables.OnLoad := procedure(ARow: TJSONObject)
    begin
      FLookups.Select(ComboTableRoom, JsonText(ARow, 'room_id'));
      EditTableIdentification.Text := JsonText(ARow, 'identification');
      EditTableCapacity.Text := JsonText(ARow, 'capacity');
      EditTablePosition.Text := JsonText(ARow, 'position');
      CheckTableActive.Checked := JsonBool(ARow, 'active');
    end;
  FTables.OnBuild := function: TJSONObject
    begin
      if FLookups.SelectedId(ComboTableRoom) = '' then raise EInputError.Create('Selecione o ambiente.');
      if Trim(EditTableIdentification.Text) = '' then raise EInputError.Create('Informe a identificação da mesa.');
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
end;

function TFloorFrame.NewController(const AListView: TListView; const AEditor: TWinControl;
  const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
  const AColumns: TArray<string>): TCrudController;
begin
  Result := TCrudController.Create(Self);
  Result.ListView := AListView; Result.Editor := AEditor;
  Result.NewButton := ANew; Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.SearchEdit := ASearch; Result.ActiveOnly := AActive; Result.Columns := AColumns;
  Result.OnStatus := ShowStatus;
end;

function TFloorFrame.Controller(Sender: TObject): TCrudController;
begin
  Result := ControllerAt(TComponent(Sender).Tag); // Tag definido no .dfm = índice da aba
end;

function TFloorFrame.ControllerAt(const AIndex: Integer): TCrudController;
begin
  case AIndex of
    0: Result := FRooms;
    1: Result := FTables;
  else Result := nil; // aba 2: mapa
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
  FRooms.Session := ASession; FTables.Session := ASession;
end;

procedure TFloorFrame.SessionChanged;
begin
  ClearMap;
  LoadLookups;
end;

procedure TFloorFrame.LoadLookups;
var Token, Base: string; Client: TApiClient;
begin
  Base := EstablishmentPath('');
  if (FSession = nil) or (FSession.Token = '') or (Base = '') then
  begin
    FRooms.Clear; FTables.Clear;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre na tela Acesso para consultar os cadastros.')
    else ShowStatus('Selecione o estabelecimento no cabeçalho.');
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  FLookupRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Base + 'rooms?page_size=100'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      FLookups.Fill(ComboTableRoom, TJSONObject(AResult).GetValue('data') as TJSONArray, ['name']);
      PageControlMainChange(nil);
    end);
end;

procedure TFloorFrame.ClearMap;
begin
  while ScrollBoxMap.ControlCount > 0 do ScrollBoxMap.Controls[0].Free;
end;

procedure TFloorFrame.BuildMap(const ARooms, ATables: TJSONArray);
var
  Room, Table: TJSONValue;
  Group: TGroupBox;
  Flow: TFlowPanel;
  Tile: TPanel;
  RoomId, Caption: string;
  Count, Top, PerRow: Integer;
begin
  ClearMap;
  Top := 0;
  for Room in ARooms do
  begin
    if not JsonBool(Room as TJSONObject, 'active') then Continue;
    RoomId := JsonText(Room as TJSONObject, 'id');
    Group := TGroupBox.Create(ScrollBoxMap);
    Group.Parent := ScrollBoxMap;
    Group.Align := alTop; Group.Top := Top; Inc(Top, 1000);
    Group.AlignWithMargins := True;
    Group.Caption := JsonText(Room as TJSONObject, 'name');
    Flow := TFlowPanel.Create(Group);
    Flow.Parent := Group; Flow.Align := alClient;
    Flow.BevelOuter := bvNone; Flow.ShowCaption := False;
    Count := 0;
    for Table in ATables do
      if (JsonText(Table as TJSONObject, 'room_id') = RoomId) and JsonBool(Table as TJSONObject, 'active') then
      begin
        Tile := TPanel.Create(Flow);
        Tile.Parent := Flow;
        Tile.Width := MulDiv(120, CurrentPPI, 96); Tile.Height := MulDiv(64, CurrentPPI, 96);
        Tile.AlignWithMargins := True;
        Tile.BevelKind := bkFlat; Tile.BevelOuter := bvNone;
        Caption := JsonText(Table as TJSONObject, 'identification');
        if JsonText(Table as TJSONObject, 'capacity') <> '' then
          Caption := Caption + '  (' + JsonText(Table as TJSONObject, 'capacity') + ' lugares)';
        Tile.Caption := Caption;
        Tile.Hint := 'Mesa ' + Caption + ' - cadastro físico, sem ocupação';
        Tile.ShowHint := True;
        Inc(Count);
      end;
    if Count = 0 then
    begin
      Tile := TPanel.Create(Flow); Tile.Parent := Flow;
      Tile.Width := MulDiv(300, CurrentPPI, 96); Tile.Height := MulDiv(32, CurrentPPI, 96);
      Tile.BevelOuter := bvNone; Tile.Caption := 'Nenhuma mesa ativa neste ambiente.';
    end;
    // Altura do grupo calculada pelo número de linhas de blocos que cabem na largura.
    PerRow := (ScrollBoxMap.ClientWidth - MulDiv(32, CurrentPPI, 96)) div MulDiv(128, CurrentPPI, 96);
    if PerRow < 1 then PerRow := 1;
    if Count = 0 then Count := 1;
    Group.Height := ((Count + PerRow - 1) div PerRow) * MulDiv(72, CurrentPPI, 96) + MulDiv(36, CurrentPPI, 96);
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

procedure TFloorFrame.PageControlMainChange(Sender: TObject);
begin
  if ControllerAt(PageControlMain.ActivePageIndex) <> nil then
    ControllerAt(PageControlMain.ActivePageIndex).Refresh
  else ButtonMapRefreshClick(nil);
end;

procedure TFloorFrame.ButtonNewClick(Sender: TObject);
begin
  Controller(Sender).NewRecord;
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
  Controller(Sender).Refresh;
end;

procedure TFloorFrame.EditSearchKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    Controller(Sender).Refresh;
  end;
end;

procedure TFloorFrame.ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected then Controller(Sender).SelectionChanged;
end;

procedure TFloorFrame.StartNewTable;
begin
  PageControlMain.ActivePage := TabTable;
  PageControlMainChange(nil);
  FTables.NewRecord;
end;

end.
