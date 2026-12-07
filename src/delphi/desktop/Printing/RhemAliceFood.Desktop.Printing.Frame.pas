unit RhemAliceFood.Desktop.Printing.Frame;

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
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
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
    SectorLimitsRow: TRhemCard;
    FieldSectorAttention: TRhemFormField;
    EditSectorAttention: TEdit;
    FieldSectorCritical: TRhemFormField;
    EditSectorCritical: TEdit;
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
    // NFC-e (Fase 8)
    CardNfce: TCard;
    NfceBody: TRhemCard;
    NfceDetail: TRhemCard;
    LabelNfceInfo: TLabel;
    NfceActions: TRhemCard;
    NfceActionsTop: TRhemCard;
    ButtonNfceRetransmit: TRhemButton;
    ButtonNfceConsult: TRhemButton;
    NfceActionsBottom: TRhemCard;
    ButtonNfceCancel: TRhemButton;
    ButtonNfcePrint: TRhemButton;
    NfceList: TRhemCard;
    NfceToolbar: TRhemCard;
    StatusNfce: TRhemTabBar;
    CheckNfceAuto: TCheckBox;
    ButtonNfceRefresh: TRhemButton;
    ButtonNfceInvalidate: TRhemButton;
    ButtonNfcePending: TRhemButton;
    GridNfce: TRhemDataGrid;
    TimerNfce: TTimer;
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
    procedure StatusNfceChange(Sender: TObject);
    procedure CheckNfceAutoClick(Sender: TObject);
    procedure ButtonNfceRefreshClick(Sender: TObject);
    procedure ButtonNfceInvalidateClick(Sender: TObject);
    procedure ButtonNfcePendingClick(Sender: TObject);
    procedure ButtonNfceRetransmitClick(Sender: TObject);
    procedure ButtonNfceConsultClick(Sender: TObject);
    procedure ButtonNfceCancelClick(Sender: TObject);
    procedure ButtonNfcePrintClick(Sender: TObject);
    procedure GridNfceSelectionChanged(Sender: TObject);
    procedure TimerNfceTimer(Sender: TObject);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FSectors, FLinks: TGridCrudController;
    FLookups: TLookups;
    FNames: TDictionary<string, string>;
    FQueueRunner, FActionRunner, FLookupRunner: TApiRunner;
    FLoadingPrefs: Boolean;
    FNfceRunner: TApiRunner;
    procedure LoadNfce;
    procedure ShowNfce(const ADocument: TJSONObject);
    // POST numa ação da NFC-e (ABody vazio = sem corpo); recarrega a lista no fim.
    procedure NfceAction(const APath, ABody, ADone: string; const ACreated: Boolean = False);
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
    // Fase 8: DANFE NFC-e pelo ACBr + Fortes a partir do XML da nota (busca XML e logotipo na API).
    procedure PrintFiscal(const AJob: TJSONObject);
    function CashPrinter: string;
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
  System.IOUtils, System.NetEncoding, Vcl.Dialogs, RhemAliceFood.UI.Dialog, RhemAliceFood.Desktop.Printing.EscPos, RhemAliceFood.Desktop.Core.Theme,
  RhemAliceFood.Desktop.Fiscal.Danfe;

const
  NoPrinter = '(somente prévia)';
  StatusFilters: array[0..2] of string = ('open', 'printed', '');

function KindLabel(const AKind: string): string;
begin
  if AKind = 'production' then Result := 'Produção'
  else if AKind = 'bill' then Result := 'Pré-conta'
  else if AKind = 'receipt' then Result := 'Comprovante'
  else if AKind = 'fiscal' then Result := 'NFC-e (DANFE)'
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
  FNfceRunner := TApiRunner.Create(Self);
  FActionRunner := TApiRunner.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: fila de impressão (sem cadastro).
  FScreen.AddView(0, procedure begin LoadQueue; end);

  // Aba 1: setores de produção.
  FSectors := NewController(Self, GridSector, SectorEditor, ButtonSectorSave, ButtonSectorCancel,
    'Novo setor', 'Dados do setor');
  FSectors.OnEditorState := function: string begin Result := CaptureEditorState([CheckSectorActive, ComboSectorColumns, ComboSectorPrinter, EditSectorAttention, EditSectorCritical, EditSectorHost, EditSectorName, EditSectorPort]); end;
  FSectors.OnPath := function: string begin Result := EstablishmentPath('production-sectors'); end;
  FSectors.OnClear := procedure
    begin
      EditSectorName.Clear; ComboSectorPrinter.Text := ''; EditSectorHost.Clear; EditSectorPort.Clear;
      ComboSectorColumns.Text := '48'; EditSectorAttention.Text := '15'; EditSectorCritical.Text := '25';
      CheckSectorActive.Checked := True;
      FieldSectorName.ErrorText := ''; FieldSectorPort.ErrorText := ''; FieldSectorColumns.ErrorText := '';
      FieldSectorAttention.ErrorText := ''; FieldSectorCritical.ErrorText := '';
    end;
  FSectors.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditSectorName.Text := JsonText(ARow, 'name');
      ComboSectorPrinter.Text := JsonText(ARow, 'printer_name');
      EditSectorHost.Text := JsonText(ARow, 'printer_host');
      if JsonInt(ARow, 'printer_port') > 0 then EditSectorPort.Text := IntToStr(JsonInt(ARow, 'printer_port'))
      else EditSectorPort.Clear;
      ComboSectorColumns.Text := IntToStr(JsonInt(ARow, 'paper_columns'));
      EditSectorAttention.Text := IntToStr(JsonInt(ARow, 'attention_minutes', 15));
      EditSectorCritical.Text := IntToStr(JsonInt(ARow, 'critical_minutes', 25));
      CheckSectorActive.Checked := JsonBool(ARow, 'active');
      FieldSectorName.ErrorText := ''; FieldSectorPort.ErrorText := ''; FieldSectorColumns.ErrorText := '';
      FieldSectorAttention.ErrorText := ''; FieldSectorCritical.ErrorText := '';
    end;
  FSectors.OnBuild := function: TJSONObject
    var Port, Columns, Attention, Critical: Integer;
    begin
      FieldSectorName.ErrorText := ''; FieldSectorPort.ErrorText := ''; FieldSectorColumns.ErrorText := '';
      FieldSectorAttention.ErrorText := ''; FieldSectorCritical.ErrorText := '';
      Attention := 0; Critical := 0;
      if Trim(EditSectorName.Text) = '' then FieldSectorName.ErrorText := 'Informe o nome do setor.';
      Port := 0;
      if (Trim(EditSectorPort.Text) <> '') and
        (not TryStrToInt(Trim(EditSectorPort.Text), Port) or (Port < 1) or (Port > 65535)) then
        FieldSectorPort.ErrorText := 'Porta de 1 a 65535 (normalmente 9100).';
      if (Trim(EditSectorHost.Text) <> '') and (Port = 0) and (FieldSectorPort.ErrorText = '') then
        FieldSectorPort.ErrorText := 'Informe a porta da impressora de rede.';
      if not TryStrToInt(Trim(ComboSectorColumns.Text), Columns) or (Columns < 32) or (Columns > 64) then
        FieldSectorColumns.ErrorText := 'De 32 a 64 colunas (58 mm = 32, 80 mm = 48).';
      if not TryStrToInt(Trim(EditSectorAttention.Text), Attention) or (Attention < 1) or (Attention > 1440) then
        FieldSectorAttention.ErrorText := 'Aten' + #231 + #227 + 'o de 1 a 1440 minutos.';
      if not TryStrToInt(Trim(EditSectorCritical.Text), Critical) or (Critical < 1) or (Critical > 1440) then
        FieldSectorCritical.ErrorText := 'Cr' + #237 + 'tico de 1 a 1440 minutos.'
      else if (Attention >= 1) and (Attention <= 1440) and (Critical <= Attention) then
        FieldSectorCritical.ErrorText := 'O cr' + #237 + 'tico deve ser maior que a aten' + #231 + #227 + 'o.';
      if (FieldSectorName.ErrorText <> '') or (FieldSectorPort.ErrorText <> '') or
        (FieldSectorColumns.ErrorText <> '') or (FieldSectorAttention.ErrorText <> '') or
        (FieldSectorCritical.ErrorText <> '') then
        raise EInputError.Create('Revise os campos do setor.');
      Result := TJSONObject.Create
        .AddPair('name', Trim(EditSectorName.Text))
        .AddPair('printer_port', TJSONNumber.Create(Port))
        .AddPair('paper_columns', TJSONNumber.Create(Columns))
        .AddPair('attention_minutes', TJSONNumber.Create(Attention))
        .AddPair('critical_minutes', TJSONNumber.Create(Critical))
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
  FLinks.OnEditorState := function: string begin Result := (CaptureEditorState([CheckLinkActive]) + #0 + FLookups.SelectedId(ComboLinkCategory) + #0 + FLookups.SelectedId(ComboLinkSector)); end;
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

  // Aba 3: NFC-e da filial (sem cadastro).
  FScreen.AddView(3, procedure begin LoadNfce; end);
  ShowNfce(nil);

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
  TimerNfce.Enabled := False;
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

function TPrintingFrame.CashPrinter: string;
begin
  if ComboCashPrinter.ItemIndex > 0 then Result := ComboCashPrinter.Text else Result := '';
end;

procedure TPrintingFrame.PrintFiscal(const AJob: TJSONObject);
var
  Token, XmlPath, LogoPath, JobId, Printer: string;
  Client: TApiClient;
begin
  if FActionRunner.Busy then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  JobId := JsonText(AJob, 'id');
  XmlPath := EstablishmentPath('fiscal/documents/' + JsonText(AJob, 'fiscal_document_id') + '/xml');
  LogoPath := EstablishmentPath('fiscal/logo');
  // A nota sai na impressora do setor (se houver) ou na do caixa; sem nenhuma, prévia do Fortes.
  Printer := JsonText(AJob, 'printer_name');
  if Printer = '' then Printer := CashPrinter;
  ShowStatus('Preparando o DANFE...');
  FActionRunner.Run(
    function: TJSONValue
    var Data: TJSONObject; Logo: TBytes;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('xml', TEncoding.UTF8.GetString(Client.GetBytes(Token, XmlPath)));
        // Sem logotipo cadastrado (404): o DANFE sai sem ele.
        if Client.TryGetBytes(Token, LogoPath, Logo) then
          Data.AddPair('logo', TNetEncoding.Base64.EncodeBytesToString(Logo));
      except
        Data.Free;
        raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONObject; Logo: TBytes; MediaType: string;
    begin
      if AError <> '' then
      begin
        Report(JobId, 'failed', AError, 'DANFE não impresso: ' + AError);
        Exit;
      end;
      Data := AResult as TJSONObject;
      Logo := nil;
      MediaType := '';
      if JsonText(Data, 'logo') <> '' then
      begin
        Logo := TNetEncoding.Base64.DecodeStringToBytes(JsonText(Data, 'logo'));
        if (Length(Logo) > 1) and (Logo[0] = $89) then MediaType := 'image/png'
        else if (Length(Logo) > 1) and (Logo[0] = $FF) then MediaType := 'image/jpeg'
        else MediaType := 'image/bmp';
      end;
      try
        TDanfePrinter.Print(JsonText(Data, 'xml'), Logo, MediaType, Printer);
      except
        on E: Exception do
        begin
          Report(JobId, 'failed', E.Message, 'Falha no DANFE: ' + E.Message);
          Exit;
        end;
      end;
      if Printer = '' then
        ShowStatus('DANFE aberto na prévia. Imprima por lá e marque como impresso.')
      else
        Report(JobId, 'printed', '', 'DANFE impresso.');
    end);
end;

procedure TPrintingFrame.PrintSelected;
var Job: TJSONObject; Error: string;
begin
  Job := GridJobs.FocusedRow;
  if (Job = nil) or FActionRunner.Busy then Exit;
  if (JsonText(Job, 'kind') = 'fiscal') and (JsonText(Job, 'fiscal_document_id') <> '') then
  begin
    PrintFiscal(Job);
    Exit;
  end;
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
  if (JsonText(Job, 'kind') = 'fiscal') and (JsonText(Job, 'fiscal_document_id') <> '') then
  begin
    // Automático só com impressora: a prévia do Fortes pararia a fila esperando o operador.
    if (JsonText(Job, 'printer_name') <> '') or (CashPrinter <> '') then PrintFiscal(Job);
    Exit;
  end;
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

{ ---------- NFC-e ---------- }

const
  NfceFilters: array[0..4] of string = ('open', 'rejected', 'authorized', 'cancelled', '');

function NfceStatusLabel(const ADocument: TJSONObject): string;
var Status: string;
begin
  Status := JsonText(ADocument, 'status');
  if Status = 'pending' then Result := 'Pendente'
  else if Status = 'contingency' then Result := 'Contingência (enviar)'
  else if Status = 'authorized' then Result := 'Autorizada'
  else if Status = 'rejected' then Result := 'Rejeitada'
  else if Status = 'denied' then Result := 'Denegada'
  else if Status = 'cancelled' then Result := 'Cancelada'
  else Result := Status;
  if (Status = 'authorized') and (JsonText(ADocument, 'emission_type') = 'offline_contingency') then
    Result := 'Autorizada (contingência)';
end;

procedure TPrintingFrame.LoadNfce;
var Token, Path, Selected: string; Client: TApiClient;
begin
  Path := EstablishmentPath('fiscal/documents');
  if (Path = '') or FNfceRunner.Busy then Exit;
  Path := Path + '?limit=100';
  if NfceFilters[StatusNfce.TabIndex] <> '' then Path := Path + '&status=' + NfceFilters[StatusNfce.TabIndex];
  Selected := '';
  if GridNfce.FocusedRow <> nil then Selected := JsonText(GridNfce.FocusedRow, 'id');
  Token := FSession.Token; Client := FSession.Client;
  FNfceRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Rows: TJSONArray; Item: TJSONValue; Row: TJSONObject; Reason: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Rows := (AResult as TJSONObject).GetValue('data') as TJSONArray;
      for Item in Rows do
      begin
        Row := Item as TJSONObject;
        Row.AddPair('status_label', NfceStatusLabel(Row));
        Reason := JsonText(Row, 'status_reason');
        if JsonInt(Row, 'status_code') > 0 then Reason := IntToStr(JsonInt(Row, 'status_code')) + ' ' + Reason;
        Row.AddPair('reason_label', Reason);
      end;
      GridNfce.SetRows(Rows);
      if Selected <> '' then GridNfce.SelectById(Selected);
      ShowNfce(GridNfce.FocusedRow);
      ShowStatus(Format('%d NFC-e na lista.', [Rows.Count]));
    end);
end;

procedure TPrintingFrame.ShowNfce(const ADocument: TJSONObject);
var Status, Info: string;
begin
  if ADocument = nil then
  begin
    NfceDetail.Title := 'NFC-e';
    NfceDetail.Description := 'Selecione uma nota na lista.';
    LabelNfceInfo.Caption := '';
    ButtonNfceRetransmit.Enabled := False;
    ButtonNfceConsult.Enabled := False;
    ButtonNfceCancel.Enabled := False;
    ButtonNfcePrint.Enabled := False;
    Exit;
  end;
  Status := JsonText(ADocument, 'status');
  NfceDetail.Title := Format('NFC-e %d · série %d', [JsonInt(ADocument, 'number'), JsonInt(ADocument, 'series')]);
  NfceDetail.Description := NfceStatusLabel(ADocument) + ' · pedido ' + IntToStr(JsonInt(ADocument, 'order_number'));
  Info := 'Chave: ' + JsonText(ADocument, 'access_key') + sLineBreak +
    'Protocolo: ' + JsonText(ADocument, 'protocol') + sLineBreak +
    'Retorno: ' + JsonText(ADocument, 'reason_label') + sLineBreak +
    Format('Tentativas: %d', [JsonInt(ADocument, 'attempts')]);
  if JsonText(ADocument, 'environment') = 'homologation' then
    Info := Info + sLineBreak + 'Ambiente de homologação (sem valor fiscal).';
  if JsonText(ADocument, 'contingency_at') <> '' then
    Info := Info + sLineBreak + 'Emitida em contingência offline: transmitir em até 24 horas.';
  if JsonText(ADocument, 'cancel_protocol') <> '' then
    Info := Info + sLineBreak + 'Cancelamento: ' + JsonText(ADocument, 'cancel_protocol') + ' - ' +
      JsonText(ADocument, 'cancel_reason');
  LabelNfceInfo.Caption := Info;
  ButtonNfceRetransmit.Enabled := (Status = 'pending') or (Status = 'contingency') or (Status = 'rejected');
  ButtonNfceConsult.Enabled := JsonText(ADocument, 'access_key') <> '';
  ButtonNfceCancel.Enabled := Status = 'authorized';
  ButtonNfcePrint.Enabled := (Status = 'authorized') or (Status = 'contingency');
end;

procedure TPrintingFrame.NfceAction(const APath, ABody, ADone: string; const ACreated: Boolean);
var Token, Path, Body: string; Client: TApiClient;
begin
  Path := EstablishmentPath(APath);
  if (Path = '') or FNfceRunner.Busy then Exit;
  Token := FSession.Token; Client := FSession.Client;
  if ABody = '' then Body := '{}' else Body := ABody;
  ShowStatus('Comunicando com a SEFAZ...');
  FNfceRunner.Run(
    function: TJSONValue
    begin
      if ACreated then Result := Client.Post(Token, Path, Body)
      else Result := Client.PostAction(Token, Path, Body, 0);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus(AError) else ShowStatus(ADone);
      LoadNfce;
      LoadQueue;
    end);
end;

procedure TPrintingFrame.StatusNfceChange(Sender: TObject);
begin
  LoadNfce;
end;

procedure TPrintingFrame.ButtonNfceRefreshClick(Sender: TObject);
begin
  LoadNfce;
end;

procedure TPrintingFrame.GridNfceSelectionChanged(Sender: TObject);
begin
  ShowNfce(GridNfce.FocusedRow);
end;

procedure TPrintingFrame.ButtonNfceRetransmitClick(Sender: TObject);
begin
  if GridNfce.FocusedRow <> nil then
    NfceAction('fiscal/documents/' + JsonText(GridNfce.FocusedRow, 'id') + '/retransmit', '', 'NFC-e retransmitida.');
end;

procedure TPrintingFrame.ButtonNfceConsultClick(Sender: TObject);
begin
  if GridNfce.FocusedRow <> nil then
    NfceAction('fiscal/documents/' + JsonText(GridNfce.FocusedRow, 'id') + '/consult', '', 'Consulta feita.');
end;

procedure TPrintingFrame.ButtonNfcePrintClick(Sender: TObject);
begin
  if GridNfce.FocusedRow <> nil then
    NfceAction('fiscal/documents/' + JsonText(GridNfce.FocusedRow, 'id') + '/print', '',
      'DANFE na fila (aba Fila).', True);
end;

procedure TPrintingFrame.ButtonNfceCancelClick(Sender: TObject);
var Reason: string; Body: TJSONObject;
begin
  if GridNfce.FocusedRow = nil then Exit;
  Reason := '';
  if not TRhemDialog.AskText('Cancelar NFC-e', 'Justificativa (mínimo 15 caracteres):', '',
    Reason, False, 'Cancelar NFC-e', 'Justificativa') then Exit;
  Body := TJSONObject.Create.AddPair('reason', Trim(Reason));
  try
    NfceAction('fiscal/documents/' + JsonText(GridNfce.FocusedRow, 'id') + '/cancel', Body.ToJSON,
      'NFC-e cancelada.');
  finally
    Body.Free;
  end;
end;

procedure TPrintingFrame.ButtonNfcePendingClick(Sender: TObject);
begin
  NfceAction('fiscal/documents/retransmit-pending', '', 'Pendentes e contingências retransmitidas.');
end;

procedure TPrintingFrame.ButtonNfceInvalidateClick(Sender: TObject);
var
  Values, Defaults: TArray<string>;
  Series, First, Last: Integer;
  Body: TJSONObject;
begin
  Defaults := ['1', '', '', ''];
  if not TRhemDialog.AskFields('Inutilizar números da NFC-e',
    'Informe série, número inicial, número final e justificativa (mínimo 15 caracteres).',
    ['Série', 'Número inicial', 'Número final', 'Justificativa (mínimo 15 caracteres)'],
    Defaults, Values, 'Inutilizar') then Exit;
  if not TryStrToInt(Trim(Values[0]), Series) or not TryStrToInt(Trim(Values[1]), First) then
  begin
    ShowStatus('Informe série e número inicial.');
    Exit;
  end;
  if not TryStrToInt(Trim(Values[2]), Last) then Last := First;
  Body := TJSONObject.Create.AddPair('series', TJSONNumber.Create(Series))
    .AddPair('first_number', TJSONNumber.Create(First)).AddPair('last_number', TJSONNumber.Create(Last))
    .AddPair('reason', Trim(Values[3]));
  try
    NfceAction('fiscal/invalidations', Body.ToJSON, 'Inutilização enviada.', True);
  finally
    Body.Free;
  end;
end;

procedure TPrintingFrame.CheckNfceAutoClick(Sender: TObject);
begin
  TimerNfce.Enabled := CheckNfceAuto.Checked;
  if CheckNfceAuto.Checked then ButtonNfcePendingClick(nil);
end;

procedure TPrintingFrame.TimerNfceTimer(Sender: TObject);
begin
  if CheckNfceAuto.Checked and (EstablishmentPath('x') <> '') then ButtonNfcePendingClick(nil);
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

procedure TPrintingFrame.EditorChanged(Sender: TObject);
begin
  if FSectors <> nil then FSectors.UpdateActions;
  if FLinks <> nil then FLinks.UpdateActions;
end;


end.
