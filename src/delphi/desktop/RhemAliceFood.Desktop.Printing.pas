unit RhemAliceFood.Desktop.Printing;

// Tela "Impressão" da filial (Fase 6), em três abas:
//   Fila        trabalhos de impressão (produção por setor, pré-conta, comprovante). Imprime em
//               ESC/POS (F5) na impressora do setor (nome no Windows ou IP e porta) ou, sem setor,
//               na impressora do caixa escolhida aqui. Sem impressora, mostra a prévia e o
//               operador marca como impresso. "Imprimir automaticamente" consulta a fila a cada
//               5 segundos e imprime os pendentes.
//   Setores     cadastro dos setores de produção (cozinha, bar...) e da impressora de cada um.
//   Categorias  para qual setor vai cada categoria do cardápio.
// O servidor monta o texto; aqui só se envia à impressora e informa o resultado.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels, RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TPrintingFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonHeaderNew: TRhemButton;
    TabsMain: TRhemTabBar;
    CardPanelMain: TCardPanel;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    // Fila
    CardQueue: TCard;
    QueueBody: TRhemCard;
    PreviewCard: TRhemCard;
    MemoPreview: TMemo;
    PreviewActions: TRhemCard;
    ButtonPrint: TRhemButton;
    ButtonMarkPrinted: TRhemButton;
    ButtonReprint: TRhemButton;
    QueueList: TRhemCard;
    QueueToolbar: TRhemCard;
    StatusQueue: TRhemTabBar;
    ButtonQueueRefresh: TRhemButton;
    CheckAutoPrint: TCheckBox;
    QueueSettings: TRhemCard;
    FieldCashPrinter: TRhemFormField;
    ComboCashPrinter: TComboBox;
    GridJobs: TRhemDataGrid;
    TimerQueue: TTimer;
    // Setores
    CardSectors: TCard;
    SectorsBody: TRhemCard;
    SectorEditor: TRhemCard;
    FieldSectorName: TRhemFormField;
    EditSectorName: TEdit;
    FieldSectorPrinter: TRhemFormField;
    ComboSectorPrinter: TComboBox;
    SectorNetworkRow: TRhemCard;
    FieldSectorHost: TRhemFormField;
    EditSectorHost: TEdit;
    FieldSectorPort: TRhemFormField;
    EditSectorPort: TEdit;
    SectorColumnsRow: TRhemCard;
    FieldSectorColumns: TRhemFormField;
    ComboSectorColumns: TComboBox;
    CheckSectorActive: TCheckBox;
    SectorEditorActions: TRhemCard;
    ButtonSectorSave: TRhemButton;
    ButtonSectorCancel: TRhemButton;
    SectorList: TRhemCard;
    SectorToolbar: TRhemCard;
    SearchSector: TRhemSearchBox;
    StatusSector: TRhemTabBar;
    ButtonSectorRefresh: TRhemButton;
    GridSector: TRhemDataGrid;
    PopupSectorActions: TPopupMenu;
    MenuSectorEdit: TMenuItem;
    MenuSectorDeactivate: TMenuItem;
    MenuSectorActivate: TMenuItem;
    // Categorias por setor
    CardLinks: TCard;
    LinksBody: TRhemCard;
    LinkEditor: TRhemCard;
    FieldLinkCategory: TRhemFormField;
    ComboLinkCategory: TComboBox;
    FieldLinkSector: TRhemFormField;
    ComboLinkSector: TComboBox;
    CheckLinkActive: TCheckBox;
    LinkEditorActions: TRhemCard;
    ButtonLinkSave: TRhemButton;
    ButtonLinkCancel: TRhemButton;
    LinkList: TRhemCard;
    LinkToolbar: TRhemCard;
    StatusLink: TRhemTabBar;
    ButtonLinkRefresh: TRhemButton;
    GridLink: TRhemDataGrid;
    PopupLinkActions: TPopupMenu;
    MenuLinkEdit: TMenuItem;
    MenuLinkDeactivate: TMenuItem;
    MenuLinkActivate: TMenuItem;
    procedure TabsMainChange(Sender: TObject);
    procedure ButtonHeaderNewClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure MenuEditClick(Sender: TObject);
    procedure MenuDeactivateClick(Sender: TObject);
    procedure MenuActivateClick(Sender: TObject);
    procedure GridRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure GridJobsSelectionChanged(Sender: TObject);
    procedure StatusQueueChange(Sender: TObject);
    procedure ButtonQueueRefreshClick(Sender: TObject);
    procedure ButtonPrintClick(Sender: TObject);
    procedure ButtonMarkPrintedClick(Sender: TObject);
    procedure ButtonReprintClick(Sender: TObject);
    procedure CheckAutoPrintClick(Sender: TObject);
    procedure ComboCashPrinterChange(Sender: TObject);
    procedure TimerQueueTimer(Sender: TObject);
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FSectors, FLinks: TGridCrudController;
    FLookups: TLookups;
    FNames: TDictionary<string, string>;
    FQueueRunner, FActionRunner, FLookupRunner: TApiRunner;
    FLoadingPrefs: Boolean;
    function EstablishmentPath(const AResource: string): string;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure LoadQueue;
    procedure ShowJob(const AJob: TJSONObject);
    procedure UpdateQueueButtons;
    // Envia o trabalho à impressora; True se imprimiu, False (com o motivo) se falhou ou não há
    // impressora (só prévia).
    function PrintJob(const AJob: TJSONObject; out AError: string): Boolean;
    procedure Report(const AJobId, AStatus, AError, ADone: string);
    procedure AutoPrint;
    procedure LoadPreferences;
    procedure SavePreferences;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // F5 (atalho do caixa): imprime o trabalho selecionado.
    procedure PrintSelected;
  end;

implementation

{$R *.dfm}

uses
  System.IOUtils, RhemAliceFood.Desktop.EscPos, RhemAliceFood.Desktop.Theme;

const
  NoPrinter = '(somente prévia)';
  StatusFilters: array[0..2] of string = ('open', 'printed', '');

function KindLabel(const AKind: string): string;
begin
  if AKind = 'production' then Result := 'Produção'
  else if AKind = 'bill' then Result := 'Pré-conta'
  else if AKind = 'receipt' then Result := 'Comprovante'
  else Result := AKind;
end;

function StatusLabel(const AStatus: string): string;
begin
  if AStatus = 'pending' then Result := 'Pendente'
  else if AStatus = 'printed' then Result := 'Impresso'
  else if AStatus = 'failed' then Result := 'Falhou'
  else Result := AStatus;
end;

function PreferenceFile: string;
begin
  Result := TPath.Combine(ExtractFilePath(TThemeManager.DefaultPreferenceFile), 'printing.txt');
end;

function NewController(AOwner: TComponent; AGrid: TRhemDataGrid; AEditor: TRhemCard; ASave, ACancel: TRhemButton;
  const ANewTitle, AEditTitle: string): TGridCrudController;
begin
  Result := TGridCrudController.Create(AOwner);
  Result.Grid := AGrid; Result.Editor := AEditor; Result.EditorCard := AEditor;
  Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.NewTitle := ANewTitle; Result.EditTitle := AEditTitle;
end;

constructor TPrintingFrame.Create(AOwner: TComponent);
var Name: string;
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FNames := TDictionary<string, string>.Create;
  FQueueRunner := TApiRunner.Create(Self);
  FActionRunner := TApiRunner.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: fila de impressão (sem cadastro).
  FScreen.AddView(0, procedure begin LoadQueue; end);

  // Aba 1: setores de produção.
  FSectors := NewController(Self, GridSector, SectorEditor, ButtonSectorSave, ButtonSectorCancel,
    'Novo setor', 'Dados do setor');
  FSectors.OnPath := function: string begin Result := EstablishmentPath('production-sectors'); end;
  FSectors.OnClear := procedure
    begin
      EditSectorName.Clear; ComboSectorPrinter.Text := ''; EditSectorHost.Clear; EditSectorPort.Clear;
      ComboSectorColumns.Text := '48'; CheckSectorActive.Checked := True;
      FieldSectorName.ErrorText := ''; FieldSectorPort.ErrorText := ''; FieldSectorColumns.ErrorText := '';
    end;
  FSectors.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditSectorName.Text := JsonText(ARow, 'name');
      ComboSectorPrinter.Text := JsonText(ARow, 'printer_name');
      EditSectorHost.Text := JsonText(ARow, 'printer_host');
      if JsonInt(ARow, 'printer_port') > 0 then EditSectorPort.Text := IntToStr(JsonInt(ARow, 'printer_port'))
      else EditSectorPort.Clear;
      ComboSectorColumns.Text := IntToStr(JsonInt(ARow, 'paper_columns'));
      CheckSectorActive.Checked := JsonBool(ARow, 'active');
      FieldSectorName.ErrorText := ''; FieldSectorPort.ErrorText := ''; FieldSectorColumns.ErrorText := '';
    end;
  FSectors.OnBuild := function: TJSONObject
    var Port, Columns: Integer;
    begin
      FieldSectorName.ErrorText := ''; FieldSectorPort.ErrorText := ''; FieldSectorColumns.ErrorText := '';
      if Trim(EditSectorName.Text) = '' then FieldSectorName.ErrorText := 'Informe o nome do setor.';
      Port := 0;
      if (Trim(EditSectorPort.Text) <> '') and
        (not TryStrToInt(Trim(EditSectorPort.Text), Port) or (Port < 1) or (Port > 65535)) then
        FieldSectorPort.ErrorText := 'Porta de 1 a 65535 (normalmente 9100).';
      if (Trim(EditSectorHost.Text) <> '') and (Port = 0) and (FieldSectorPort.ErrorText = '') then
        FieldSectorPort.ErrorText := 'Informe a porta da impressora de rede.';
      if not TryStrToInt(Trim(ComboSectorColumns.Text), Columns) or (Columns < 32) or (Columns > 64) then
        FieldSectorColumns.ErrorText := 'De 32 a 64 colunas (58 mm = 32, 80 mm = 48).';
      if (FieldSectorName.ErrorText <> '') or (FieldSectorPort.ErrorText <> '') or
        (FieldSectorColumns.ErrorText <> '') then
        raise EInputError.Create('Revise os campos do setor.');
      Result := TJSONObject.Create
        .AddPair('name', Trim(EditSectorName.Text))
        .AddPair('printer_port', TJSONNumber.Create(Port))
        .AddPair('paper_columns', TJSONNumber.Create(Columns))
        .AddPair('active', TJSONBool.Create(CheckSectorActive.Checked or FSectors.IsNew));
      if Trim(ComboSectorPrinter.Text) <> '' then Result.AddPair('printer_name', Trim(ComboSectorPrinter.Text))
      else Result.AddPair('printer_name', TJSONNull.Create);
      if Trim(EditSectorHost.Text) <> '' then Result.AddPair('printer_host', Trim(EditSectorHost.Text))
      else Result.AddPair('printer_host', TJSONNull.Create);
    end;
  FSectors.OnSaved := procedure begin LoadLookups; end;
  FScreen.Add(1, FSectors, 'Novo setor', EditSectorName);

  // Aba 2: categoria -> setor.
  FLinks := NewController(Self, GridLink, LinkEditor, ButtonLinkSave, ButtonLinkCancel,
    'Nova categoria no setor', 'Destino da categoria');
  FLinks.OnPath := function: string begin Result := EstablishmentPath('sector-categories'); end;
  FLinks.OnClear := procedure
    begin
      ComboLinkCategory.ItemIndex := -1; ComboLinkSector.ItemIndex := -1; CheckLinkActive.Checked := True;
      FieldLinkCategory.ErrorText := ''; FieldLinkSector.ErrorText := '';
    end;
  FLinks.OnLoad := procedure(ARow: TJSONObject)
    begin
      FLookups.Select(ComboLinkCategory, JsonText(ARow, 'category_id'));
      FLookups.Select(ComboLinkSector, JsonText(ARow, 'production_sector_id'));
      CheckLinkActive.Checked := JsonBool(ARow, 'active');
      FieldLinkCategory.ErrorText := ''; FieldLinkSector.ErrorText := '';
    end;
  FLinks.OnBuild := function: TJSONObject
    begin
      FieldLinkCategory.ErrorText := ''; FieldLinkSector.ErrorText := '';
      if FLookups.SelectedId(ComboLinkCategory) = '' then FieldLinkCategory.ErrorText := 'Selecione a categoria.';
      if FLookups.SelectedId(ComboLinkSector) = '' then FieldLinkSector.ErrorText := 'Selecione o setor.';
      if (FieldLinkCategory.ErrorText <> '') or (FieldLinkSector.ErrorText <> '') then
        raise EInputError.Create('Selecione a categoria e o setor.');
      Result := TJSONObject.Create
        .AddPair('category_id', FLookups.SelectedId(ComboLinkCategory))
        .AddPair('production_sector_id', FLookups.SelectedId(ComboLinkSector))
        .AddPair('active', TJSONBool.Create(CheckLinkActive.Checked or FLinks.IsNew));
    end;
  FScreen.Add(2, FLinks, 'Nova categoria no setor', ComboLinkCategory);

  ComboCashPrinter.Items.Clear;
  ComboCashPrinter.Items.Add(NoPrinter);
  ComboSectorPrinter.Items.Clear;
  for Name in TEscPos.InstalledPrinters do
  begin
    ComboCashPrinter.Items.Add(Name);
    ComboSectorPrinter.Items.Add(Name);
  end;
  LoadPreferences;
  ShowJob(nil);
end;

destructor TPrintingFrame.Destroy;
begin
  TimerQueue.Enabled := False;
  FNames.Free;
  inherited;
end;

procedure TPrintingFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FSectors.Session := ASession;
  FLinks.Session := ASession;
end;

procedure TPrintingFrame.SessionChanged;
begin
  GridJobs.ClearRows;
  ShowJob(nil);
  LoadLookups;
end;

function TPrintingFrame.EstablishmentPath(const AResource: string): string;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') then Exit('');
  Result := '/v1/establishments/' + FSession.EstablishmentId + '/' + AResource;
end;

procedure TPrintingFrame.ShowStatus(AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TPrintingFrame.LoadLookups;
var Token, Categories, Sectors: string; Client: TApiClient;
begin
  Sectors := EstablishmentPath('production-sectors?page_size=100');
  if (Sectors = '') or (FSession.CompanyId = '') then
  begin
    FScreen.ClearAll;
    GridJobs.ClearRows;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre no sistema para consultar a impressão.')
    else ShowStatus('Selecione o estabelecimento no cabeçalho.');
    Exit;
  end;
  Categories := '/v1/companies/' + FSession.CompanyId + '/categories?page_size=100';
  Token := FSession.Token; Client := FSession.Client;
  FLookupRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('categories', Client.Get(Token, Categories));
        Data.AddPair('sectors', Client.Get(Token, Sectors));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONObject; Item: TJSONValue;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := TJSONObject(AResult);
      FLookups.Fill(ComboLinkCategory, (Data.GetValue('categories') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FLookups.Fill(ComboLinkSector, (Data.GetValue('sectors') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FNames.Clear;
      for Item in (Data.GetValue('categories') as TJSONObject).GetValue('data') as TJSONArray do
        FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
      for Item in (Data.GetValue('sectors') as TJSONObject).GetValue('data') as TJSONArray do
        FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
      FScreen.TabChanged;
    end);
end;

{ ---------- fila ---------- }

procedure TPrintingFrame.LoadQueue;
var Token, Path, Selected: string; Client: TApiClient;
begin
  Path := EstablishmentPath('print-jobs');
  if (Path = '') or FQueueRunner.Busy then Exit;
  Path := Path + '?limit=100';
  if StatusFilters[StatusQueue.TabIndex] <> '' then
    Path := Path + '&status=' + StatusFilters[StatusQueue.TabIndex];
  Selected := '';
  if GridJobs.FocusedRow <> nil then Selected := JsonText(GridJobs.FocusedRow, 'id');
  Token := FSession.Token; Client := FSession.Client;
  FQueueRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Rows: TJSONArray; Item: TJSONValue; Row: TJSONObject; Sector: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Rows := (AResult as TJSONObject).GetValue('data') as TJSONArray;
      // Colunas calculadas para a grade (rótulos em português).
      for Item in Rows do
      begin
        Row := Item as TJSONObject;
        Row.AddPair('kind_label', KindLabel(JsonText(Row, 'kind')));
        Row.AddPair('status_label', StatusLabel(JsonText(Row, 'status')));
        Sector := JsonText(Row, 'sector_name');
        if Sector = '' then Sector := 'Caixa';
        if JsonBool(Row, 'reprint') then Sector := Sector + ' (reimpressão)';
        Row.AddPair('sector_label', Sector);
      end;
      GridJobs.SetRows(Rows);
      if Selected <> '' then GridJobs.SelectById(Selected);
      ShowJob(GridJobs.FocusedRow);
      ShowStatus(Format('%d trabalho(s) na lista.', [Rows.Count]));
      if CheckAutoPrint.Checked then AutoPrint;
    end);
end;

procedure TPrintingFrame.ShowJob(const AJob: TJSONObject);
begin
  if AJob = nil then
  begin
    PreviewCard.Title := 'Prévia';
    PreviewCard.Description := 'Selecione um trabalho na lista.';
    MemoPreview.Lines.Text := '';
  end
  else
  begin
    PreviewCard.Title := Format('Pedido %d · %s', [JsonInt(AJob, 'order_number'), KindLabel(JsonText(AJob, 'kind'))]);
    if JsonText(AJob, 'printer_name') <> '' then
      PreviewCard.Description := 'Impressora: ' + JsonText(AJob, 'printer_name')
    else if JsonText(AJob, 'printer_host') <> '' then
      PreviewCard.Description := Format('Impressora de rede: %s:%d', [JsonText(AJob, 'printer_host'),
        JsonInt(AJob, 'printer_port')])
    else if JsonText(AJob, 'production_sector_id') = '' then
      PreviewCard.Description := 'Impressora do caixa: ' + ComboCashPrinter.Text
    else
      PreviewCard.Description := 'Setor sem impressora: só prévia.';
    if JsonText(AJob, 'last_error') <> '' then
      PreviewCard.Description := PreviewCard.Description + ' · Última falha: ' + JsonText(AJob, 'last_error');
    MemoPreview.Lines.Text := JsonText(AJob, 'content');
  end;
  UpdateQueueButtons;
end;

procedure TPrintingFrame.UpdateQueueButtons;
var Job: TJSONObject;
begin
  Job := GridJobs.FocusedRow;
  ButtonPrint.Enabled := Job <> nil;
  ButtonMarkPrinted.Enabled := (Job <> nil) and (JsonText(Job, 'status') <> 'printed');
  ButtonReprint.Enabled := Job <> nil;
end;

function TPrintingFrame.PrintJob(const AJob: TJSONObject; out AError: string): Boolean;
var Data: TBytes;
begin
  AError := '';
  try
    Data := TEscPos.Encode(JsonText(AJob, 'content'));
    if JsonText(AJob, 'printer_name') <> '' then
      TEscPos.SendToPrinter(JsonText(AJob, 'printer_name'), Data)
    else if JsonText(AJob, 'printer_host') <> '' then
      TEscPos.SendToNetwork(JsonText(AJob, 'printer_host'), JsonInt(AJob, 'printer_port'), Data)
    else if (JsonText(AJob, 'production_sector_id') = '') and (ComboCashPrinter.ItemIndex > 0) then
      TEscPos.SendToPrinter(ComboCashPrinter.Text, Data)
    else
    begin
      AError := 'Sem impressora configurada: confira a prévia e marque como impresso.';
      Exit(False);
    end;
    Result := True;
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

procedure TPrintingFrame.Report(const AJobId, AStatus, AError, ADone: string);
var Token, Path, Json: string; Client: TApiClient; Body: TJSONObject;
begin
  Path := EstablishmentPath('print-jobs/' + AJobId + '/result');
  if Path = '' then Exit;
  Body := TJSONObject.Create;
  try
    Body.AddPair('status', AStatus);
    if AError <> '' then Body.AddPair('error', Copy(AError, 1, 250));
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  Token := FSession.Token; Client := FSession.Client;
  FActionRunner.Run(
    function: TJSONValue begin Result := Client.PostAction(Token, Path, Json, 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus(AError) else ShowStatus(ADone);
      LoadQueue;
    end);
end;

procedure TPrintingFrame.PrintSelected;
var Job: TJSONObject; Error: string;
begin
  Job := GridJobs.FocusedRow;
  if (Job = nil) or FActionRunner.Busy then Exit;
  if PrintJob(Job, Error) then
    Report(JsonText(Job, 'id'), 'printed', '', 'Impresso.')
  else if Error.StartsWith('Sem impressora') then
    ShowStatus(Error)
  else
    Report(JsonText(Job, 'id'), 'failed', Error, 'Falha na impressão: ' + Error);
end;

procedure TPrintingFrame.AutoPrint;
var Row, Job: TJSONObject; Error: string;
begin
  // Um trabalho por vez: o resultado recarrega a fila, que imprime o próximo.
  if FActionRunner.Busy then Exit;
  Job := nil;
  for Row in GridJobs.Model.Rows do
    if JsonText(Row, 'status') = 'pending' then
    begin
      Job := Row;
      Break;
    end;
  if Job = nil then Exit;
  if PrintJob(Job, Error) then
    Report(JsonText(Job, 'id'), 'printed', '', Format('Pedido %d impresso.', [JsonInt(Job, 'order_number')]))
  else if not Error.StartsWith('Sem impressora') then
    Report(JsonText(Job, 'id'), 'failed', Error, 'Falha na impressão: ' + Error);
end;

procedure TPrintingFrame.GridJobsSelectionChanged(Sender: TObject);
begin
  ShowJob(GridJobs.FocusedRow);
end;

procedure TPrintingFrame.StatusQueueChange(Sender: TObject);
begin
  LoadQueue;
end;

procedure TPrintingFrame.ButtonQueueRefreshClick(Sender: TObject);
begin
  LoadQueue;
end;

procedure TPrintingFrame.ButtonPrintClick(Sender: TObject);
begin
  PrintSelected;
end;

procedure TPrintingFrame.ButtonMarkPrintedClick(Sender: TObject);
begin
  if GridJobs.FocusedRow <> nil then
    Report(JsonText(GridJobs.FocusedRow, 'id'), 'printed', '', 'Marcado como impresso.');
end;

procedure TPrintingFrame.ButtonReprintClick(Sender: TObject);
var Token, Path: string; Client: TApiClient;
begin
  if GridJobs.FocusedRow = nil then Exit;
  Path := EstablishmentPath('print-jobs/' + JsonText(GridJobs.FocusedRow, 'id') + '/reprint');
  if (Path = '') or FActionRunner.Busy then Exit;
  Token := FSession.Token; Client := FSession.Client;
  FActionRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Path, '{}'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus(AError) else ShowStatus('Reimpressão na fila.');
      StatusQueue.TabIndex := 0;
      LoadQueue;
    end);
end;

procedure TPrintingFrame.CheckAutoPrintClick(Sender: TObject);
begin
  TimerQueue.Enabled := CheckAutoPrint.Checked;
  SavePreferences;
  if CheckAutoPrint.Checked then LoadQueue;
end;

procedure TPrintingFrame.ComboCashPrinterChange(Sender: TObject);
begin
  SavePreferences;
  ShowJob(GridJobs.FocusedRow);
end;

procedure TPrintingFrame.TimerQueueTimer(Sender: TObject);
begin
  if CheckAutoPrint.Checked and (StatusQueue.TabIndex = 0) and (EstablishmentPath('x') <> '') then
    LoadQueue;
end;

procedure TPrintingFrame.LoadPreferences;
var Lines: TArray<string>; Index: Integer;
begin
  FLoadingPrefs := True;
  try
    ComboCashPrinter.ItemIndex := 0;
    CheckAutoPrint.Checked := False;
    try
      if TFile.Exists(PreferenceFile) then
      begin
        Lines := TFile.ReadAllLines(PreferenceFile, TEncoding.UTF8);
        if Length(Lines) > 0 then
        begin
          Index := ComboCashPrinter.Items.IndexOf(Lines[0]);
          if Index >= 0 then ComboCashPrinter.ItemIndex := Index;
        end;
        CheckAutoPrint.Checked := (Length(Lines) > 1) and (Lines[1] = '1');
      end;
    except
      // Preferência local ilegível: fica o padrão (só prévia, sem impressão automática).
    end;
    TimerQueue.Enabled := CheckAutoPrint.Checked;
  finally
    FLoadingPrefs := False;
  end;
end;

procedure TPrintingFrame.SavePreferences;
var Auto: string;
begin
  if FLoadingPrefs then Exit;
  if CheckAutoPrint.Checked then Auto := '1' else Auto := '0';
  try
    TDirectory.CreateDirectory(ExtractFilePath(PreferenceFile));
    TFile.WriteAllLines(PreferenceFile, [ComboCashPrinter.Text, Auto], TEncoding.UTF8);
  except
    on E: Exception do ShowStatus('Preferência de impressão não salva: ' + E.Message);
  end;
end;

{ ---------- cadastros ---------- }

procedure TPrintingFrame.TabsMainChange(Sender: TObject);
begin
  FScreen.TabChanged;
end;

procedure TPrintingFrame.ButtonHeaderNewClick(Sender: TObject);
begin
  FScreen.NewRecord;
end;

procedure TPrintingFrame.ButtonSaveClick(Sender: TObject);
begin
  FScreen.Save(Sender);
end;

procedure TPrintingFrame.ButtonCancelClick(Sender: TObject);
begin
  FScreen.Cancel(Sender);
end;

procedure TPrintingFrame.ButtonRefreshClick(Sender: TObject);
begin
  LoadLookups;
end;

procedure TPrintingFrame.MenuEditClick(Sender: TObject);
begin
  FScreen.Edit(Sender);
end;

procedure TPrintingFrame.MenuDeactivateClick(Sender: TObject);
begin
  FScreen.Deactivate(Sender);
end;

procedure TPrintingFrame.MenuActivateClick(Sender: TObject);
begin
  FScreen.Activate(Sender);
end;

procedure TPrintingFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  FScreen.Edit(Sender);
end;

procedure TPrintingFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var AText: string);
begin
  if (AColumn.FieldName = 'category_id') or (AColumn.FieldName = 'production_sector_id') then
    if not FNames.TryGetValue(JsonText(ARow, AColumn.FieldName), AText) then AText := '';
  if AColumn.FieldName = 'printer_label' then
  begin
    if JsonText(ARow, 'printer_name') <> '' then AText := JsonText(ARow, 'printer_name')
    else if JsonText(ARow, 'printer_host') <> '' then
      AText := JsonText(ARow, 'printer_host') + ':' + IntToStr(JsonInt(ARow, 'printer_port'))
    else AText := 'Só prévia';
  end;
end;

end.
