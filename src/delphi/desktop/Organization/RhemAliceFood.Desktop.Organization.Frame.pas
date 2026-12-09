unit RhemAliceFood.Desktop.Organization.Frame;

// Tela "Organização": grupos econômicos, empresas e estabelecimentos (filiais).
// Layout no .dfm (componentes RhemAlice-Food); cada aba usa um TGridCrudController.
// A API devolve somente o que o usuário pode ver; a tela não filtra por conta própria.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels, Vcl.Dialogs,
  RhemAliceFood.Desktop.Organization.Controller, RhemAliceFood.Desktop.Organization.FiscalController,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid, RhemAliceFood.UI.ImagePicker;

type
  TOrganizationFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonHeaderNew: TRhemButton;
    MetricsRow: TRhemCard;
    MetricGroups: TRhemCard;
    MetricCompanies: TRhemCard;
    MetricEstablishments: TRhemCard;
    MetricActiveEstablishments: TRhemCard;
    TabsMain: TRhemTabBar;
    CardPanelMain: TCardPanel;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    CardGroups: TCard;
    GroupsBody: TRhemCard;
    GroupEditor: TRhemCard;
    FieldGroupName: TRhemFormField;
    EditGroupName: TEdit;
    CheckGroupActive: TCheckBox;
    GroupEditorActions: TRhemCard;
    ButtonGroupSave: TRhemButton;
    ButtonGroupCancel: TRhemButton;
    GroupList: TRhemCard;
    GroupToolbar: TRhemCard;
    SearchGroup: TRhemSearchBox;
    StatusGroup: TRhemTabBar;
    ButtonGroupRefresh: TRhemButton;
    ButtonGroupExport: TRhemButton;
    ButtonGroupColumns: TRhemButton;
    ButtonGroupFilter: TRhemButton;
    PagerGroup: TRhemPagination;
    GridGroup: TRhemDataGrid;
    CardCompanies: TCard;
    CompaniesBody: TRhemCard;
    CompanyEditor: TRhemCard;
    FieldCompanyName: TRhemFormField;
    EditCompanyName: TEdit;
    FieldCompanyGroup: TRhemFormField;
    ComboCompanyGroup: TComboBox;
    CheckCompanyActive: TCheckBox;
    FieldCompanyLogo: TRhemFormField;
    PickerCompanyLogo: TRhemImagePicker;
    CompanyEditorActions: TRhemCard;
    ButtonCompanySave: TRhemButton;
    ButtonCompanyCancel: TRhemButton;
    CompanyList: TRhemCard;
    CompanyToolbar: TRhemCard;
    SearchCompany: TRhemSearchBox;
    StatusCompany: TRhemTabBar;
    ButtonCompanyRefresh: TRhemButton;
    ButtonCompanyExport: TRhemButton;
    ButtonCompanyColumns: TRhemButton;
    ButtonCompanyFilter: TRhemButton;
    PagerCompany: TRhemPagination;
    GridCompany: TRhemDataGrid;
    CardEstablishments: TCard;
    EstablishmentsBody: TRhemCard;
    EstablishmentEditor: TRhemCard;
    FieldEstablishmentName: TRhemFormField;
    EditEstablishmentName: TEdit;
    FieldEstablishmentCompany: TRhemFormField;
    ComboEstablishmentCompany: TComboBox;
    FieldEstablishmentCnpj: TRhemFormField;
    EditEstablishmentCnpj: TEdit;
    CheckEstablishmentActive: TCheckBox;
    EstablishmentEditorActions: TRhemCard;
    ButtonEstablishmentSave: TRhemButton;
    ButtonEstablishmentCancel: TRhemButton;
    EstablishmentList: TRhemCard;
    EstablishmentToolbar: TRhemCard;
    SearchEstablishment: TRhemSearchBox;
    StatusEstablishment: TRhemTabBar;
    ButtonEstablishmentRefresh: TRhemButton;
    ButtonEstablishmentExport: TRhemButton;
    ButtonEstablishmentColumns: TRhemButton;
    ButtonEstablishmentFilter: TRhemButton;
    PagerEstablishment: TRhemPagination;
    GridEstablishment: TRhemDataGrid;
    PopupGroupActions: TPopupMenu;
    MenuGroupEdit: TMenuItem;
    MenuGroupDeactivate: TMenuItem;
    MenuGroupActivate: TMenuItem;
    PopupCompanyActions: TPopupMenu;
    MenuCompanyEdit: TMenuItem;
    MenuCompanyDeactivate: TMenuItem;
    MenuCompanyActivate: TMenuItem;
    PopupEstablishmentActions: TPopupMenu;
    MenuEstablishmentEdit: TMenuItem;
    MenuEstablishmentDeactivate: TMenuItem;
    MenuEstablishmentActivate: TMenuItem;
    CardFiscal: TCard;
    FiscalBody: TRhemCard;
    FiscalActions: TRhemCard;
    ButtonFiscalSave: TRhemButton;
    ButtonCertificateSend: TRhemButton;
    ButtonFiscalReload: TRhemButton;
    ScrollFiscal: TScrollBox;
    LabelCertificate: TLabel;
    FlowFiscal: TFlowPanel;
    FieldLegalName: TRhemFormField;
    EditLegalName: TEdit;
    FieldTradeName: TRhemFormField;
    EditTradeName: TEdit;
    FieldStateRegistration: TRhemFormField;
    EditStateRegistration: TEdit;
    FieldMunicipalRegistration: TRhemFormField;
    EditMunicipalRegistration: TEdit;
    FieldTaxRegime: TRhemFormField;
    ComboTaxRegime: TComboBox;
    FieldZipCode: TRhemFormField;
    EditZipCode: TEdit;
    FieldStreet: TRhemFormField;
    EditStreet: TEdit;
    FieldStreetNumber: TRhemFormField;
    EditStreetNumber: TEdit;
    FieldComplement: TRhemFormField;
    EditComplement: TEdit;
    FieldDistrict: TRhemFormField;
    EditDistrict: TEdit;
    FieldCity: TRhemFormField;
    EditCity: TEdit;
    FieldCityCode: TRhemFormField;
    EditCityCode: TEdit;
    FieldState: TRhemFormField;
    EditState: TEdit;
    FieldPhone: TRhemFormField;
    EditPhone: TEdit;
    FieldEnvironment: TRhemFormField;
    ComboEnvironment: TComboBox;
    FieldNfceSeries: TRhemFormField;
    EditNfceSeries: TEdit;
    FieldNfceNextNumber: TRhemFormField;
    EditNfceNextNumber: TEdit;
    FieldCscId: TRhemFormField;
    EditCscId: TEdit;
    FieldCscToken: TRhemFormField;
    EditCscToken: TEdit;
    CheckNfceEnabled: TCheckBox;
    FieldCertificateFile: TRhemFormField;
    EditCertificateFile: TEdit;
    FieldCertificatePassword: TRhemFormField;
    EditCertificatePassword: TEdit;
    OpenCertificate: TOpenDialog;
    procedure ButtonFiscalSaveClick(Sender: TObject);
    procedure ButtonFiscalReloadClick(Sender: TObject);
    procedure ButtonCertificateSendClick(Sender: TObject);
    procedure EditCertificateFileClick(Sender: TObject);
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
    procedure GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure TabsMainChange(Sender: TObject);
    procedure PickerCompanyLogoImageSelected(Sender: TObject; const AImage: TRhemPreparedImage);
    procedure PickerCompanyLogoRemove(Sender: TObject);
    procedure PickerCompanyLogoValidationError(Sender: TObject; const AMessage: string);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FLookups: TLookups;
    FController: TOrganizationController;
    FFiscal: TFiscalController;
    FGroups, FCompanies, FEstablishments: TGridCrudController;
    FOnOrganizationSaved: TProc;
    procedure OrganizationSaved;
    procedure BindController;
    procedure LoadFiscal;
    procedure ShowFiscal(const AData: TJSONObject);
    procedure SetFiscalEnabled(const AReadable, ASaved: Boolean);
    function FiscalForm: TFiscalForm;
    function FiscalEdits: TArray<TEdit>;
    procedure ShowStatus(AText: string);
    procedure BrowseChrome(const AEditing: Boolean);
    procedure LoadLookups;
    function BuildGroup: TJSONObject;
    function BuildCompany: TJSONObject;
    function BuildEstablishment: TJSONObject;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    /// Disparado após gravar grupo, empresa ou estabelecimento: o shell recarrega os seletores de contexto.
    property OnOrganizationSaved: TProc read FOnOrganizationSaved write FOnOrganizationSaved;
  end;

implementation

{$R *.dfm}

uses
  System.IOUtils, RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Organization.Gateway;

function NewController(AOwner: TComponent; AGrid: TRhemDataGrid; AEditor: TRhemCard; ASave, ACancel: TRhemButton;
  const ANewTitle, AEditTitle: string): TGridCrudController;
begin
  Result := TGridCrudController.Create(AOwner);
  Result.Grid := AGrid; Result.Editor := AEditor; Result.EditorCard := AEditor;
  Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.NewTitle := ANewTitle; Result.EditTitle := AEditTitle;
  Result.ServerSort := False; // a API de organização não ordena por parâmetro: páginas ordenadas localmente
end;

constructor TOrganizationFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FController := TOrganizationController.Create(NewLookupRunner, NewTaskRunner,
    function: IOrganizationGateway
    begin
      Result := NewOrganizationGateway(FSession);
    end);
  FFiscal := TFiscalController.Create(NewTaskRunner,
    function: IOrganizationGateway
    begin
      Result := NewOrganizationGateway(FSession);
    end);
  BindController;
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: grupos econômicos
  FGroups := NewController(Self, GridGroup, GroupEditor, ButtonGroupSave, ButtonGroupCancel, 'Novo grupo', 'Dados do grupo');
  FGroups.OnEditorState := function: string begin Result := CaptureEditorState([CheckGroupActive, EditGroupName]); end;
  FGroups.OnPath := function: string begin Result := OrganizationRoute('economic-groups'); end;
  FGroups.OnClear := procedure
    begin
      EditGroupName.Clear; CheckGroupActive.Checked := True; CheckGroupActive.Enabled := False;
      FieldGroupName.ErrorText := '';
    end;
  FGroups.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditGroupName.Text := JsonText(ARow, 'name');
      CheckGroupActive.Checked := JsonBool(ARow, 'active'); CheckGroupActive.Enabled := True;
      FieldGroupName.ErrorText := '';
    end;
  FGroups.OnBuild := function: TJSONObject begin Result := BuildGroup; end;
  FGroups.OnSaved := procedure begin LoadLookups; OrganizationSaved; end;
  FGroups.OnRowsLoaded := procedure begin FController.ApplyCompanyCounts(GridGroup.Model.Rows.ToArray); GridGroup.Rebuild; end;
  FScreen.Add(0, FGroups, 'Novo grupo', EditGroupName);

  // Aba 1: empresas
  FCompanies := NewController(Self, GridCompany, CompanyEditor, ButtonCompanySave, ButtonCompanyCancel,
    'Nova empresa', 'Dados da empresa');
  FCompanies.OnEditorState := function: string
    begin
      if FCompanies.IsNew then Result := (CaptureEditorState([EditCompanyName]) + #0 + FLookups.SelectedId(ComboCompanyGroup))
      else Result := CaptureEditorState([EditCompanyName, CheckCompanyActive]);
    end;
  FCompanies.OnPath := function: string begin Result := OrganizationRoute('companies'); end;
  FCompanies.OnClear := procedure
    begin
      EditCompanyName.Clear; ComboCompanyGroup.ItemIndex := -1; ComboCompanyGroup.Enabled := True;
      CheckCompanyActive.Checked := True; CheckCompanyActive.Enabled := False;
      FieldCompanyName.ErrorText := ''; FieldCompanyGroup.ErrorText := '';
      // Fase 8: logotipo do DANFE, só depois que a empresa existe.
      PickerCompanyLogo.ReadOnly := True;
      PickerCompanyLogo.EmptyText := 'Salve a empresa para adicionar o logotipo.';
      PickerCompanyLogo.ClearImage('');
    end;
  FCompanies.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditCompanyName.Text := JsonText(ARow, 'name');
      FLookups.Select(ComboCompanyGroup, JsonText(ARow, 'economic_group_id'));
      ComboCompanyGroup.Enabled := False; // a empresa não é transferida de grupo
      CheckCompanyActive.Checked := JsonBool(ARow, 'active'); CheckCompanyActive.Enabled := True;
      FieldCompanyName.ErrorText := ''; FieldCompanyGroup.ErrorText := '';
      PickerCompanyLogo.ReadOnly := False;
      PickerCompanyLogo.EmptyText := 'Arraste o logotipo ou clique para selecionar';
      FController.LoadLogo(JsonText(ARow, 'id'));
    end;
  FCompanies.OnBuild := function: TJSONObject begin Result := BuildCompany; end;
  FCompanies.OnSaved := procedure begin LoadLookups; OrganizationSaved; end;
  FCompanies.OnRowsLoaded := procedure begin FController.ApplyEstablishmentCounts(GridCompany.Model.Rows.ToArray); GridCompany.Rebuild; end;
  FScreen.Add(1, FCompanies, 'Nova empresa', EditCompanyName);

  // Aba 2: estabelecimentos (filiais)
  FEstablishments := NewController(Self, GridEstablishment, EstablishmentEditor, ButtonEstablishmentSave,
    ButtonEstablishmentCancel, 'Novo estabelecimento', 'Dados do estabelecimento');
  FEstablishments.OnEditorState := function: string begin Result := (CaptureEditorState([CheckEstablishmentActive, EditEstablishmentCnpj, EditEstablishmentName]) + #0 + FLookups.SelectedId(ComboEstablishmentCompany)); end;
  FEstablishments.OnPath := function: string begin Result := OrganizationRoute('establishments'); end;
  FEstablishments.OnClear := procedure
    begin
      EditEstablishmentName.Clear; EditEstablishmentCnpj.Clear;
      ComboEstablishmentCompany.ItemIndex := -1; ComboEstablishmentCompany.Enabled := True;
      CheckEstablishmentActive.Checked := True; CheckEstablishmentActive.Enabled := False;
      FieldEstablishmentName.ErrorText := ''; FieldEstablishmentCompany.ErrorText := '';
    end;
  FEstablishments.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditEstablishmentName.Text := JsonText(ARow, 'name');
      EditEstablishmentCnpj.Text := JsonText(ARow, 'cnpj');
      FLookups.Select(ComboEstablishmentCompany, JsonText(ARow, 'company_id'));
      ComboEstablishmentCompany.Enabled := False;
      CheckEstablishmentActive.Checked := JsonBool(ARow, 'active'); CheckEstablishmentActive.Enabled := True;
      FieldEstablishmentName.ErrorText := ''; FieldEstablishmentCompany.ErrorText := '';
    end;
  FEstablishments.OnBuild := function: TJSONObject begin Result := BuildEstablishment; end;
  FEstablishments.OnSaved := procedure begin LoadLookups; OrganizationSaved; end;
  FGroups.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FCompanies.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FEstablishments.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FScreen.Add(2, FEstablishments, 'Novo estabelecimento', EditEstablishmentName);

  // Aba 3: parâmetros fiscais (NFC-e) da filial selecionada no cabeçalho
  FScreen.AddView(3, LoadFiscal);
end;

destructor TOrganizationFrame.Destroy;
begin
  // Os controllers esperam as chamadas em andamento antes de os controles sumirem.
  FreeAndNil(FController);
  FreeAndNil(FFiscal);
  inherited;
end;

procedure TOrganizationFrame.BindController;
begin
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController.OnLogoBusy := procedure(AText: string) begin PickerCompanyLogo.SetBusy(AText); end;
  FController.OnLogo := procedure(ABytes: TBytes)
    begin
      if ABytes = nil then PickerCompanyLogo.ClearImage('Sem logotipo: o DANFE sai sem ele.')
      else PickerCompanyLogo.LoadFromBytes(ABytes, 'Logotipo do DANFE');
    end;
  FController.OnLookups := procedure(AGroups, ACompanies: TJSONArray; AMetrics: TOrganizationMetrics)
    begin
      FLookups.Fill(ComboCompanyGroup, AGroups, ['name']);
      FLookups.Fill(ComboEstablishmentCompany, ACompanies, ['name']);
      MetricGroups.Title := IntToStr(AMetrics.Groups);
      MetricCompanies.Title := IntToStr(AMetrics.Companies);
      MetricEstablishments.Title := IntToStr(AMetrics.Establishments);
      MetricActiveEstablishments.Title := IntToStr(AMetrics.ActiveEstablishments);
      FScreen.TabChanged;
    end;
  FFiscal.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FFiscal.OnData := procedure(AData: TJSONObject) begin ShowFiscal(AData); end;
  FFiscal.OnState := procedure(AReadable, ASaved: Boolean) begin SetFiscalEnabled(AReadable, ASaved); end;
end;

function TOrganizationFrame.BuildGroup: TJSONObject;
begin
  FieldGroupName.ErrorText := '';
  try
    Result := FController.GroupBody(EditGroupName.Text, CheckGroupActive.Checked, FGroups.IsNew);
  except
    on E: EFieldError do
    begin
      FieldGroupName.ErrorText := E.HintFor('name');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TOrganizationFrame.BuildCompany: TJSONObject;
begin
  FieldCompanyName.ErrorText := ''; FieldCompanyGroup.ErrorText := '';
  try
    Result := FController.CompanyBody(EditCompanyName.Text, FLookups.SelectedId(ComboCompanyGroup),
      CheckCompanyActive.Checked, FCompanies.IsNew);
  except
    on E: EFieldError do
    begin
      FieldCompanyName.ErrorText := E.HintFor('name');
      FieldCompanyGroup.ErrorText := E.HintFor('parent');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TOrganizationFrame.BuildEstablishment: TJSONObject;
begin
  FieldEstablishmentName.ErrorText := ''; FieldEstablishmentCompany.ErrorText := '';
  try
    Result := FController.EstablishmentBody(EditEstablishmentName.Text, EditEstablishmentCnpj.Text,
      FLookups.SelectedId(ComboEstablishmentCompany), CheckEstablishmentActive.Checked, FEstablishments.IsNew);
  except
    on E: EFieldError do
    begin
      FieldEstablishmentName.ErrorText := E.HintFor('name');
      FieldEstablishmentCompany.ErrorText := E.HintFor('parent');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

procedure TOrganizationFrame.PickerCompanyLogoImageSelected(Sender: TObject; const AImage: TRhemPreparedImage);
begin
  if FCompanies.IsNew then Exit;
  FController.SaveLogo(FCompanies.CurrentId, AImage.MediaType, AImage.Bytes);
end;

procedure TOrganizationFrame.PickerCompanyLogoRemove(Sender: TObject);
begin
  FController.RemoveLogo(FCompanies.CurrentId);
end;

procedure TOrganizationFrame.PickerCompanyLogoValidationError(Sender: TObject; const AMessage: string);
begin
  ShowStatus('Logotipo recusado: ' + AMessage);
end;

procedure TOrganizationFrame.ShowStatus(AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TOrganizationFrame.BrowseChrome(const AEditing: Boolean);
begin
  MetricsRow.Visible := not AEditing;
  TabsMain.Visible := not AEditing;
end;

procedure TOrganizationFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FGroups.Session := ASession; FCompanies.Session := ASession; FEstablishments.Session := ASession;
end;

procedure TOrganizationFrame.OrganizationSaved;
begin
  if Assigned(FOnOrganizationSaved) then FOnOrganizationSaved();
end;

procedure TOrganizationFrame.SessionChanged;
begin
  LoadLookups;
  if TabsMain.TabIndex = 3 then LoadFiscal;
end;

{ ---------- aba Fiscal (NFC-e) ---------- }

function TOrganizationFrame.FiscalEdits: TArray<TEdit>;
begin
  // Mesma ordem de FiscalTextFields.
  Result := [EditLegalName, EditTradeName, EditStateRegistration, EditMunicipalRegistration, EditZipCode,
    EditStreet, EditStreetNumber, EditComplement, EditDistrict, EditCity, EditCityCode, EditState,
    EditPhone, EditCscId];
end;

procedure TOrganizationFrame.SetFiscalEnabled(const AReadable, ASaved: Boolean);
var CanWrite: Boolean;
begin
  CanWrite := AReadable and (FSession <> nil) and FSession.HasPermission('fiscal.write');
  FlowFiscal.Enabled := CanWrite;
  ButtonFiscalSave.Enabled := CanWrite;
  ButtonCertificateSend.Enabled := CanWrite and ASaved;
  ButtonFiscalReload.Enabled := AReadable;
end;

procedure TOrganizationFrame.ShowFiscal(const AData: TJSONObject);
var Edits: TArray<TEdit>; I: Integer;
begin
  Edits := FiscalEdits;
  EditCscToken.Clear; EditCertificateFile.Clear; EditCertificatePassword.Clear;
  LabelCertificate.Caption := CertificateText(AData);
  if AData = nil then
  begin
    // Filial ainda sem parâmetros: formulário vazio, a primeira gravação cria.
    for I := 0 to High(Edits) do Edits[I].Clear;
    ComboTaxRegime.ItemIndex := -1; ComboEnvironment.ItemIndex := 0; CheckNfceEnabled.Checked := False;
    EditNfceSeries.Text := '1'; EditNfceNextNumber.Text := '1';
    EditCscToken.TextHint := 'Não configurado';
    Exit;
  end;
  for I := 0 to High(Edits) do Edits[I].Text := JsonText(AData, FiscalTextFields[I]);
  ComboTaxRegime.ItemIndex := JsonInt(AData, 'tax_regime') - 1;
  if JsonText(AData, 'environment') = 'production' then ComboEnvironment.ItemIndex := 1
  else ComboEnvironment.ItemIndex := 0;
  CheckNfceEnabled.Checked := JsonBool(AData, 'nfce_enabled');
  EditNfceSeries.Text := IntToStr(JsonInt(AData, 'nfce_series', 1));
  EditNfceNextNumber.Text := IntToStr(JsonInt(AData, 'nfce_next_number', 1));
  if JsonBool(AData, 'csc_configured') then EditCscToken.TextHint := 'Configurado (em branco mantém)'
  else EditCscToken.TextHint := 'Não configurado';
end;

procedure TOrganizationFrame.LoadFiscal;
var Id: string;
begin
  Id := '';
  if FSession <> nil then Id := FSession.EstablishmentId;
  if Id <> '' then FiscalBody.Title := 'Parâmetros fiscais — ' + FSession.EstablishmentName;
  FFiscal.Load(Id, (FSession <> nil) and FSession.HasPermission('fiscal.read'));
end;

procedure TOrganizationFrame.ButtonFiscalReloadClick(Sender: TObject);
begin
  LoadFiscal;
end;

function TOrganizationFrame.FiscalForm: TFiscalForm;
var Edits: TArray<TEdit>; I: Integer;
begin
  Edits := FiscalEdits;
  for I := 0 to High(Edits) do Result.Texts[I] := Edits[I].Text;
  Result.TaxRegime := ComboTaxRegime.ItemIndex + 1;
  Result.Production := ComboEnvironment.ItemIndex = 1;
  Result.NfceEnabled := CheckNfceEnabled.Checked;
  Result.Series := EditNfceSeries.Text;
  Result.NextNumber := EditNfceNextNumber.Text;
  Result.CscToken := EditCscToken.Text;
end;

procedure TOrganizationFrame.ButtonFiscalSaveClick(Sender: TObject);
begin
  FFiscal.Save(FiscalForm);
end;

procedure TOrganizationFrame.EditCertificateFileClick(Sender: TObject);
begin
  if OpenCertificate.Execute then EditCertificateFile.Text := OpenCertificate.FileName;
end;

procedure TOrganizationFrame.ButtonCertificateSendClick(Sender: TObject);
var Pfx: TBytes; Password: string;
begin
  if (EditCertificateFile.Text = '') or not FileExists(EditCertificateFile.Text) then
  begin
    EditCertificateFileClick(nil);
    if EditCertificateFile.Text = '' then Exit;
  end;
  Pfx := TFile.ReadAllBytes(EditCertificateFile.Text);
  Password := EditCertificatePassword.Text;
  if Password <> '' then EditCertificatePassword.Clear;
  FFiscal.SendCertificate(Pfx, Password);
end;

procedure TOrganizationFrame.LoadLookups;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FScreen.ClearAll;
    ShowStatus('Entre no sistema para consultar os cadastros.');
    Exit;
  end;
  FController.LoadLookups;
end;

procedure TOrganizationFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var AText: string);
begin
  if (AColumn.FieldName = 'economic_group_id') or (AColumn.FieldName = 'company_id') then
    AText := FController.NameOf(JsonText(ARow, AColumn.FieldName));
end;

procedure TOrganizationFrame.TabsMainChange(Sender: TObject);
begin
  FScreen.TabChanged;
end;

procedure TOrganizationFrame.ButtonHeaderNewClick(Sender: TObject);
begin
  FScreen.NewRecord;
end;

procedure TOrganizationFrame.ButtonSaveClick(Sender: TObject);
begin
  FScreen.Save(Sender);
end;

procedure TOrganizationFrame.ButtonCancelClick(Sender: TObject);
begin
  FScreen.Cancel(Sender);
end;

procedure TOrganizationFrame.ButtonRefreshClick(Sender: TObject);
begin
  LoadLookups;
end;

procedure TOrganizationFrame.ButtonExportClick(Sender: TObject);
begin
  FScreen.ExportList(Sender);
end;

procedure TOrganizationFrame.ButtonColumnsClick(Sender: TObject);
begin
  FScreen.Columns(Sender);
end;

procedure TOrganizationFrame.ButtonFilterClick(Sender: TObject);
begin
  FScreen.Filter(Sender);
end;

procedure TOrganizationFrame.MenuEditClick(Sender: TObject);
begin
  FScreen.Edit(Sender);
end;

procedure TOrganizationFrame.MenuDeactivateClick(Sender: TObject);
begin
  FScreen.Deactivate(Sender);
end;

procedure TOrganizationFrame.MenuActivateClick(Sender: TObject);
begin
  FScreen.Activate(Sender);
end;

procedure TOrganizationFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  FScreen.Edit(Sender);
end;

procedure TOrganizationFrame.EditorChanged(Sender: TObject);
begin
  if FGroups <> nil then FGroups.UpdateActions;
  if FCompanies <> nil then FCompanies.UpdateActions;
  if FEstablishments <> nil then FEstablishments.UpdateActions;
end;


end.
