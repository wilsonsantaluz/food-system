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
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Printing.QueueController,
  RhemAliceFood.Desktop.Printing.NfceController, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    FLookupTasks: ITaskRunner;
    FQueue: TQueueController;
    FNfce: TNfceController;
    FLoadingPrefs: Boolean;
    procedure BindControllers;
    procedure ShowJobs(const ARows: TJSONArray);
    procedure ShowDocuments(const ARows: TJSONArray);
    procedure LoadNfce;
    procedure ShowNfce(const ADocument: TJSONObject);
    function EstablishmentPath(const AResource: string): string;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure LoadQueue;
    procedure ShowJob(const AJob: TJSONObject);
    procedure UpdateQueueButtons;
    function CashPrinter: string;
    procedure LoadPreferences;
    procedure SavePreferences;
    procedure ClearSectorErrors;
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
  RhemAliceFood.UI.Dialog, RhemAliceFood.Desktop.Printing.EscPos, RhemAliceFood.Desktop.Core.Fields,
  RhemAliceFood.Desktop.Printing.Gateway, RhemAliceFood.Desktop.Printing.Output,
  RhemAliceFood.Desktop.Printing.Preferences, RhemAliceFood.Desktop.Printing.Registry;

const
  NoPrinter = '(somente prévia)';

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
  FLookupTasks := NewTaskRunner;
  BindControllers;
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
      ClearSectorErrors;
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
      ClearSectorErrors;
    end;
  FSectors.OnBuild := function: TJSONObject
    var Form: TSectorForm;
    begin
      ClearSectorErrors;
      Form.Name := EditSectorName.Text;
      Form.Printer := ComboSectorPrinter.Text;
      Form.Host := EditSectorHost.Text;
      Form.Port := EditSectorPort.Text;
      Form.Columns := ComboSectorColumns.Text;
      Form.Attention := EditSectorAttention.Text;
      Form.Critical := EditSectorCritical.Text;
      Form.Active := CheckSectorActive.Checked or FSectors.IsNew;
      try
        Result := SectorBody(Form);
      except
        on E: EFieldError do
        begin
          FieldSectorName.ErrorText := E.HintFor('name');
          FieldSectorPort.ErrorText := E.HintFor('port');
          FieldSectorColumns.ErrorText := E.HintFor('columns');
          FieldSectorAttention.ErrorText := E.HintFor('attention');
          FieldSectorCritical.ErrorText := E.HintFor('critical');
          raise EInputError.Create(E.Message);
        end;
      end;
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
      try
        Result := SectorLinkBody(FLookups.SelectedId(ComboLinkCategory), FLookups.SelectedId(ComboLinkSector),
          CheckLinkActive.Checked or FLinks.IsNew);
      except
        on E: EFieldError do
        begin
          FieldLinkCategory.ErrorText := E.HintFor('category');
          FieldLinkSector.ErrorText := E.HintFor('sector');
          raise EInputError.Create(E.Message);
        end;
      end;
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
  // Os controllers esperam as chamadas em andamento antes de os controles sumirem.
  FLookupTasks := nil;
  FreeAndNil(FQueue);
  FreeAndNil(FNfce);
  FNames.Free;
  inherited;
end;

procedure TPrintingFrame.BindControllers;
var
  Gateway: TFunc<IPrintingGateway>;
begin
  Gateway := function: IPrintingGateway
    begin
      Result := NewPrintingGateway(FSession);
    end;
  FQueue := TQueueController.Create(NewTaskRunner, NewTaskRunner, Gateway, NewPrinterOutput);
  FQueue.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FQueue.OnJobs := procedure(ARows: TJSONArray) begin ShowJobs(ARows); end;
  FQueue.OnChanged := procedure begin LoadQueue; end;
  FQueue.OnReprinted := procedure begin StatusQueue.TabIndex := 0; LoadQueue; end;
  FNfce := TNfceController.Create(NewTaskRunner, Gateway);
  FNfce.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FNfce.OnDocuments := procedure(ARows: TJSONArray) begin ShowDocuments(ARows); end;
  FNfce.OnChanged := procedure begin LoadNfce; LoadQueue; end;
end;

procedure TPrintingFrame.ClearSectorErrors;
begin
  FieldSectorName.ErrorText := ''; FieldSectorPort.ErrorText := ''; FieldSectorColumns.ErrorText := '';
  FieldSectorAttention.ErrorText := ''; FieldSectorCritical.ErrorText := '';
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
var
  Gateway: IPrintingGateway;
  Data: TJSONObject;
begin
  Gateway := NewPrintingGateway(FSession);
  if (Gateway = nil) or (FSession.CompanyId = '') then
  begin
    FScreen.ClearAll;
    GridJobs.ClearRows;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre no sistema para consultar a impressão.')
    else ShowStatus('Selecione o estabelecimento no cabeçalho.');
    Exit;
  end;
  Data := nil;
  FLookupTasks.Run(
    procedure
    begin
      Data := Gateway.Lookups;
    end,
    procedure(AError: string)
    var
      Categories, Sectors: TJSONArray;
      Item: TJSONValue;
    begin
      try
        if AError <> '' then
        begin
          ShowStatus(AError);
          Exit;
        end;
        Categories := (Data.GetValue('categories') as TJSONObject).GetValue('data') as TJSONArray;
        Sectors := (Data.GetValue('sectors') as TJSONObject).GetValue('data') as TJSONArray;
        FLookups.Fill(ComboLinkCategory, Categories, ['name']);
        FLookups.Fill(ComboLinkSector, Sectors, ['name']);
        FNames.Clear;
        for Item in Categories do
          FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
        for Item in Sectors do
          FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
        FScreen.TabChanged;
      finally
        FreeAndNil(Data);
      end;
    end);
end;

{ ---------- fila ---------- }

procedure TPrintingFrame.LoadQueue;
begin
  FQueue.Load(StatusQueue.TabIndex);
end;

procedure TPrintingFrame.ShowJobs(const ARows: TJSONArray);
var
  Selected: string;
begin
  Selected := '';
  if GridJobs.FocusedRow <> nil then
    Selected := JsonText(GridJobs.FocusedRow, 'id');
  GridJobs.SetRows(ARows);
  if Selected <> '' then
    GridJobs.SelectById(Selected);
  ShowJob(GridJobs.FocusedRow);
  if CheckAutoPrint.Checked then
    FQueue.AutoPrint(GridJobs.Model.Rows.ToArray);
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
    PreviewCard.Title := JobTitle(AJob);
    PreviewCard.Description := JobDestination(AJob, ComboCashPrinter.Text);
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

function TPrintingFrame.CashPrinter: string;
begin
  if ComboCashPrinter.ItemIndex > 0 then Result := ComboCashPrinter.Text else Result := '';
end;

procedure TPrintingFrame.PrintSelected;
begin
  FQueue.Print(GridJobs.FocusedRow);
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
    FQueue.MarkPrinted(JsonText(GridJobs.FocusedRow, 'id'));
end;

procedure TPrintingFrame.ButtonReprintClick(Sender: TObject);
begin
  if GridJobs.FocusedRow <> nil then
    FQueue.Reprint(JsonText(GridJobs.FocusedRow, 'id'));
end;

procedure TPrintingFrame.CheckAutoPrintClick(Sender: TObject);
begin
  TimerQueue.Enabled := CheckAutoPrint.Checked;
  SavePreferences;
  if CheckAutoPrint.Checked then LoadQueue;
end;

procedure TPrintingFrame.ComboCashPrinterChange(Sender: TObject);
begin
  FQueue.CashPrinter := CashPrinter;
  SavePreferences;
  ShowJob(GridJobs.FocusedRow);
end;

procedure TPrintingFrame.TimerQueueTimer(Sender: TObject);
begin
  if CheckAutoPrint.Checked and (StatusQueue.TabIndex = 0) then
    LoadQueue;
end;

procedure TPrintingFrame.LoadPreferences;
var
  Preferences: TPrintingPreferences;
  Index: Integer;
begin
  FLoadingPrefs := True;
  try
    Preferences := LoadPrintingPreferences;
    Index := ComboCashPrinter.Items.IndexOf(Preferences.CashPrinter);
    if Index < 0 then Index := 0;
    ComboCashPrinter.ItemIndex := Index;
    CheckAutoPrint.Checked := Preferences.AutoPrint;
    TimerQueue.Enabled := CheckAutoPrint.Checked;
    FQueue.CashPrinter := CashPrinter;
  finally
    FLoadingPrefs := False;
  end;
end;

procedure TPrintingFrame.SavePreferences;
var
  Preferences: TPrintingPreferences;
begin
  if FLoadingPrefs then Exit;
  Preferences.CashPrinter := ComboCashPrinter.Text;
  Preferences.AutoPrint := CheckAutoPrint.Checked;
  try
    SavePrintingPreferences(Preferences);
  except
    on E: Exception do ShowStatus('Preferência de impressão não salva: ' + E.Message);
  end;
end;

{ ---------- NFC-e ---------- }

procedure TPrintingFrame.LoadNfce;
begin
  FNfce.Load(StatusNfce.TabIndex);
end;

procedure TPrintingFrame.ShowDocuments(const ARows: TJSONArray);
var
  Selected: string;
begin
  Selected := '';
  if GridNfce.FocusedRow <> nil then
    Selected := JsonText(GridNfce.FocusedRow, 'id');
  GridNfce.SetRows(ARows);
  if Selected <> '' then
    GridNfce.SelectById(Selected);
  ShowNfce(GridNfce.FocusedRow);
end;

procedure TPrintingFrame.ShowNfce(const ADocument: TJSONObject);
var
  Detail: TNfceDetail;
begin
  Detail := NfceDetailOf(ADocument);
  NfceDetail.Title := Detail.Title;
  NfceDetail.Description := Detail.Description;
  LabelNfceInfo.Caption := Detail.Info;
  ButtonNfceRetransmit.Enabled := Detail.CanRetransmit;
  ButtonNfceConsult.Enabled := Detail.CanConsult;
  ButtonNfceCancel.Enabled := Detail.CanCancel;
  ButtonNfcePrint.Enabled := Detail.CanPrint;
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
    FNfce.Retransmit(JsonText(GridNfce.FocusedRow, 'id'));
end;

procedure TPrintingFrame.ButtonNfceConsultClick(Sender: TObject);
begin
  if GridNfce.FocusedRow <> nil then
    FNfce.Consult(JsonText(GridNfce.FocusedRow, 'id'));
end;

procedure TPrintingFrame.ButtonNfcePrintClick(Sender: TObject);
begin
  if GridNfce.FocusedRow <> nil then
    FNfce.Print(JsonText(GridNfce.FocusedRow, 'id'));
end;

procedure TPrintingFrame.ButtonNfceCancelClick(Sender: TObject);
var
  Id, Reason: string;
begin
  if GridNfce.FocusedRow = nil then Exit;
  Id := JsonText(GridNfce.FocusedRow, 'id');
  Reason := '';
  if TRhemDialog.AskText('Cancelar NFC-e', 'Justificativa (mínimo 15 caracteres):', '',
    Reason, False, 'Cancelar NFC-e', 'Justificativa') then
    FNfce.Cancel(Id, Reason);
end;

procedure TPrintingFrame.ButtonNfcePendingClick(Sender: TObject);
begin
  FNfce.RetransmitPending;
end;

procedure TPrintingFrame.ButtonNfceInvalidateClick(Sender: TObject);
var
  Values: TArray<string>;
begin
  if TRhemDialog.AskFields('Inutilizar números da NFC-e',
    'Informe série, número inicial, número final e justificativa (mínimo 15 caracteres).',
    ['Série', 'Número inicial', 'Número final', 'Justificativa (mínimo 15 caracteres)'],
    ['1', '', '', ''], Values, 'Inutilizar') then
    FNfce.Invalidate(Values);
end;

procedure TPrintingFrame.CheckNfceAutoClick(Sender: TObject);
begin
  TimerNfce.Enabled := CheckNfceAuto.Checked;
  if CheckNfceAuto.Checked then ButtonNfcePendingClick(nil);
end;

procedure TPrintingFrame.TimerNfceTimer(Sender: TObject);
begin
  if CheckNfceAuto.Checked then ButtonNfcePendingClick(nil);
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
    AText := SectorPrinterText(ARow);
end;

procedure TPrintingFrame.EditorChanged(Sender: TObject);
begin
  if FSectors <> nil then FSectors.UpdateActions;
  if FLinks <> nil then FLinks.UpdateActions;
end;


end.
