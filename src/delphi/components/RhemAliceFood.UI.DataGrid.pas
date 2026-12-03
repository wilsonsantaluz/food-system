unit RhemAliceFood.UI.DataGrid;

// TRhemDataGrid: listagem moderna (referência MUI DataGrid) baseada no TVirtualDrawTree
// do Virtual TreeView (MPL 1.1/LGPL 2.1, JAM Software).
//
// Colunas são definidas no Form Designer (Header.Columns) com FieldName, Kind e formato.
// Os dados chegam como TJSONArray (resposta da API) por SetRows. O grid oferece:
// ordenação por coluna, pesquisa global, filtro de situação, filtros por coluna,
// paginação, seleção simples/múltipla (coluna de seleção), menu de ações por linha,
// visibilidade/redimensionamento de colunas, exportação CSV, estados vazio/carregando/erro,
// navegação por teclado, High DPI e cores dos design tokens (claro/escuro/estilos de terceiros).
//
// Modo de dados:
//   dmClient  o grid filtra, ordena e pagina localmente (volumes pequenos, até 100 registros).
//   dmServer  pesquisa, situação, ordenação e página são repassados à API por OnQueryChanged;
//             o grid apenas exibe a página recebida (SetRows com o total do servidor).
//
// TRhemGridModel concentra filtros/ordenação/paginação sem depender da VCL (testável).

interface

uses
  System.Classes, System.SysUtils, System.Types, System.JSON, System.Generics.Collections,
  Winapi.Windows, Winapi.Messages, Vcl.Controls, Vcl.Graphics, Vcl.Menus, Vcl.Forms, Vcl.StdCtrls,
  VirtualTrees.Types, VirtualTrees.BaseTree, VirtualTrees.Header, VirtualTrees.DrawTree,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.Dialog;

const
  // Automação de testes: wParam 0 = linhas exibidas, 1 = total filtrado, 2 = estado.
  CM_RHEMGRIDINFO = WM_USER + $5A3;
  // Automação de testes: seleciona e foca a linha wParam da página atual.
  CM_RHEMGRIDSELECT = WM_USER + $5A4;
  // Interno: notifica a mudança de seleção uma única vez por rajada de alterações.
  CM_RHEMGRIDCHANGED = WM_USER + $5A5;

type
  TRhemColumnKind = (ckText, ckTwoLine, ckNumber, ckMoney, ckDate, ckDateTime, ckStatus, ckIcon,
    ckImage, ckActions, ckSelect);
  TRhemGridState = (gsReady, gsLoading, gsError);
  TRhemStatusFilter = (sfAll, sfActive, sfInactive);
  TRhemDataMode = (dmClient, dmServer);

  TRhemColumnDef = record
    FieldName, SecondaryField, TrueText, FalseText, Suffix: string;
    Kind: TRhemColumnKind;
    DecimalPlaces: Integer;
    Searchable, Filterable, Sortable: Boolean;
    class function Make(const AField: string; const AKind: TRhemColumnKind = ckText): TRhemColumnDef; static;
  end;

  TRhemCellTextFunc = reference to function(const ARow: TJSONObject; const AColumn: Integer): string;

  TRhemFormat = class
  public
    class function Money(const ACents: Int64): string; static;
    class function Number(const AValue: Double; const ADecimals: Integer): string; static;
    class function Date(const AIso: string; const AWithTime: Boolean): string; static;
    class function Value(const ARow: TJSONObject; const ADef: TRhemColumnDef): string; static;
    class function Fold(const AText: string): string; static; // minúsculas sem acentos
  end;

  TRhemGridModel = class
  private
    FRows: TObjectList<TJSONObject>;
    FColumns: TArray<TRhemColumnDef>;
    FView: TArray<Integer>;
    FFiltered: TArray<Integer>;
    FSearch: string;
    FStatus: TRhemStatusFilter;
    FStatusField: string;
    FFilters: TDictionary<string, string>;
    FSortColumn: Integer;
    FSortDescending: Boolean;
    FPageIndex, FPageSize: Integer;
    FServerMode: Boolean;
    FServerSort: Boolean;
    FServerTotal: Int64;
    FCellText: TRhemCellTextFunc;
    function Matches(const ARow: TJSONObject): Boolean;
    function Compare(const A, B: Integer): Integer;
    function GetFilter(const AField: string): string;
    procedure SetFilter(const AField, AValue: string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetColumns(const ADefs: TArray<TRhemColumnDef>);
    procedure Load(const AData: TJSONArray);
    procedure Clear;
    procedure Apply;
    procedure ClearFilters;
    function CellText(const ARow: TJSONObject; const AColumn: Integer): string;
    function RowAt(const AViewIndex: Integer): TJSONObject;
    function ViewCount: Integer;
    function FilteredRows: TArray<TJSONObject>;
    // Total para a paginação: filtrados (cliente) ou total informado pela API (servidor).
    function TotalCount: Int64;
    function PageCount: Integer;
    // Página e posição de um registro pelo campo-chave; False se filtrado/inexistente.
    function Locate(const AKeyField, AId: string; out APage, AViewIndex: Integer): Boolean;
    function ActiveFilterCount: Integer;
    property Rows: TObjectList<TJSONObject> read FRows;
    property Columns: TArray<TRhemColumnDef> read FColumns;
    property Search: string read FSearch write FSearch;
    property Status: TRhemStatusFilter read FStatus write FStatus;
    property StatusField: string read FStatusField write FStatusField;
    property Filter[const AField: string]: string read GetFilter write SetFilter;
    property SortColumn: Integer read FSortColumn write FSortColumn;
    property SortDescending: Boolean read FSortDescending write FSortDescending;
    property PageIndex: Integer read FPageIndex write FPageIndex;
    property PageSize: Integer read FPageSize write FPageSize;
    property ServerMode: Boolean read FServerMode write FServerMode;
    // Modo servidor: True = a API ordena; False = ordena só a página recebida.
    property ServerSort: Boolean read FServerSort write FServerSort;
    property ServerTotal: Int64 read FServerTotal write FServerTotal;
    property OnCellText: TRhemCellTextFunc read FCellText write FCellText;
  end;

  TRhemGridColumn = class(TVirtualTreeColumn)
  private
    FFieldName, FSecondaryField, FTrueText, FFalseText, FSuffix, FIconName: string;
    FKind: TRhemColumnKind;
    FDecimals: Integer;
    FSearchable, FFilterable, FSortable, FPill: Boolean;
    function TrueTextStored: Boolean;
    function FalseTextStored: Boolean;
    procedure SetKind(const Value: TRhemColumnKind);
  public
    constructor Create(Collection: TCollection); override;
    procedure Assign(Source: TPersistent); override;
    function Def: TRhemColumnDef;
  published
    property FieldName: string read FFieldName write FFieldName;
    property Kind: TRhemColumnKind read FKind write SetKind default ckText;
    // Segunda linha (ckTwoLine), por exemplo o código abaixo do nome.
    property SecondaryField: string read FSecondaryField write FSecondaryField;
    property DecimalPlaces: Integer read FDecimals write FDecimals default 0;
    property TrueText: string read FTrueText write FTrueText stored TrueTextStored;
    property FalseText: string read FFalseText write FFalseText stored FalseTextStored;
    property Suffix: string read FSuffix write FSuffix;
    property IconName: string read FIconName write FIconName;
    property Searchable: Boolean read FSearchable write FSearchable default True;
    property Filterable: Boolean read FFilterable write FFilterable default True;
    property Sortable: Boolean read FSortable write FSortable default True;
    property PillStyle: Boolean read FPill write FPill default False;
  end;

  TRhemGridCellTextEvent = procedure(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
    var AText: string) of object;
  TRhemGridCellToneEvent = procedure(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
    var ATone: TRhemTone) of object;
  TRhemGridCellImageEvent = procedure(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
    var AGraphic: TGraphic) of object;
  TRhemGridRowEvent = procedure(Sender: TObject; ARow: TJSONObject) of object;

  TRhemDataGrid = class(TCustomVirtualDrawTree)
  private
    FModel: TRhemGridModel;
    FState: TRhemGridState;
    FStateMessage: string;
    FDataMode: TRhemDataMode;
    FKeyField, FStatusField: string;
    FSearchBox: TRhemSearchBox;
    FPagination: TRhemPagination;
    FStatusTabs: TRhemTabBar;
    FRowActions: TPopupMenu;
    FDense, FMultiSelect: Boolean;
    FEmptyTitle, FEmptyDescription: string;
    FColumnMenu: TPopupMenu;
    FSyncing: Boolean;
    FActionNode: PVirtualNode;
    FChangePosted: Boolean;
    FOnGetCellText: TRhemGridCellTextEvent;
    FOnGetCellTone: TRhemGridCellToneEvent;
    FOnGetCellImage: TRhemGridCellImageEvent;
    FOnRowActivate: TRhemGridRowEvent;
    FOnSelectionChanged: TNotifyEvent;
    FOnQueryChanged: TNotifyEvent;
    function GetOptions: TVirtualTreeOptions;
    procedure SetOptions(const Value: TVirtualTreeOptions);
    procedure SetSearchBox(const Value: TRhemSearchBox);
    procedure SetPagination(const Value: TRhemPagination);
    procedure SetStatusTabs(const Value: TRhemTabBar);
    procedure SetRowActions(const Value: TPopupMenu);
    procedure SetDense(const Value: Boolean);
    procedure SetMultiSelect(const Value: Boolean);
    procedure SetDataMode(const Value: TRhemDataMode);
    procedure SetStatusField(const Value: string);
    function GetSearchText: string;
    function GetStatusFilter: TRhemStatusFilter;
    procedure SetStatusFilter(const Value: TRhemStatusFilter);
    function GetPageIndex: Integer;
    function GetPageSize: Integer;
    function GetSortField: string;
    function GetSortDescending: Boolean;
    function GetColumnFilter(const AField: string): string;
    procedure SetColumnFilter(const AField, AValue: string);
    procedure LinkEvents;
    procedure SearchChanged(Sender: TObject);
    procedure StatusChanged(Sender: TObject);
    procedure PageChanged(Sender: TObject);
    procedure ColumnMenuClick(Sender: TObject);
    procedure HeaderQuery(Sender: TVTHeader; var PaintInfo: THeaderPaintInfo; var Elements: THeaderPaintElements);
    procedure HeaderDraw(Sender: TVTHeader; var PaintInfo: THeaderPaintInfo; const Elements: THeaderPaintElements);
    procedure CMStyleChanged(var Message: TMessage); message CM_STYLECHANGED;
    procedure CMRhemGridInfo(var Message: TMessage); message CM_RHEMGRIDINFO;
    procedure CMRhemGridSelect(var Message: TMessage); message CM_RHEMGRIDSELECT;
    procedure CMRhemGridChanged(var Message: TMessage); message CM_RHEMGRIDCHANGED;
    function GridColumn(const AIndex: TColumnIndex): TRhemGridColumn;
    function SelectColumn: TColumnIndex;
    procedure SyncModelColumns;
    procedure SyncLinks;
    procedure QueryChanged;
    procedure ApplyMetrics;
    function S(const AValue: Integer): Integer;
    function CellTone(const ARow: TJSONObject; const AColumn: TRhemGridColumn): TRhemTone;
    procedure PaintCell(const ACanvas: TCanvas; const ARow: TJSONObject; const AColumn: TRhemGridColumn;
      const ARect: TRect; const ANode: PVirtualNode);
  protected
    function GetColumnClass: TVirtualTreeColumnClass; override;
    function GetOptionsClass: TTreeOptionsClass; override;
    procedure DoBeforeItemErase(Canvas: TCanvas; Node: PVirtualNode; ItemRect: TRect; var Color: TColor;
      var EraseAction: TItemEraseAction); override;
    procedure DoPaintNode(var PaintInfo: TVTPaintInfo); override;
    procedure DoAfterItemPaint(Canvas: TCanvas; Node: PVirtualNode; ItemRect: TRect); override;
    procedure DoAfterPaint(Canvas: TCanvas); override;
    procedure DoHeaderClick(const HitInfo: TVTHeaderHitInfo); override;
    procedure DoHeaderMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: TDimension); override;
    function DoGetPopupMenu(Node: PVirtualNode; Column: TColumnIndex; Position: TPoint): TPopupMenu; override;
    procedure DoNodeDblClick(const HitInfo: THitInfo); override;
    procedure DoChange(Node: PVirtualNode); override;
    procedure HandleMouseDown(var Message: TWMMouse; var HitInfo: THitInfo); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Loaded; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AfterConstruction; override;
    procedure ApplyTheme;
    // Dados da API (clonados). ATotal: total do servidor (dmServer); -1 = quantidade recebida.
    procedure SetRows(const AData: TJSONArray; const ATotal: Int64 = -1);
    procedure ClearRows;
    procedure ShowLoading(const AMessage: string = '');
    procedure ShowError(const AMessage: string);
    procedure Rebuild;
    // Rebuild que restaura foco e seleção pelas chaves dadas (capturadas antes de trocar as linhas).
    procedure RebuildKeeping(const AIds: TStringList; const AFocusId: string);
    procedure CaptureKeys(const AIds: TStringList; out AFocusId: string);
    procedure ClearFilters;
    function FocusedRow: TJSONObject;
    function SelectedRows: TArray<TJSONObject>;
    function SelectById(const AId: string): Boolean;
    function RowOfNode(const ANode: PVirtualNode): TJSONObject;
    function ActiveFilterCount: Integer;
    function CellText(const ARow: TJSONObject; const AColumn: TRhemGridColumn): string;
    procedure ShowColumnChooser(const AAnchor: TControl);
    procedure ShowFilterPanel(const AAnchor: TControl);
    procedure ExportToCsv(const AFileName: string);
    function ExportWithDialog: Boolean;
    property Model: TRhemGridModel read FModel;
    property State: TRhemGridState read FState;
    property SearchText: string read GetSearchText;
    property StatusFilter: TRhemStatusFilter read GetStatusFilter write SetStatusFilter;
    property PageIndex: Integer read GetPageIndex;
    property PageSize: Integer read GetPageSize;
    property SortField: string read GetSortField;
    property SortDescending: Boolean read GetSortDescending;
    property ColumnFilter[const AField: string]: string read GetColumnFilter write SetColumnFilter;
  published
    property DataMode: TRhemDataMode read FDataMode write SetDataMode default dmClient;
    property KeyField: string read FKeyField write FKeyField;
    // Campo booleano usado pelo filtro de situação e pela coluna ckStatus padrão.
    property StatusField: string read FStatusField write SetStatusField;
    property SearchBox: TRhemSearchBox read FSearchBox write SetSearchBox;
    property Pagination: TRhemPagination read FPagination write SetPagination;
    // Abas "Todos | Ativos | Inativos" (índices 0, 1 e 2).
    property StatusTabs: TRhemTabBar read FStatusTabs write SetStatusTabs;
    property RowActions: TPopupMenu read FRowActions write SetRowActions;
    property Dense: Boolean read FDense write SetDense default False;
    property MultiSelect: Boolean read FMultiSelect write SetMultiSelect default False;
    property EmptyTitle: string read FEmptyTitle write FEmptyTitle;
    property EmptyDescription: string read FEmptyDescription write FEmptyDescription;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property Constraints;
    property Enabled;
    property Header;
    property Hint;
    property Margins;
    property ParentShowHint;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property TreeOptions: TVirtualTreeOptions read GetOptions write SetOptions;
    property Visible;
    property OnGetCellText: TRhemGridCellTextEvent read FOnGetCellText write FOnGetCellText;
    property OnGetCellTone: TRhemGridCellToneEvent read FOnGetCellTone write FOnGetCellTone;
    property OnGetCellImage: TRhemGridCellImageEvent read FOnGetCellImage write FOnGetCellImage;
    property OnRowActivate: TRhemGridRowEvent read FOnRowActivate write FOnRowActivate;
    property OnSelectionChanged: TNotifyEvent read FOnSelectionChanged write FOnSelectionChanged;
    // dmServer: pesquisa, situação, ordenação ou página mudaram; recarregue da API.
    property OnQueryChanged: TNotifyEvent read FOnQueryChanged write FOnQueryChanged;
    property OnEnter;
    property OnExit;
  end;

implementation

uses
  System.Math, System.StrUtils, System.UITypes, System.DateUtils, System.IOUtils, System.Generics.Defaults,
  Vcl.Themes, Vcl.Dialogs, Vcl.ExtCtrls, VirtualTrees.StyleHooks;

{ TRhemColumnDef }

class function TRhemColumnDef.Make(const AField: string; const AKind: TRhemColumnKind): TRhemColumnDef;
begin
  Result := Default(TRhemColumnDef);
  Result.FieldName := AField;
  Result.Kind := AKind;
  Result.TrueText := 'Ativo';
  Result.FalseText := 'Inativo';
  Result.Searchable := True;
  Result.Filterable := True;
  Result.Sortable := True;
end;

{ TRhemFormat }

var
  BrFormat: TFormatSettings;

class function TRhemFormat.Money(const ACents: Int64): string;
begin
  Result := 'R$ ' + FormatFloat('#,##0.00', ACents / 100, BrFormat);
end;

class function TRhemFormat.Number(const AValue: Double; const ADecimals: Integer): string;
begin
  if ADecimals <= 0 then Result := FormatFloat('#,##0', AValue, BrFormat)
  else Result := FormatFloat('#,##0.' + StringOfChar('0', ADecimals), AValue, BrFormat);
end;

class function TRhemFormat.Date(const AIso: string; const AWithTime: Boolean): string;
var Value: TDateTime;
begin
  Result := AIso;
  if AIso = '' then Exit;
  try
    Value := ISO8601ToDate(AIso, False); // UTC -> hora local
    if AWithTime then Result := FormatDateTime('dd/mm/yyyy hh:nn', Value, BrFormat)
    else Result := FormatDateTime('dd/mm/yyyy', Value, BrFormat);
  except
    on EConvertError do Result := AIso;
  end;
end;

class function TRhemFormat.Value(const ARow: TJSONObject; const ADef: TRhemColumnDef): string;
var V: TJSONValue;
begin
  Result := '';
  if (ARow = nil) or (ADef.FieldName = '') then Exit;
  V := ARow.GetValue(ADef.FieldName);
  if (V = nil) or (V is TJSONNull) then Exit;
  case ADef.Kind of
    ckMoney:
      if V is TJSONNumber then Result := Money(TJSONNumber(V).AsInt64) else Result := V.Value;
    ckNumber:
      if V is TJSONNumber then Result := Number(TJSONNumber(V).AsDouble, ADef.DecimalPlaces) else Result := V.Value;
    ckDate: Result := Date(V.Value, False);
    ckDateTime: Result := Date(V.Value, True);
    ckStatus:
      if V is TJSONBool then
      begin
        if TJSONBool(V).AsBoolean then Result := ADef.TrueText else Result := ADef.FalseText;
      end
      else Result := V.Value;
  else
    if V is TJSONBool then
    begin
      if TJSONBool(V).AsBoolean then Result := 'Sim' else Result := 'Não';
    end
    else Result := V.Value;
  end;
  if (Result <> '') and (ADef.Suffix <> '') then Result := Result + ADef.Suffix;
end;

class function TRhemFormat.Fold(const AText: string): string;
const
  From = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  Into = 'aaaaaeeeeiiiiooooouuuucnaaaaaeeeeiiiiooooouuuucn';
var I, P: Integer;
begin
  Result := AText;
  for I := 1 to Length(Result) do
  begin
    P := Pos(Result[I], From);
    if P > 0 then Result[I] := Into[P];
  end;
  Result := LowerCase(Result);
end;

{ TRhemGridModel }

constructor TRhemGridModel.Create;
begin
  inherited;
  FRows := TObjectList<TJSONObject>.Create(True);
  FFilters := TDictionary<string, string>.Create;
  FSortColumn := -1;
  FPageSize := 25;
  FStatusField := 'active';
  FServerSort := True;
end;

destructor TRhemGridModel.Destroy;
begin
  FFilters.Free;
  FRows.Free;
  inherited;
end;

procedure TRhemGridModel.SetColumns(const ADefs: TArray<TRhemColumnDef>);
begin
  FColumns := ADefs;
  if FSortColumn >= Length(FColumns) then FSortColumn := -1;
end;

procedure TRhemGridModel.Load(const AData: TJSONArray);
var Item: TJSONValue;
begin
  // A visão antiga aponta para linhas que deixam de existir: zera até o próximo Apply.
  FRows.Clear;
  FView := nil;
  FFiltered := nil;
  if AData <> nil then
    for Item in AData do
      if Item is TJSONObject then FRows.Add(TJSONObject(Item.Clone));
end;

procedure TRhemGridModel.Clear;
begin
  FRows.Clear;
  FView := nil;
  FFiltered := nil;
  FServerTotal := 0;
end;

function TRhemGridModel.GetFilter(const AField: string): string;
begin
  if not FFilters.TryGetValue(AField, Result) then Result := '';
end;

procedure TRhemGridModel.SetFilter(const AField, AValue: string);
begin
  if Trim(AValue) = '' then FFilters.Remove(AField) else FFilters.AddOrSetValue(AField, Trim(AValue));
end;

procedure TRhemGridModel.ClearFilters;
begin
  FFilters.Clear;
  FSearch := '';
  FStatus := sfAll;
end;

function TRhemGridModel.ActiveFilterCount: Integer;
begin
  Result := FFilters.Count;
end;

function TRhemGridModel.CellText(const ARow: TJSONObject; const AColumn: Integer): string;
begin
  Result := '';
  if Assigned(FCellText) then Result := FCellText(ARow, AColumn);
  if (Result = '') and (AColumn >= 0) and (AColumn < Length(FColumns)) then
    Result := TRhemFormat.Value(ARow, FColumns[AColumn]);
end;

function TRhemGridModel.Matches(const ARow: TJSONObject): Boolean;
var I: Integer; Needle, Haystack, Filter: string; V: TJSONValue; Found: Boolean;
begin
  if (FStatus <> sfAll) and (FStatusField <> '') then
  begin
    V := ARow.GetValue(FStatusField);
    if not (V is TJSONBool) then Exit(False);
    if TJSONBool(V).AsBoolean <> (FStatus = sfActive) then Exit(False);
  end;
  for I := 0 to High(FColumns) do
    if FFilters.TryGetValue(FColumns[I].FieldName, Filter) and (FColumns[I].FieldName <> '') then
      if Pos(TRhemFormat.Fold(Filter), TRhemFormat.Fold(CellText(ARow, I))) = 0 then Exit(False);
  Needle := TRhemFormat.Fold(Trim(FSearch));
  if Needle = '' then Exit(True);
  Found := False;
  for I := 0 to High(FColumns) do
  begin
    if not FColumns[I].Searchable or (FColumns[I].Kind in [ckImage, ckActions, ckSelect, ckIcon]) then Continue;
    Haystack := CellText(ARow, I);
    if (FColumns[I].Kind = ckTwoLine) and (FColumns[I].SecondaryField <> '') then
      Haystack := Haystack + ' ' + ARow.GetValue<string>(FColumns[I].SecondaryField, '');
    if Pos(Needle, TRhemFormat.Fold(Haystack)) > 0 then
    begin
      Found := True;
      Break;
    end;
  end;
  Result := Found;
end;

function TRhemGridModel.Compare(const A, B: Integer): Integer;
var
  Def: TRhemColumnDef; RowA, RowB: TJSONObject; VA, VB: TJSONValue; NullA, NullB: Boolean;
begin
  Result := 0;
  if (FSortColumn >= 0) and (FSortColumn < Length(FColumns)) then
  begin
    Def := FColumns[FSortColumn];
    RowA := FRows[A]; RowB := FRows[B];
    VA := RowA.GetValue(Def.FieldName); VB := RowB.GetValue(Def.FieldName);
    NullA := (VA = nil) or (VA is TJSONNull);
    NullB := (VB = nil) or (VB is TJSONNull);
    if NullA or NullB then
      Result := Ord(NullA) - Ord(NullB) // vazios sempre por último
    else if (VA is TJSONNumber) and (VB is TJSONNumber) then
      Result := CompareValue(TJSONNumber(VA).AsDouble, TJSONNumber(VB).AsDouble)
    else if (VA is TJSONBool) and (VB is TJSONBool) then
      Result := Ord(TJSONBool(VB).AsBoolean) - Ord(TJSONBool(VA).AsBoolean)
    else if Def.Kind in [ckDate, ckDateTime] then
      Result := CompareStr(VA.Value, VB.Value)
    else
      Result := AnsiCompareText(CellText(RowA, FSortColumn), CellText(RowB, FSortColumn));
    if FSortDescending and not (NullA or NullB) then Result := -Result;
  end;
  if Result = 0 then Result := A - B; // ordenação estável
end;

procedure TRhemGridModel.Apply;
var I, Count, First, Last: Integer; List: TList<Integer>;
begin
  if FServerMode then
  begin
    List := TList<Integer>.Create;
    try
      for I := 0 to FRows.Count - 1 do List.Add(I);
      if not FServerSort and (FSortColumn >= 0) then
        List.Sort(TComparer<Integer>.Construct(
          function(const L, R: Integer): Integer
          begin
            Result := Compare(L, R);
          end));
      FFiltered := List.ToArray;
    finally
      List.Free;
    end;
    FView := FFiltered;
    Exit;
  end;
  List := TList<Integer>.Create;
  try
    for I := 0 to FRows.Count - 1 do
      if Matches(FRows[I]) then List.Add(I);
    if FSortColumn >= 0 then
      List.Sort(TComparer<Integer>.Construct(
        function(const L, R: Integer): Integer
        begin
          Result := Compare(L, R);
        end));
    FFiltered := List.ToArray;
  finally
    List.Free;
  end;
  if FPageSize < 1 then FPageSize := 25;
  if FPageIndex > PageCount - 1 then FPageIndex := PageCount - 1;
  if FPageIndex < 0 then FPageIndex := 0;
  First := FPageIndex * FPageSize;
  Last := Min(First + FPageSize, Length(FFiltered));
  Count := Max(0, Last - First);
  SetLength(FView, Count);
  for I := 0 to Count - 1 do FView[I] := FFiltered[First + I];
end;

function TRhemGridModel.RowAt(const AViewIndex: Integer): TJSONObject;
begin
  if (AViewIndex < 0) or (AViewIndex > High(FView)) then Exit(nil);
  Result := FRows[FView[AViewIndex]];
end;

function TRhemGridModel.ViewCount: Integer;
begin
  Result := Length(FView);
end;

function TRhemGridModel.FilteredRows: TArray<TJSONObject>;
var I: Integer;
begin
  SetLength(Result, Length(FFiltered));
  for I := 0 to High(FFiltered) do Result[I] := FRows[FFiltered[I]];
end;

function TRhemGridModel.TotalCount: Int64;
begin
  if FServerMode then Result := Max(FServerTotal, FRows.Count) else Result := Length(FFiltered);
end;

function TRhemGridModel.PageCount: Integer;
begin
  if TotalCount <= 0 then Result := 1 else Result := Integer((TotalCount + FPageSize - 1) div FPageSize);
end;

function TRhemGridModel.Locate(const AKeyField, AId: string; out APage, AViewIndex: Integer): Boolean;
var I: Integer;
begin
  for I := 0 to High(FFiltered) do
    if FRows[FFiltered[I]].GetValue<string>(AKeyField, '') = AId then
    begin
      if FServerMode then begin APage := FPageIndex; AViewIndex := I; end
      else begin APage := I div FPageSize; AViewIndex := I mod FPageSize; end;
      Exit(True);
    end;
  Result := False;
end;

{ TRhemGridColumn }

constructor TRhemGridColumn.Create(Collection: TCollection);
begin
  inherited;
  FTrueText := 'Ativo';
  FFalseText := 'Inativo';
  FSearchable := True;
  FFilterable := True;
  FSortable := True;
end;

procedure TRhemGridColumn.Assign(Source: TPersistent);
begin
  inherited;
  if Source is TRhemGridColumn then
  begin
    FFieldName := TRhemGridColumn(Source).FFieldName;
    FSecondaryField := TRhemGridColumn(Source).FSecondaryField;
    FKind := TRhemGridColumn(Source).FKind;
    FDecimals := TRhemGridColumn(Source).FDecimals;
    FTrueText := TRhemGridColumn(Source).FTrueText;
    FFalseText := TRhemGridColumn(Source).FFalseText;
    FSuffix := TRhemGridColumn(Source).FSuffix;
    FIconName := TRhemGridColumn(Source).FIconName;
    FSearchable := TRhemGridColumn(Source).FSearchable;
    FFilterable := TRhemGridColumn(Source).FFilterable;
    FSortable := TRhemGridColumn(Source).FSortable;
    FPill := TRhemGridColumn(Source).FPill;
  end;
end;

function TRhemGridColumn.Def: TRhemColumnDef;
begin
  Result := TRhemColumnDef.Make(FFieldName, FKind);
  Result.SecondaryField := FSecondaryField;
  Result.DecimalPlaces := FDecimals;
  Result.TrueText := FTrueText;
  Result.FalseText := FFalseText;
  Result.Suffix := FSuffix;
  Result.Searchable := FSearchable;
  Result.Filterable := FFilterable and not (FKind in [ckImage, ckActions, ckSelect, ckIcon]);
  Result.Sortable := FSortable and not (FKind in [ckImage, ckActions, ckSelect, ckIcon]);
end;

function TRhemGridColumn.FalseTextStored: Boolean;
begin
  Result := FFalseText <> 'Inativo';
end;

function TRhemGridColumn.TrueTextStored: Boolean;
begin
  Result := FTrueText <> 'Ativo';
end;

procedure TRhemGridColumn.SetKind(const Value: TRhemColumnKind);
begin
  FKind := Value;
  if FKind in [ckSelect, ckActions] then
  begin
    Options := Options - [coResizable, coDraggable];
    MinWidth := 44;
  end;
end;

{ TRhemFilterPopup: painel de filtros por coluna (criado sob demanda, não é uma tela). }

type
  TRhemFilterPopup = class(TForm)
  private
    FGrid: TRhemDataGrid;
    FEdits: TList<TPair<string, TEdit>>;
    procedure ApplyClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure EditKeyPress(Sender: TObject; var Key: Char);
    procedure PopupDeactivate(Sender: TObject);
    procedure PopupClose(Sender: TObject; var Action: TCloseAction);
  public
    constructor CreatePopup(AGrid: TRhemDataGrid);
    destructor Destroy; override;
  end;

constructor TRhemFilterPopup.CreatePopup(AGrid: TRhemDataGrid);
var
  Card: TRhemCard; Field: TRhemFormField; Edit: TEdit; Bar: TPanel; Button: TRhemButton;
  I, Count: Integer; Column: TRhemGridColumn; Ppi: Integer;
begin
  inherited CreateNew(nil);
  FGrid := AGrid;
  FEdits := TList<TPair<string, TEdit>>.Create;
  Ppi := AGrid.CurrentPPI;
  BorderStyle := bsNone;
  PopupMode := pmExplicit;
  PopupParent := GetParentForm(AGrid);
  Position := poDesigned;
  KeyPreview := True;
  OnDeactivate := PopupDeactivate;
  OnClose := PopupClose;
  Color := TRhemTheme.Tokens.Surface;
  Width := MulDiv(340, Ppi, 96);
  Card := TRhemCard.Create(Self);
  Card.Parent := Self;
  Card.Align := alClient;
  Card.Variant := cvCard;
  Card.Title := 'Filtrar por coluna';
  Card.Description := 'Contém o texto informado (sem diferenciar acentos).';
  Count := 0;
  for I := 0 to AGrid.Header.Columns.Count - 1 do
  begin
    Column := AGrid.GridColumn(I);
    if (Column = nil) or not Column.Def.Filterable or (Column.FieldName = '') or
      not (coVisible in Column.Options) or (Column.Text = '') then Continue;
    Field := TRhemFormField.Create(Self);
    Field.Parent := Card;
    Field.Align := alTop;
    Field.Top := MaxInt div 2;
    Field.Caption := Column.Text;
    Field.Margins.SetBounds(0, 0, 0, MulDiv(8, Ppi, 96));
    Field.AlignWithMargins := True;
    Edit := TEdit.Create(Self);
    Edit.Parent := Field;
    Edit.Text := AGrid.ColumnFilter[Column.FieldName];
    Edit.OnKeyPress := EditKeyPress;
    Edit.TextHint := 'Contém...';
    FEdits.Add(TPair<string, TEdit>.Create(Column.FieldName, Edit));
    Inc(Count);
  end;
  Bar := TPanel.Create(Self);
  Bar.Parent := Card;
  Bar.Align := alBottom;
  Bar.Height := MulDiv(40, Ppi, 96);
  Bar.BevelOuter := bvNone;
  Bar.ShowCaption := False;
  Bar.ParentBackground := False;
  Bar.StyleElements := [];
  Bar.Color := Card.SurfaceColor;
  Button := TRhemButton.Create(Self);
  Button.Parent := Bar;
  Button.Align := alRight;
  Button.Width := MulDiv(110, Ppi, 96);
  Button.Kind := bkPrimary;
  Button.Caption := 'Aplicar';
  Button.IconName := 'check-mark';
  Button.OnClick := ApplyClick;
  Button := TRhemButton.Create(Self);
  Button.Parent := Bar;
  Button.Align := alRight;
  Button.AlignWithMargins := True;
  Button.Margins.SetBounds(0, 0, MulDiv(8, Ppi, 96), 0);
  Button.Width := MulDiv(100, Ppi, 96);
  Button.Kind := bkGhost;
  Button.Caption := 'Limpar';
  Button.IconName := 'x';
  Button.OnClick := ClearClick;
  if Count = 0 then Card.Description := 'Nenhuma coluna filtrável visível.';
  Height := MulDiv(16 + 26 + 22 + 8 + 16 + 40 + 16, Ppi, 96) + Count * MulDiv(72, Ppi, 96);
end;

destructor TRhemFilterPopup.Destroy;
begin
  FEdits.Free;
  inherited;
end;

procedure TRhemFilterPopup.ApplyClick(Sender: TObject);
var Pair: TPair<string, TEdit>;
begin
  for Pair in FEdits do FGrid.FModel.Filter[Pair.Key] := Pair.Value.Text;
  FGrid.FModel.PageIndex := 0;
  FGrid.Rebuild;
  Close;
end;

procedure TRhemFilterPopup.ClearClick(Sender: TObject);
var Pair: TPair<string, TEdit>;
begin
  for Pair in FEdits do
  begin
    Pair.Value.Text := '';
    FGrid.FModel.Filter[Pair.Key] := '';
  end;
  FGrid.FModel.PageIndex := 0;
  FGrid.Rebuild;
  Close;
end;

procedure TRhemFilterPopup.EditKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then begin Key := #0; ApplyClick(nil); end
  else if Key = #27 then begin Key := #0; Close; end;
end;

procedure TRhemFilterPopup.PopupDeactivate(Sender: TObject);
begin
  Close;
end;

procedure TRhemFilterPopup.PopupClose(Sender: TObject; var Action: TCloseAction);
begin
  Action := caFree;
end;

{ TRhemDataGrid }

constructor TRhemDataGrid.Create(AOwner: TComponent);
begin
  inherited;
  FModel := TRhemGridModel.Create;
  FModel.OnCellText :=
    function(const ARow: TJSONObject; const AColumn: Integer): string
    var Column: TRhemGridColumn;
    begin
      Result := '';
      Column := GridColumn(AColumn);
      if (Column <> nil) and Assigned(FOnGetCellText) then FOnGetCellText(Self, ARow, Column, Result);
    end;
  FKeyField := 'id';
  FStatusField := 'active';
  FEmptyTitle := 'Nenhum registro encontrado';
  FEmptyDescription := 'Cadastre o primeiro registro para vê-lo aqui.';
  BorderStyle := bsNone;
  StyleElements := [seBorder]; // barras de rolagem seguem o VCL Style; o conteúdo usa os tokens
  LineStyle := lsSolid;
  Indent := 0;
  Margin := 0;
  TextMargin := 0;
  TabStop := True;
  IncrementalSearch := isNone;
  with TreeOptions do
  begin
    PaintOptions := [toHideFocusRect, toHotTrack, toAlwaysHideSelection, toThemeAware];
    SelectionOptions := [toFullRowSelect, toRightClickSelect];
    MiscOptions := [toFullRepaintOnResize, toWheelPanning]; // sem toReadOnly: ele bloqueia RootNodeCount
    // Alturas de linha/cabeçalho vêm dos tokens (ApplyMetrics), não da fonte.
    AutoOptions := AutoOptions - [toAutoSpanColumns, toAutoChangeScale];
  end;
  // hoAutoResize + AutoSizeIndex (coluna que ocupa o espaço livre) são definidos no designer.
  Header.Options := [hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible];
  OnHeaderDrawQueryElements := HeaderQuery;
  OnAdvancedHeaderDraw := HeaderDraw;
  Width := 520; Height := 300;
end;

procedure TRhemDataGrid.AfterConstruction;
begin
  inherited; // o Virtual TreeView cria o nó raiz aqui; altura de linha só depois dele
  ApplyMetrics;
  ApplyTheme;
end;

destructor TRhemDataGrid.Destroy;
begin
  FModel.Free;
  inherited;
end;

function TRhemDataGrid.S(const AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

function TRhemDataGrid.GetColumnClass: TVirtualTreeColumnClass;
begin
  Result := TRhemGridColumn;
end;

function TRhemDataGrid.GetOptionsClass: TTreeOptionsClass;
begin
  Result := TVirtualTreeOptions;
end;

function TRhemDataGrid.GetOptions: TVirtualTreeOptions;
begin
  Result := inherited TreeOptions as TVirtualTreeOptions;
end;

procedure TRhemDataGrid.SetOptions(const Value: TVirtualTreeOptions);
begin
  inherited TreeOptions := Value;
end;

function TRhemDataGrid.GridColumn(const AIndex: TColumnIndex): TRhemGridColumn;
begin
  if (AIndex >= 0) and (AIndex < Header.Columns.Count) and (Header.Columns[AIndex] is TRhemGridColumn) then
    Result := TRhemGridColumn(Header.Columns[AIndex])
  else Result := nil;
end;

function TRhemDataGrid.SelectColumn: TColumnIndex;
var I: Integer;
begin
  for I := 0 to Header.Columns.Count - 1 do
    if (GridColumn(I) <> nil) and (GridColumn(I).Kind = ckSelect) and (coVisible in Header.Columns[I].Options) then
      Exit(I);
  Result := -1;
end;

procedure TRhemDataGrid.ApplyMetrics;
begin
  if FDense then DefaultNodeHeight := S(TRhemMetrics.RowHeightDense) else DefaultNodeHeight := S(TRhemMetrics.RowHeight);
  Header.Height := S(TRhemMetrics.HeaderHeight);
end;

procedure TRhemDataGrid.ApplyTheme;
var T: TRhemTokens;
begin
  T := TRhemTheme.Tokens;
  Color := T.Surface;
  Colors.GridLineColor := T.Divider;
  Colors.BorderColor := T.Border;
  Colors.HotColor := T.Text;
  Colors.FocusedSelectionColor := T.Selection;
  Colors.FocusedSelectionBorderColor := T.Selection;
  Colors.UnfocusedSelectionColor := T.Selection;
  Colors.UnfocusedSelectionBorderColor := T.Selection;
  Colors.SelectionTextColor := T.SelectionText;
  Colors.HeaderHotColor := T.Text;
  Colors.SelectionRectangleBlendColor := T.Accent;
  Colors.SelectionRectangleBorderColor := T.Accent;
  Font.Name := TRhemMetrics.FontName;
  Font.Color := T.Text;
  TRhemTheme.ApplyFont(Header.Font, Self, TRhemMetrics.FontSize, T.TextMuted, [fsBold]);
  Header.Background := T.SurfaceElevated;
  Invalidate;
  if HandleAllocated then Header.Invalidate(nil);
end;

procedure TRhemDataGrid.CMStyleChanged(var Message: TMessage);
begin
  inherited;
  TRhemTheme.Invalidate;
  ApplyTheme;
end;

procedure TRhemDataGrid.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  ApplyMetrics;
  if not (csLoading in ComponentState) then Rebuild;
end;

procedure TRhemDataGrid.Loaded;
begin
  inherited;
  // O .dfm pode ter gravado opções/cores do designer; o visual é sempre o dos tokens.
  Header.Options := Header.Options + [hoOwnerDraw];
  TreeOptions.PaintOptions := TreeOptions.PaintOptions + [toAlwaysHideSelection, toHideFocusRect, toHotTrack] -
    [toShowRoot, toShowButtons, toShowTreeLines, toShowVertGridLines, toShowHorzGridLines];
  SetMultiSelect(FMultiSelect);
  TreeOptions.AutoOptions := TreeOptions.AutoOptions - [toAutoChangeScale];
  ApplyMetrics;
  ApplyTheme;
  LinkEvents;
  SyncModelColumns;
  SyncLinks;
end;

procedure TRhemDataGrid.LinkEvents;
begin
  if csDesigning in ComponentState then Exit;
  if FSearchBox <> nil then FSearchBox.OnSearch := SearchChanged;
  if FPagination <> nil then FPagination.OnChange := PageChanged;
  if FStatusTabs <> nil then FStatusTabs.OnChange := StatusChanged;
end;

procedure TRhemDataGrid.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then Exit;
  if AComponent = FSearchBox then FSearchBox := nil;
  if AComponent = FPagination then FPagination := nil;
  if AComponent = FStatusTabs then FStatusTabs := nil;
  if AComponent = FRowActions then FRowActions := nil;
end;

procedure TRhemDataGrid.SetSearchBox(const Value: TRhemSearchBox);
begin
  if FSearchBox = Value then Exit;
  if FSearchBox <> nil then FSearchBox.RemoveFreeNotification(Self);
  FSearchBox := Value;
  if FSearchBox <> nil then FSearchBox.FreeNotification(Self);
  if not (csLoading in ComponentState) then LinkEvents;
end;

procedure TRhemDataGrid.SetPagination(const Value: TRhemPagination);
begin
  if FPagination = Value then Exit;
  if FPagination <> nil then FPagination.RemoveFreeNotification(Self);
  FPagination := Value;
  if FPagination <> nil then FPagination.FreeNotification(Self);
  if not (csLoading in ComponentState) then begin LinkEvents; SyncLinks; end;
end;

procedure TRhemDataGrid.SetStatusTabs(const Value: TRhemTabBar);
begin
  if FStatusTabs = Value then Exit;
  if FStatusTabs <> nil then FStatusTabs.RemoveFreeNotification(Self);
  FStatusTabs := Value;
  if FStatusTabs <> nil then FStatusTabs.FreeNotification(Self);
  if not (csLoading in ComponentState) then LinkEvents;
end;

procedure TRhemDataGrid.SetRowActions(const Value: TPopupMenu);
begin
  if FRowActions = Value then Exit;
  if FRowActions <> nil then FRowActions.RemoveFreeNotification(Self);
  FRowActions := Value;
  if FRowActions <> nil then FRowActions.FreeNotification(Self);
end;

procedure TRhemDataGrid.SetDense(const Value: Boolean);
begin
  if FDense = Value then Exit;
  FDense := Value;
  ApplyMetrics;
  if not (csLoading in ComponentState) then Rebuild;
end;

procedure TRhemDataGrid.SetMultiSelect(const Value: Boolean);
begin
  FMultiSelect := Value;
  if FMultiSelect then TreeOptions.SelectionOptions := TreeOptions.SelectionOptions + [toMultiSelect]
  else TreeOptions.SelectionOptions := TreeOptions.SelectionOptions - [toMultiSelect];
end;

procedure TRhemDataGrid.SetDataMode(const Value: TRhemDataMode);
begin
  if FDataMode = Value then Exit;
  FDataMode := Value;
  FModel.ServerMode := Value = dmServer;
end;

procedure TRhemDataGrid.SetStatusField(const Value: string);
begin
  FStatusField := Value;
  FModel.StatusField := Value;
end;

procedure TRhemDataGrid.SyncModelColumns;
var Defs: TArray<TRhemColumnDef>; I: Integer;
begin
  SetLength(Defs, Header.Columns.Count);
  for I := 0 to High(Defs) do
    if GridColumn(I) <> nil then Defs[I] := GridColumn(I).Def
    else Defs[I] := TRhemColumnDef.Make('');
  FModel.SetColumns(Defs);
  FModel.StatusField := FStatusField;
  FModel.ServerMode := FDataMode = dmServer;
end;

procedure TRhemDataGrid.SyncLinks;
begin
  if FSyncing then Exit;
  FSyncing := True;
  try
    if FPagination <> nil then
    begin
      if (csLoading in ComponentState) or (csDesigning in ComponentState) then Exit;
      FModel.PageSize := FPagination.PageSize;
      FPagination.Update(FModel.TotalCount, FModel.PageIndex);
      FPagination.SelectedCount := SelectedCount;
    end;
  finally
    FSyncing := False;
  end;
end;

procedure TRhemDataGrid.QueryChanged;
begin
  if FDataMode = dmServer then
  begin
    SyncLinks;
    Invalidate;
    if Assigned(FOnQueryChanged) then FOnQueryChanged(Self);
  end
  else Rebuild;
end;

procedure TRhemDataGrid.SearchChanged(Sender: TObject);
begin
  FModel.Search := FSearchBox.Text;
  FModel.PageIndex := 0;
  QueryChanged;
end;

procedure TRhemDataGrid.StatusChanged(Sender: TObject);
begin
  case FStatusTabs.TabIndex of
    1: FModel.Status := sfActive;
    2: FModel.Status := sfInactive;
  else FModel.Status := sfAll;
  end;
  FModel.PageIndex := 0;
  QueryChanged;
end;

procedure TRhemDataGrid.PageChanged(Sender: TObject);
begin
  if FSyncing then Exit;
  FModel.PageSize := FPagination.PageSize;
  FModel.PageIndex := FPagination.PageIndex;
  QueryChanged;
end;

function TRhemDataGrid.GetSearchText: string;
begin
  Result := FModel.Search;
end;

function TRhemDataGrid.GetStatusFilter: TRhemStatusFilter;
begin
  Result := FModel.Status;
end;

procedure TRhemDataGrid.SetStatusFilter(const Value: TRhemStatusFilter);
begin
  FModel.Status := Value;
  if FStatusTabs <> nil then
  begin
    FStatusTabs.OnChange := nil;
    try FStatusTabs.TabIndex := Ord(Value); finally LinkEvents; end;
  end;
end;

function TRhemDataGrid.GetPageIndex: Integer;
begin
  Result := FModel.PageIndex;
end;

function TRhemDataGrid.GetPageSize: Integer;
begin
  Result := FModel.PageSize;
end;

function TRhemDataGrid.GetSortField: string;
begin
  if GridColumn(FModel.SortColumn) <> nil then Result := GridColumn(FModel.SortColumn).FieldName else Result := '';
end;

function TRhemDataGrid.GetSortDescending: Boolean;
begin
  Result := FModel.SortDescending;
end;

function TRhemDataGrid.GetColumnFilter(const AField: string): string;
begin
  Result := FModel.Filter[AField];
end;

procedure TRhemDataGrid.SetColumnFilter(const AField, AValue: string);
begin
  FModel.Filter[AField] := AValue;
end;

function TRhemDataGrid.ActiveFilterCount: Integer;
begin
  Result := FModel.ActiveFilterCount;
end;

procedure TRhemDataGrid.ClearFilters;
begin
  FModel.ClearFilters;
  if FSearchBox <> nil then FSearchBox.Clear;
  SetStatusFilter(sfAll);
  FModel.PageIndex := 0;
  QueryChanged;
end;

procedure TRhemDataGrid.SetRows(const AData: TJSONArray; const ATotal: Int64);
var Ids: TStringList; FocusId: string;
begin
  // As chaves saem das linhas atuais ANTES do Load, que as libera (TObjectList).
  Ids := TStringList.Create;
  try
    CaptureKeys(Ids, FocusId);
    FModel.Load(AData);
    if ATotal >= 0 then FModel.ServerTotal := ATotal else FModel.ServerTotal := FModel.Rows.Count;
    FState := gsReady;
    FStateMessage := '';
    RebuildKeeping(Ids, FocusId);
  finally
    Ids.Free;
  end;
end;

procedure TRhemDataGrid.ClearRows;
begin
  FModel.Clear;
  FState := gsReady;
  FStateMessage := '';
  Rebuild;
end;

procedure TRhemDataGrid.ShowLoading(const AMessage: string);
begin
  FState := gsLoading;
  if AMessage = '' then FStateMessage := 'Carregando registros...' else FStateMessage := AMessage;
  Invalidate;
end;

procedure TRhemDataGrid.ShowError(const AMessage: string);
begin
  FModel.Clear;
  FState := gsError;
  FStateMessage := AMessage;
  Rebuild;
end;

procedure TRhemDataGrid.CaptureKeys(const AIds: TStringList; out AFocusId: string);
var Node: PVirtualNode; Row: TJSONObject;
begin
  AFocusId := '';
  if FocusedNode <> nil then
  begin
    Row := RowOfNode(FocusedNode);
    if Row <> nil then AFocusId := Row.GetValue<string>(FKeyField, '');
  end;
  Node := GetFirstSelected;
  while Node <> nil do
  begin
    Row := RowOfNode(Node);
    if Row <> nil then AIds.Add(Row.GetValue<string>(FKeyField, ''));
    Node := GetNextSelected(Node);
  end;
end;

procedure TRhemDataGrid.Rebuild;
var Ids: TStringList; FocusId: string;
begin
  if csDestroying in ComponentState then Exit;
  Ids := TStringList.Create;
  try
    CaptureKeys(Ids, FocusId);
    RebuildKeeping(Ids, FocusId);
  finally
    Ids.Free;
  end;
end;

procedure TRhemDataGrid.RebuildKeeping(const AIds: TStringList; const AFocusId: string);
var Node: PVirtualNode; Row: TJSONObject;
begin
  if csDestroying in ComponentState then Exit;
  SyncModelColumns;
  FModel.Apply;
  BeginUpdate;
  try
    Clear;
    RootNodeCount := FModel.ViewCount;
    Node := GetFirst;
    while Node <> nil do
    begin
      Row := RowOfNode(Node);
      if (Row <> nil) and (AIds.IndexOf(Row.GetValue<string>(FKeyField, '')) >= 0) then Selected[Node] := True;
      if (Row <> nil) and (AFocusId <> '') and (Row.GetValue<string>(FKeyField, '') = AFocusId) then FocusedNode := Node;
      Node := GetNext(Node);
    end;
  finally
    EndUpdate;
  end;
  SyncLinks;
  Invalidate;
  if HandleAllocated then Header.Invalidate(nil);
end;

function TRhemDataGrid.RowOfNode(const ANode: PVirtualNode): TJSONObject;
begin
  if ANode = nil then Exit(nil);
  Result := FModel.RowAt(ANode.Index);
end;

function TRhemDataGrid.FocusedRow: TJSONObject;
begin
  Result := RowOfNode(FocusedNode);
end;

function TRhemDataGrid.SelectedRows: TArray<TJSONObject>;
var Node: PVirtualNode; List: TList<TJSONObject>;
begin
  List := TList<TJSONObject>.Create;
  try
    Node := GetFirstSelected;
    while Node <> nil do
    begin
      if RowOfNode(Node) <> nil then List.Add(RowOfNode(Node));
      Node := GetNextSelected(Node);
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function TRhemDataGrid.SelectById(const AId: string): Boolean;
var Page, Index: Integer; Node: PVirtualNode;
begin
  Result := False;
  if (AId = '') or not FModel.Locate(FKeyField, AId, Page, Index) then Exit;
  if (FDataMode = dmClient) and (Page <> FModel.PageIndex) then
  begin
    FModel.PageIndex := Page;
    Rebuild;
  end;
  Node := GetFirst;
  while (Node <> nil) and (Integer(Node.Index) <> Index) do Node := GetNext(Node);
  if Node = nil then Exit;
  ClearSelection;
  Selected[Node] := True;
  FocusedNode := Node;
  ScrollIntoView(Node, False);
  Result := True;
end;

function TRhemDataGrid.CellText(const ARow: TJSONObject; const AColumn: TRhemGridColumn): string;
begin
  if (ARow = nil) or (AColumn = nil) then Exit('');
  Result := FModel.CellText(ARow, AColumn.Index);
end;

function TRhemDataGrid.CellTone(const ARow: TJSONObject; const AColumn: TRhemGridColumn): TRhemTone;
var V: TJSONValue;
begin
  Result := rtNeutral;
  V := ARow.GetValue(AColumn.FieldName);
  if (V is TJSONBool) and TJSONBool(V).AsBoolean then Result := rtSuccess;
  if Assigned(FOnGetCellTone) then FOnGetCellTone(Self, ARow, AColumn, Result);
end;

{ pintura }

procedure TRhemDataGrid.DoBeforeItemErase(Canvas: TCanvas; Node: PVirtualNode; ItemRect: TRect;
  var Color: TColor; var EraseAction: TItemEraseAction);
var T: TRhemTokens;
begin
  T := TRhemTheme.Tokens;
  if Selected[Node] then Color := T.Selection
  else if Node = HotNode then Color := T.SurfaceHover
  else Color := T.Surface;
  EraseAction := eaColor;
  inherited;
end;

procedure TRhemDataGrid.DoAfterItemPaint(Canvas: TCanvas; Node: PVirtualNode; ItemRect: TRect);
var T: TRhemTokens;
begin
  T := TRhemTheme.Tokens;
  if Node = FocusedNode then
  begin
    // Linha focada pelo teclado: barra de destaque à esquerda (sem retângulo pontilhado).
    Canvas.Brush.Color := T.Accent;
    if Focused then Canvas.FillRect(Rect(ItemRect.Left, ItemRect.Top, ItemRect.Left + S(3), ItemRect.Bottom));
  end;
  RhemLine(Canvas, ItemRect.Left, ItemRect.Bottom - 1, ItemRect.Right, ItemRect.Bottom - 1, T.Divider);
  inherited;
end;

procedure TRhemDataGrid.DoPaintNode(var PaintInfo: TVTPaintInfo);
var Row: TJSONObject; Column: TRhemGridColumn; R: TRect;
begin
  Row := RowOfNode(PaintInfo.Node);
  Column := GridColumn(PaintInfo.Column);
  if (Row = nil) or (Column = nil) then Exit;
  R := PaintInfo.CellRect;
  if PaintInfo.Column = Header.Columns.GetFirstVisibleColumn then Inc(R.Left, S(16)) else Inc(R.Left, S(12));
  Dec(R.Right, S(12));
  PaintCell(PaintInfo.Canvas, Row, Column, R, PaintInfo.Node);
  inherited;
end;

procedure TRhemDataGrid.PaintCell(const ACanvas: TCanvas; const ARow: TJSONObject; const AColumn: TRhemGridColumn;
  const ARect: TRect; const ANode: PVirtualNode);
var
  T: TRhemTokens; Text, Second: string; TextColor: TColor; R, Box: TRect; H, Mid, Size: Integer;
  Graphic: TGraphic; Icon: string; IsSelected: Boolean;
begin
  T := TRhemTheme.Tokens;
  ACanvas.Refresh; // ver HeaderDraw: o DC pode ter sido restaurado pelo Virtual TreeView
  IsSelected := Selected[ANode];
  if IsSelected then TextColor := T.SelectionText else TextColor := T.Text;
  if not Enabled then TextColor := T.TextDisabled;
  TRhemTheme.ApplyFont(ACanvas.Font, Self, TRhemMetrics.FontSize, TextColor);
  case AColumn.Kind of
    ckSelect:
      begin
        Size := S(18);
        Box := Rect(ARect.Left, ARect.Top + (ARect.Height - Size) div 2, ARect.Left + Size, 0);
        Box.Bottom := Box.Top + Size;
        if IsSelected then
        begin
          RhemFillRoundRect(ACanvas, Box, S(5), T.Accent, clNone);
          TRhemIcons.Draw(ACanvas, 'check-mark', Box, S(14), T.AccentText);
        end
        else RhemFillRoundRect(ACanvas, Box, S(5), T.InputBackground, T.BorderStrong, 1.5 * CurrentPPI / 96);
      end;
    ckTwoLine:
      begin
        Text := CellText(ARow, AColumn);
        Second := ARow.GetValue<string>(AColumn.SecondaryField, '');
        H := ACanvas.TextHeight('Ag');
        Mid := ARect.Top + ARect.Height div 2;
        if Second = '' then RhemDrawText(ACanvas, Text, ARect, AColumn.Alignment)
        else
        begin
          ACanvas.Font.Style := [fsBold];
          RhemDrawText(ACanvas, Text, Rect(ARect.Left, Mid - H - S(1), ARect.Right, Mid + S(1)), AColumn.Alignment);
          TRhemTheme.ApplyFont(ACanvas.Font, Self, TRhemMetrics.FontSizeSmall, T.TextMuted);
          RhemDrawText(ACanvas, Second, Rect(ARect.Left, Mid + S(1), ARect.Right, Mid + H + S(2)), AColumn.Alignment);
        end;
      end;
    ckStatus:
      begin
        Text := CellText(ARow, AColumn);
        if Text <> '' then
          if AColumn.PillStyle then
            TRhemStatusIndicator.DrawIndicator(ACanvas, ARect, Text, CellTone(ARow, AColumn), ssPill, CurrentPPI)
          else
            TRhemStatusIndicator.DrawIndicator(ACanvas, ARect, Text, CellTone(ARow, AColumn), ssDot, CurrentPPI);
      end;
    ckIcon:
      begin
        Icon := AColumn.IconName;
        Text := CellText(ARow, AColumn);
        if Text <> '' then Icon := Text;
        TRhemIcons.Draw(ACanvas, Icon, Rect(ARect.Left, ARect.Top, ARect.Left + S(20), ARect.Bottom),
          S(TRhemMetrics.IconSize), T.ToneColor(CellTone(ARow, AColumn)));
      end;
    ckImage:
      begin
        Size := ARect.Height - S(10);
        Box := Rect(ARect.Left, ARect.Top + S(5), ARect.Left + Size, ARect.Top + S(5) + Size);
        Graphic := nil;
        if Assigned(FOnGetCellImage) then FOnGetCellImage(Self, ARow, AColumn, Graphic);
        if (Graphic <> nil) and not Graphic.Empty then
          ACanvas.StretchDraw(Box, Graphic)
        else
        begin
          RhemFillRoundRect(ACanvas, Box, S(6), T.SurfaceElevated, T.Divider);
          TRhemIcons.Draw(ACanvas, 'image', Box, S(16), T.TextMuted);
        end;
      end;
    ckActions:
      begin
        R := Rect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom);
        if (ANode = HotNode) or IsSelected then
          RhemFillRoundRect(ACanvas, Rect(R.CenterPoint.X - S(15), R.CenterPoint.Y - S(15),
            R.CenterPoint.X + S(15), R.CenterPoint.Y + S(15)), S(6), RhemBlend(T.SurfaceHover, T.Text, 0.06), clNone);
        TRhemIcons.Draw(ACanvas, 'more-vertical', R, S(TRhemMetrics.IconSize), T.TextMuted);
      end;
  else
    Text := CellText(ARow, AColumn);
    if (Text = '') and (AColumn.Kind in [ckNumber, ckMoney, ckDate, ckDateTime]) then
    begin
      ACanvas.Font.Color := T.TextDisabled;
      Text := '—';
    end;
    RhemDrawText(ACanvas, Text, ARect, AColumn.Alignment);
  end;
end;

procedure TRhemDataGrid.DoAfterPaint(Canvas: TCanvas);
var T: TRhemTokens; R, IconR, Pill: TRect; Icon, Title, Detail: string; IconColor: TColor; Y, W: Integer;
begin
  inherited;
  T := TRhemTheme.Tokens;
  Canvas.Refresh;
  if (FState = gsLoading) and (RootNodeCount > 0) then
  begin
    TRhemTheme.ApplyFont(Canvas.Font, Self, TRhemMetrics.FontSizeSmall, T.Accent, [fsBold]);
    W := Canvas.TextWidth(FStateMessage) + S(44);
    Pill := Rect((ClientWidth - W) div 2, S(8), (ClientWidth + W) div 2, S(8) + S(28));
    RhemFillRoundRect(Canvas, Pill, S(14), T.SurfaceElevated, T.Border);
    TRhemIcons.Draw(Canvas, 'loader', Rect(Pill.Left + S(10), Pill.Top, Pill.Left + S(28), Pill.Bottom), S(14), T.Accent);
    RhemDrawText(Canvas, FStateMessage, Rect(Pill.Left + S(32), Pill.Top, Pill.Right - S(8), Pill.Bottom));
    Exit;
  end;
  if (RootNodeCount > 0) and (FState = gsReady) then Exit;
  case FState of
    gsLoading:
      begin
        Icon := 'loader'; IconColor := T.Accent; Title := FStateMessage; Detail := '';
      end;
    gsError:
      begin
        Icon := 'alert'; IconColor := T.Danger; Title := 'Não foi possível carregar os registros';
        Detail := FStateMessage;
      end;
  else
    Icon := 'inbox'; IconColor := T.TextMuted; Title := FEmptyTitle;
    if (FModel.Search <> '') or (FModel.Status <> sfAll) or (FModel.ActiveFilterCount > 0) then
      Detail := 'Nenhum registro corresponde à pesquisa ou aos filtros aplicados.'
    else Detail := FEmptyDescription;
  end;
  R := ClientRect;
  Y := R.Top + Max(S(24), (R.Height - S(140)) div 2);
  IconR := Rect(R.CenterPoint.X - S(28), Y, R.CenterPoint.X + S(28), Y + S(56));
  RhemFillRoundRect(Canvas, IconR, S(28), RhemBlend(T.Surface, IconColor, 0.12), clNone);
  TRhemIcons.Draw(Canvas, Icon, IconR, S(26), IconColor);
  TRhemTheme.ApplyFont(Canvas.Font, Self, TRhemMetrics.FontSizeTitle - 1, T.Text, [fsBold]);
  RhemDrawText(Canvas, Title, Rect(R.Left + S(16), IconR.Bottom + S(12), R.Right - S(16), IconR.Bottom + S(36)), taCenter);
  if Detail <> '' then
  begin
    TRhemTheme.ApplyFont(Canvas.Font, Self, TRhemMetrics.FontSize, T.TextMuted);
    RhemDrawText(Canvas, Detail, Rect(R.Left + S(24), IconR.Bottom + S(40), R.Right - S(24), IconR.Bottom + S(84)),
      taCenter, True);
  end;
end;

procedure TRhemDataGrid.HeaderQuery(Sender: TVTHeader; var PaintInfo: THeaderPaintInfo;
  var Elements: THeaderPaintElements);
begin
  Elements := [hpeBackground, hpeText, hpeSortGlyph, hpeHeaderGlyph];
end;

procedure TRhemDataGrid.HeaderDraw(Sender: TVTHeader; var PaintInfo: THeaderPaintInfo;
  const Elements: THeaderPaintElements);
var
  T: TRhemTokens; R, TextR, Box: TRect; Column: TRhemGridColumn; Color: TColor; Sorted: Boolean;
  TextW, IconX, Size, I, SelectedRows: Integer; Node: PVirtualNode;
begin
  T := TRhemTheme.Tokens;
  R := PaintInfo.PaintRectangle;
  // O Virtual TreeView restaura o DC (RestoreDC) entre colunas: força o TCanvas a reselecionar
  // a fonte, senão uma coluna com a mesma fonte da anterior sairia com a fonte padrão do cabeçalho.
  PaintInfo.TargetCanvas.Refresh;
  if hpeBackground in Elements then
  begin
    PaintInfo.TargetCanvas.Brush.Color := T.SurfaceElevated;
    if PaintInfo.IsHoverIndex and (PaintInfo.Column <> nil) then
      PaintInfo.TargetCanvas.Brush.Color := RhemBlend(T.SurfaceElevated, T.Text, 0.04);
    PaintInfo.TargetCanvas.FillRect(R);
    RhemLine(PaintInfo.TargetCanvas, R.Left, R.Bottom - 1, R.Right, R.Bottom - 1, T.Border);
  end;
  if not (hpeText in Elements) or (PaintInfo.Column = nil) or not (PaintInfo.Column is TRhemGridColumn) then Exit;
  Column := TRhemGridColumn(PaintInfo.Column);
  TextR := R;
  if Column.Index = Header.Columns.GetFirstVisibleColumn then Inc(TextR.Left, S(16)) else Inc(TextR.Left, S(12));
  Dec(TextR.Right, S(12));
  Dec(TextR.Bottom, 1);
  if Column.Kind = ckSelect then
  begin
    // Caixa "selecionar todos" (somente com seleção múltipla).
    if not FMultiSelect then Exit;
    Size := S(18);
    Box := Rect(TextR.Left, TextR.Top + (TextR.Height - Size) div 2, TextR.Left + Size, 0);
    Box.Bottom := Box.Top + Size;
    SelectedRows := 0;
    Node := GetFirst;
    while Node <> nil do begin if Selected[Node] then Inc(SelectedRows); Node := GetNext(Node); end;
    if (SelectedRows > 0) and (SelectedRows = Integer(RootNodeCount)) then
    begin
      RhemFillRoundRect(PaintInfo.TargetCanvas, Box, S(5), T.Accent, clNone);
      TRhemIcons.Draw(PaintInfo.TargetCanvas, 'check-mark', Box, S(14), T.AccentText);
    end
    else
    begin
      RhemFillRoundRect(PaintInfo.TargetCanvas, Box, S(5), T.InputBackground, T.BorderStrong, 1.5 * CurrentPPI / 96);
      if SelectedRows > 0 then
      begin
        PaintInfo.TargetCanvas.Brush.Color := T.Accent;
        PaintInfo.TargetCanvas.FillRect(Rect(Box.Left + S(5), Box.CenterPoint.Y - S(1), Box.Right - S(5), Box.CenterPoint.Y + S(1)));
      end;
    end;
    Exit;
  end;
  Sorted := (FModel.SortColumn = Column.Index) and Column.Def.Sortable;
  if Sorted or PaintInfo.IsHoverIndex then Color := T.Text else Color := T.TextMuted;
  TRhemTheme.ApplyFont(PaintInfo.TargetCanvas.Font, Self, TRhemMetrics.FontSize, Color, [fsBold]);
  TextW := PaintInfo.TargetCanvas.TextWidth(Column.Text);
  Size := S(14);
  if Column.Alignment = taRightJustify then
  begin
    if Sorted or (PaintInfo.IsHoverIndex and Column.Def.Sortable) then Dec(TextR.Right, Size + S(6));
    RhemDrawText(PaintInfo.TargetCanvas, Column.Text, TextR, taRightJustify);
    IconX := TextR.Right + S(6);
  end
  else
  begin
    RhemDrawText(PaintInfo.TargetCanvas, Column.Text, Rect(TextR.Left, TextR.Top, TextR.Right - Size - S(6), TextR.Bottom),
      Column.Alignment);
    IconX := Min(TextR.Left + TextW + S(6), TextR.Right - Size);
  end;
  if Sorted then
  begin
    if FModel.SortDescending then
      TRhemIcons.Draw(PaintInfo.TargetCanvas, 'arrow-down', Rect(IconX, TextR.Top, IconX + Size, TextR.Bottom), Size, T.Accent)
    else
      TRhemIcons.Draw(PaintInfo.TargetCanvas, 'arrow-up', Rect(IconX, TextR.Top, IconX + Size, TextR.Bottom), Size, T.Accent);
  end
  else if PaintInfo.IsHoverIndex and Column.Def.Sortable then
    TRhemIcons.Draw(PaintInfo.TargetCanvas, 'sort', Rect(IconX, TextR.Top, IconX + Size, TextR.Bottom), Size, T.TextMuted);
  // Filtro ativo na coluna: ponto de destaque após o título.
  if FModel.Filter[Column.FieldName] <> '' then
  begin
    I := IconX + Size + S(6);
    if not Sorted then I := IconX;
    RhemFillCircle(PaintInfo.TargetCanvas, Point(I + S(3), TextR.CenterPoint.Y), 3 * CurrentPPI / 96, T.Accent);
  end;
end;

{ interação }

procedure TRhemDataGrid.DoHeaderClick(const HitInfo: TVTHeaderHitInfo);
var Column: TRhemGridColumn;
begin
  inherited;
  if HitInfo.Button <> mbLeft then Exit;
  Column := GridColumn(HitInfo.Column);
  if Column = nil then Exit;
  if Column.Kind = ckSelect then
  begin
    if not FMultiSelect then Exit;
    if SelectedCount = Integer(RootNodeCount) then ClearSelection else SelectAll(True);
    Header.Invalidate(nil);
    Exit;
  end;
  if not Column.Def.Sortable then Exit;
  // Ascendente -> descendente -> sem ordenação.
  if FModel.SortColumn <> Column.Index then
  begin
    FModel.SortColumn := Column.Index;
    FModel.SortDescending := False;
  end
  else if not FModel.SortDescending then FModel.SortDescending := True
  else FModel.SortColumn := -1;
  QueryChanged;
  Header.Invalidate(nil);
end;

procedure TRhemDataGrid.DoHeaderMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: TDimension);
begin
  inherited;
  if (Button = mbRight) and not (csDesigning in ComponentState) then ShowColumnChooser(nil);
end;

function TRhemDataGrid.DoGetPopupMenu(Node: PVirtualNode; Column: TColumnIndex; Position: TPoint): TPopupMenu;
begin
  if (Node <> nil) and (FRowActions <> nil) then
  begin
    // O menu age sobre a linha clicada: garante a seleção/foco antes do OnClick do item.
    if not Selected[Node] then
    begin
      ClearSelection;
      Selected[Node] := True;
    end;
    FocusedNode := Node;
    FActionNode := Node;
    Exit(FRowActions);
  end;
  Result := inherited DoGetPopupMenu(Node, Column, Position);
end;

procedure TRhemDataGrid.HandleMouseDown(var Message: TWMMouse; var HitInfo: THitInfo);
var Column: TRhemGridColumn; Node: PVirtualNode; P: TPoint; R: TRect;
begin
  Node := HitInfo.HitNode;
  Column := GridColumn(HitInfo.HitColumn);
  if (Node <> nil) and (Column <> nil) and (Message.Msg = WM_LBUTTONDOWN) then
  begin
    if (Column.Kind = ckSelect) and FMultiSelect then
    begin
      // Caixa de seleção: alterna somente esta linha, preservando as demais.
      Selected[Node] := not Selected[Node];
      FocusedNode := Node;
      Header.Invalidate(nil);
      Exit;
    end;
    if (Column.Kind = ckActions) and (FRowActions <> nil) then
    begin
      if not Selected[Node] then
      begin
        ClearSelection;
        Selected[Node] := True;
      end;
      FocusedNode := Node;
      FActionNode := Node;
      R := GetDisplayRect(Node, HitInfo.HitColumn, False);
      P := ClientToScreen(Point(R.Right - S(8), R.Bottom));
      FRowActions.PopupComponent := Self;
      FRowActions.Popup(P.X - S(160), P.Y);
      Exit;
    end;
  end;
  inherited;
end;

procedure TRhemDataGrid.DoNodeDblClick(const HitInfo: THitInfo);
begin
  inherited;
  if (HitInfo.HitNode <> nil) and Assigned(FOnRowActivate) and (GridColumn(HitInfo.HitColumn) <> nil) and
    not (GridColumn(HitInfo.HitColumn).Kind in [ckSelect, ckActions]) then
    FOnRowActivate(Self, RowOfNode(HitInfo.HitNode));
end;

procedure TRhemDataGrid.KeyDown(var Key: Word; Shift: TShiftState);
var R: TRect; P: TPoint;
begin
  if (Key = VK_RETURN) and (FocusedNode <> nil) then
  begin
    Key := 0;
    if Assigned(FOnRowActivate) then FOnRowActivate(Self, FocusedRow);
    Exit;
  end;
  if ((Key = VK_APPS) or ((Key = VK_F10) and (ssShift in Shift))) and (FocusedNode <> nil) and (FRowActions <> nil) then
  begin
    Key := 0;
    R := GetDisplayRect(FocusedNode, NoColumn, False);
    P := ClientToScreen(Point(R.Left + S(24), R.Bottom));
    FRowActions.PopupComponent := Self;
    FRowActions.Popup(P.X, P.Y);
    Exit;
  end;
  inherited;
end;

procedure TRhemDataGrid.DoChange(Node: PVirtualNode);
begin
  inherited;
  if FPagination <> nil then FPagination.SelectedCount := SelectedCount;
  if HandleAllocated then Header.Invalidate(nil);
  // Limpar + selecionar + focar geram várias notificações: a tela recebe só a final.
  if Assigned(FOnSelectionChanged) and HandleAllocated and not FChangePosted and
    not (csDestroying in ComponentState) then
  begin
    FChangePosted := True;
    PostMessage(Handle, CM_RHEMGRIDCHANGED, 0, 0);
  end;
end;

procedure TRhemDataGrid.CMRhemGridChanged(var Message: TMessage);
begin
  FChangePosted := False;
  if Assigned(FOnSelectionChanged) and not (csDestroying in ComponentState) then FOnSelectionChanged(Self);
end;

procedure TRhemDataGrid.CMRhemGridInfo(var Message: TMessage);
begin
  case Message.WParam of
    0: Message.Result := RootNodeCount;
    1: Message.Result := LRESULT(FModel.TotalCount);
    2: Message.Result := Ord(FState);
  else Message.Result := -1;
  end;
end;

procedure TRhemDataGrid.CMRhemGridSelect(var Message: TMessage);
var Node: PVirtualNode;
begin
  Message.Result := 0;
  Node := GetFirst;
  while (Node <> nil) and (Integer(Node.Index) <> Integer(Message.WParam)) do Node := GetNext(Node);
  if Node = nil then Exit;
  ClearSelection;
  Selected[Node] := True;
  FocusedNode := Node;
  Message.Result := 1;
end;

{ colunas, filtros e exportação }

procedure TRhemDataGrid.ShowColumnChooser(const AAnchor: TControl);
var I: Integer; Item: TMenuItem; Column: TRhemGridColumn; P: TPoint;
begin
  if FColumnMenu = nil then FColumnMenu := TPopupMenu.Create(Self);
  FColumnMenu.Items.Clear;
  for I := 0 to Header.Columns.Count - 1 do
  begin
    Column := GridColumn(I);
    if (Column = nil) or (Column.Kind in [ckSelect, ckActions]) or (Column.Text = '') then Continue;
    Item := TMenuItem.Create(FColumnMenu);
    Item.Caption := Column.Text;
    Item.Tag := I;
    Item.Checked := coVisible in Column.Options;
    Item.OnClick := ColumnMenuClick;
    FColumnMenu.Items.Add(Item);
  end;
  if AAnchor <> nil then P := AAnchor.ClientToScreen(Point(0, AAnchor.Height))
  else P := Mouse.CursorPos;
  FColumnMenu.Popup(P.X, P.Y);
end;

procedure TRhemDataGrid.ColumnMenuClick(Sender: TObject);
var Column: TVirtualTreeColumn; Visible: Integer; I: Integer;
begin
  Column := Header.Columns[TMenuItem(Sender).Tag];
  if coVisible in Column.Options then
  begin
    // Mantém pelo menos uma coluna de dados visível.
    Visible := 0;
    for I := 0 to Header.Columns.Count - 1 do
      if (coVisible in Header.Columns[I].Options) and (GridColumn(I) <> nil) and
        not (GridColumn(I).Kind in [ckSelect, ckActions]) then Inc(Visible);
    if Visible <= 1 then Exit;
    Column.Options := Column.Options - [coVisible];
  end
  else Column.Options := Column.Options + [coVisible];
  Invalidate;
end;

procedure TRhemDataGrid.ShowFilterPanel(const AAnchor: TControl);
var Popup: TRhemFilterPopup; P: TPoint;
begin
  if FDataMode = dmServer then
  begin
    TRhemDialog.Info('Pesquisa no servidor',
      'Com muitos registros, a pesquisa e a situação são processadas pela API. Use a pesquisa para refinar a lista.');
    Exit;
  end;
  Popup := TRhemFilterPopup.CreatePopup(Self);
  if AAnchor <> nil then P := AAnchor.ClientToScreen(Point(0, AAnchor.Height + S(4)))
  else P := ClientToScreen(Point(0, 0));
  Popup.Left := P.X;
  Popup.Top := P.Y;
  Popup.Show;
end;

procedure TRhemDataGrid.ExportToCsv(const AFileName: string);
var
  Lines: TStringList; Columns: TList<TRhemGridColumn>; I: Integer; Row: TJSONObject; Cells: TArray<string>;
  Rows: TArray<TJSONObject>;
  function Quote(const AText: string): string;
  begin
    Result := '"' + StringReplace(AText, '"', '""', [rfReplaceAll]) + '"';
  end;
begin
  Columns := TList<TRhemGridColumn>.Create;
  Lines := TStringList.Create;
  try
    for I := 0 to Header.Columns.Count - 1 do
      if (GridColumn(I) <> nil) and (coVisible in Header.Columns[I].Options) and
        not (GridColumn(I).Kind in [ckSelect, ckActions, ckImage, ckIcon]) and (GridColumn(I).Text <> '') then
        Columns.Add(GridColumn(I));
    SetLength(Cells, Columns.Count);
    for I := 0 to Columns.Count - 1 do Cells[I] := Quote(Columns[I].Text);
    Lines.Add(string.Join(';', Cells));
    if FDataMode = dmClient then Rows := FModel.FilteredRows
    else
    begin
      SetLength(Rows, FModel.ViewCount);
      for I := 0 to High(Rows) do Rows[I] := FModel.RowAt(I);
    end;
    for Row in Rows do
    begin
      for I := 0 to Columns.Count - 1 do
      begin
        Cells[I] := CellText(Row, Columns[I]);
        if (Columns[I].Kind = ckTwoLine) and (Columns[I].SecondaryField <> '') then
          Cells[I] := Cells[I] + ' (' + Row.GetValue<string>(Columns[I].SecondaryField, '') + ')';
        Cells[I] := Quote(Cells[I]);
      end;
      Lines.Add(string.Join(';', Cells));
    end;
    Lines.WriteBOM := True;
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Lines.Free;
    Columns.Free;
  end;
end;

function TRhemDataGrid.ExportWithDialog: Boolean;
var Dialog: TSaveDialog;
begin
  Dialog := TSaveDialog.Create(nil);
  try
    Dialog.Filter := 'CSV (separado por ponto e vírgula)|*.csv';
    Dialog.DefaultExt := 'csv';
    Dialog.FileName := 'registros.csv';
    Dialog.Options := Dialog.Options + [ofOverwritePrompt, ofPathMustExist];
    Result := Dialog.Execute;
    if Result then ExportToCsv(Dialog.FileName);
  finally
    Dialog.Free;
  end;
end;

initialization
  // Barras de rolagem com o VCL Style ativo (o Virtual TreeView registra só as próprias classes).
  TCustomStyleEngine.RegisterStyleHook(TRhemDataGrid, TVclStyleScrollBarsHook);
  BrFormat := TFormatSettings.Create('pt-BR');
  BrFormat.DecimalSeparator := ',';
  BrFormat.ThousandSeparator := '.';

finalization
  TCustomStyleEngine.UnRegisterStyleHook(TRhemDataGrid, TVclStyleScrollBarsHook);

end.
