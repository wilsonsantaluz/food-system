unit RhemAliceFood.Desktop.Organization.Frame;

// Tela "Organização": grupos econômicos, empresas e estabelecimentos (filiais).
// Layout no .dfm (componentes RhemAlice-Food); cada aba usa um TGridCrudController.
// A API devolve somente o que o usuário pode ver; a tela não filtra por conta própria.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels, Vcl.Dialogs,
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
    FLogoRunner: TApiRunner;
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FLookups: TLookups;
    FLookupRunner: TApiRunner;
    FGroups, FCompanies, FEstablishments: TGridCrudController;
    FNames: TDictionary<string, string>;
    FCompanyCounts, FEstablishmentCounts: TDictionary<string, Integer>;
    FFiscalRunner: TApiRunner;
    FFiscalVersion: Integer;
    FFiscalEstablishment: string;
    procedure LoadCompanyLogo(const ACompanyId: string);
    procedure LoadFiscal;
    procedure ShowFiscal(const AData: TJSONObject);
    procedure SetFiscalEnabled(const AReadable: Boolean);
    function FiscalPath: string;
    procedure ShowStatus(AText: string);
    procedure BrowseChrome(const AEditing: Boolean);
    procedure LoadLookups;
    procedure InjectCount(const AGrid: TRhemDataGrid; const AField: string; const ACounts: TDictionary<string, Integer>);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  System.IOUtils, System.NetEncoding;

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
  FLookupRunner := TApiRunner.Create(Self);
  FNames := TDictionary<string, string>.Create;
  FCompanyCounts := TDictionary<string, Integer>.Create;
  FEstablishmentCounts := TDictionary<string, Integer>.Create;
  FScreen := TCrudScreen.Create(Self);
  FLogoRunner := TApiRunner.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: grupos econômicos
  FGroups := NewController(Self, GridGroup, GroupEditor, ButtonGroupSave, ButtonGroupCancel, 'Novo grupo', 'Dados do grupo');
  FGroups.OnEditorState := function: string begin Result := CaptureEditorState([CheckGroupActive, EditGroupName]); end;
  FGroups.OnPath := function: string begin Result := '/v1/economic-groups'; end;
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
  FGroups.OnBuild := function: TJSONObject
    begin
      if Trim(EditGroupName.Text) = '' then
      begin
        FieldGroupName.ErrorText := 'Informe o nome do grupo.';
        raise EInputError.Create('Informe o nome do grupo.');
      end;
      FieldGroupName.ErrorText := '';
      Result := TJSONObject.Create.AddPair('name', Trim(EditGroupName.Text));
      if not FGroups.IsNew then Result.AddPair('active', TJSONBool.Create(CheckGroupActive.Checked));
    end;
  FGroups.OnSaved := procedure begin LoadLookups; end;
  FGroups.OnRowsLoaded := procedure begin InjectCount(GridGroup, 'company_count', FCompanyCounts); end;
  FScreen.Add(0, FGroups, 'Novo grupo', EditGroupName);

  // Aba 1: empresas
  FCompanies := NewController(Self, GridCompany, CompanyEditor, ButtonCompanySave, ButtonCompanyCancel,
    'Nova empresa', 'Dados da empresa');
  FCompanies.OnEditorState := function: string
    begin
      if FCompanies.IsNew then Result := (CaptureEditorState([EditCompanyName]) + #0 + FLookups.SelectedId(ComboCompanyGroup))
      else Result := CaptureEditorState([EditCompanyName, CheckCompanyActive]);
    end;
  FCompanies.OnPath := function: string begin Result := '/v1/companies'; end;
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
      LoadCompanyLogo(JsonText(ARow, 'id'));
    end;
  FCompanies.OnBuild := function: TJSONObject
    begin
      FieldCompanyName.ErrorText := ''; FieldCompanyGroup.ErrorText := '';
      if Trim(EditCompanyName.Text) = '' then
      begin
        FieldCompanyName.ErrorText := 'Informe o nome da empresa.';
        raise EInputError.Create('Informe o nome da empresa.');
      end;
      Result := TJSONObject.Create.AddPair('name', Trim(EditCompanyName.Text));
      if FCompanies.IsNew then
      begin
        if FLookups.SelectedId(ComboCompanyGroup) = '' then
        begin
          Result.Free;
          FieldCompanyGroup.ErrorText := 'Selecione o grupo econômico.';
          raise EInputError.Create('Selecione o grupo econômico.');
        end;
        Result.AddPair('economic_group_id', FLookups.SelectedId(ComboCompanyGroup));
      end
      else Result.AddPair('active', TJSONBool.Create(CheckCompanyActive.Checked));
    end;
  FCompanies.OnSaved := procedure begin LoadLookups; end;
  FCompanies.OnRowsLoaded := procedure begin InjectCount(GridCompany, 'establishment_count', FEstablishmentCounts); end;
  FScreen.Add(1, FCompanies, 'Nova empresa', EditCompanyName);

  // Aba 2: estabelecimentos (filiais)
  FEstablishments := NewController(Self, GridEstablishment, EstablishmentEditor, ButtonEstablishmentSave,
    ButtonEstablishmentCancel, 'Novo estabelecimento', 'Dados do estabelecimento');
  FEstablishments.OnEditorState := function: string begin Result := (CaptureEditorState([CheckEstablishmentActive, EditEstablishmentCnpj, EditEstablishmentName]) + #0 + FLookups.SelectedId(ComboEstablishmentCompany)); end;
  FEstablishments.OnPath := function: string begin Result := '/v1/establishments'; end;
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
  FEstablishments.OnBuild := function: TJSONObject
    begin
      FieldEstablishmentName.ErrorText := ''; FieldEstablishmentCompany.ErrorText := '';
      if Trim(EditEstablishmentName.Text) = '' then
      begin
        FieldEstablishmentName.ErrorText := 'Informe o nome do estabelecimento.';
        raise EInputError.Create('Informe o nome do estabelecimento.');
      end;
      Result := TJSONObject.Create.AddPair('name', Trim(EditEstablishmentName.Text));
      if Trim(EditEstablishmentCnpj.Text) = '' then Result.AddPair('cnpj', TJSONNull.Create)
      else Result.AddPair('cnpj', Trim(EditEstablishmentCnpj.Text));
      if FEstablishments.IsNew then
      begin
        if FLookups.SelectedId(ComboEstablishmentCompany) = '' then
        begin
          Result.Free;
          FieldEstablishmentCompany.ErrorText := 'Selecione a empresa.';
          raise EInputError.Create('Selecione a empresa.');
        end;
        Result.AddPair('company_id', FLookups.SelectedId(ComboEstablishmentCompany));
      end
      else Result.AddPair('active', TJSONBool.Create(CheckEstablishmentActive.Checked));
    end;
  FEstablishments.OnSaved := procedure begin LoadLookups; end;
  FGroups.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FCompanies.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FEstablishments.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FScreen.Add(2, FEstablishments, 'Novo estabelecimento', EditEstablishmentName);

  // Aba 3: parâmetros fiscais (NFC-e) da filial selecionada no cabeçalho
  FFiscalRunner := TApiRunner.Create(Self);
  FScreen.AddView(3, LoadFiscal);
end;

destructor TOrganizationFrame.Destroy;
begin
  FNames.Free;
  FCompanyCounts.Free;
  FEstablishmentCounts.Free;
  inherited;
end;

procedure TOrganizationFrame.LoadCompanyLogo(const ACompanyId: string);
var Token, Path: string; Client: TApiClient;
begin
  if (FSession = nil) or (ACompanyId = '') then Exit;
  Token := FSession.Token; Client := FSession.Client;
  Path := '/v1/companies/' + ACompanyId + '/logo';
  PickerCompanyLogo.ClearImage('');
  PickerCompanyLogo.SetBusy('Carregando logotipo...');
  if not FLogoRunner.Run(
    function: TJSONValue
    var
      Bytes: TBytes;
    begin
      // 404: empresa sem logotipo (sem exceção, para o depurador não parar).
      if Client.TryGetBytes(Token, Path, Bytes) then
        Result := TJSONObject.Create.AddPair('data', EncodeBase64(Bytes))
      else
        Result := TJSONObject.Create;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: string;
    begin
      PickerCompanyLogo.SetBusy('');
      Data := JsonText(AResult as TJSONObject, 'data');
      if Data = '' then PickerCompanyLogo.ClearImage('Sem logotipo: o DANFE sai sem ele.')
      else PickerCompanyLogo.LoadFromBytes(TNetEncoding.Base64.DecodeStringToBytes(Data), 'Logotipo do DANFE');
    end) then
    PickerCompanyLogo.SetBusy('');
end;

procedure TOrganizationFrame.PickerCompanyLogoImageSelected(Sender: TObject; const AImage: TRhemPreparedImage);
var Token, Path, Body, CompanyId: string; Client: TApiClient; Json: TJSONObject;
begin
  if FCompanies.IsNew or (FCompanies.CurrentId = '') then Exit;
  Json := TJSONObject.Create.AddPair('media_type', AImage.MediaType).AddPair('data_base64', EncodeBase64(AImage.Bytes));
  try Body := Json.ToJSON; finally Json.Free; end;
  Token := FSession.Token; Client := FSession.Client; CompanyId := FCompanies.CurrentId;
  Path := '/v1/companies/' + CompanyId + '/logo';
  PickerCompanyLogo.SetBusy('Enviando logotipo...');
  if not FLogoRunner.Run(
    function: TJSONValue begin Client.PutNoContent(Token, Path, Body); Result := nil; end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      PickerCompanyLogo.SetBusy('');
      if AError <> '' then begin ShowStatus('Logotipo não salvo: ' + AError); Exit; end;
      ShowStatus('Logotipo salvo: sai no DANFE NFC-e.');
      LoadCompanyLogo(CompanyId);
    end) then
    PickerCompanyLogo.SetBusy('');
end;

procedure TOrganizationFrame.PickerCompanyLogoRemove(Sender: TObject);
var Token, Path, CompanyId: string; Client: TApiClient;
begin
  if FCompanies.CurrentId = '' then Exit;
  Token := FSession.Token; Client := FSession.Client; CompanyId := FCompanies.CurrentId;
  Path := '/v1/companies/' + CompanyId + '/logo';
  PickerCompanyLogo.SetBusy('Removendo logotipo...');
  if not FLogoRunner.Run(
    function: TJSONValue begin Client.Delete(Token, Path); Result := nil; end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      PickerCompanyLogo.SetBusy('');
      if AError <> '' then begin ShowStatus('Logotipo não removido: ' + AError); Exit; end;
      PickerCompanyLogo.ClearImage('Sem logotipo: o DANFE sai sem ele.');
      ShowStatus('Logotipo removido.');
    end) then
    PickerCompanyLogo.SetBusy('');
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

procedure TOrganizationFrame.SessionChanged;
begin
  LoadLookups;
  if TabsMain.TabIndex = 3 then LoadFiscal;
end;

{ ---------- aba Fiscal (NFC-e) ---------- }

const
  // Ordem dos campos de texto da aba Fiscal = nomes JSON da API.
  FiscalTextFields: array[0..13] of string = ('legal_name', 'trade_name', 'state_registration',
    'municipal_registration', 'zip_code', 'street', 'street_number', 'complement', 'district', 'city',
    'city_code', 'state', 'phone', 'csc_id');

function TOrganizationFrame.FiscalPath: string;
begin
  Result := '/v1/establishments/' + FFiscalEstablishment + '/fiscal-settings';
end;

procedure TOrganizationFrame.SetFiscalEnabled(const AReadable: Boolean);
var CanWrite: Boolean;
begin
  CanWrite := AReadable and (FSession <> nil) and FSession.HasPermission('fiscal.write');
  FlowFiscal.Enabled := CanWrite;
  ButtonFiscalSave.Enabled := CanWrite;
  ButtonCertificateSend.Enabled := CanWrite and (FFiscalVersion > 0);
  ButtonFiscalReload.Enabled := AReadable;
end;

procedure TOrganizationFrame.ShowFiscal(const AData: TJSONObject);
var Edits: array[0..13] of TEdit; I: Integer; Certificate: TJSONValue; Info: TJSONObject;
begin
  Edits[0] := EditLegalName; Edits[1] := EditTradeName; Edits[2] := EditStateRegistration;
  Edits[3] := EditMunicipalRegistration; Edits[4] := EditZipCode; Edits[5] := EditStreet;
  Edits[6] := EditStreetNumber; Edits[7] := EditComplement; Edits[8] := EditDistrict; Edits[9] := EditCity;
  Edits[10] := EditCityCode; Edits[11] := EditState; Edits[12] := EditPhone; Edits[13] := EditCscId;
  EditCscToken.Clear; EditCertificateFile.Clear; EditCertificatePassword.Clear;
  if AData = nil then
  begin
    // Filial ainda sem parâmetros: formulário vazio, a primeira gravação cria.
    for I := Low(Edits) to High(Edits) do Edits[I].Clear;
    ComboTaxRegime.ItemIndex := -1; ComboEnvironment.ItemIndex := 0; CheckNfceEnabled.Checked := False;
    EditNfceSeries.Text := '1'; EditNfceNextNumber.Text := '1';
    FFiscalVersion := 0;
    EditCscToken.TextHint := 'Não configurado';
    LabelCertificate.Caption := 'Certificado: salve os parâmetros e depois envie o arquivo .pfx.';
    Exit;
  end;
  for I := Low(Edits) to High(Edits) do Edits[I].Text := JsonText(AData, FiscalTextFields[I]);
  ComboTaxRegime.ItemIndex := JsonInt(AData, 'tax_regime') - 1;
  if JsonText(AData, 'environment') = 'production' then ComboEnvironment.ItemIndex := 1
  else ComboEnvironment.ItemIndex := 0;
  CheckNfceEnabled.Checked := JsonBool(AData, 'nfce_enabled');
  EditNfceSeries.Text := IntToStr(JsonInt(AData, 'nfce_series', 1));
  EditNfceNextNumber.Text := IntToStr(JsonInt(AData, 'nfce_next_number', 1));
  if JsonBool(AData, 'csc_configured') then EditCscToken.TextHint := 'Configurado (em branco mantém)'
  else EditCscToken.TextHint := 'Não configurado';
  FFiscalVersion := JsonInt(AData, 'version');
  Certificate := AData.GetValue('certificate');
  if Certificate is TJSONObject then
  begin
    Info := TJSONObject(Certificate);
    LabelCertificate.Caption := Format('Certificado: %s · CNPJ %s · válido até %s',
      [JsonText(Info, 'subject'), JsonText(Info, 'document'), Copy(JsonText(Info, 'expires_at'), 1, 10)]);
  end
  else LabelCertificate.Caption := 'Certificado: não enviado.';
end;

procedure TOrganizationFrame.LoadFiscal;
var Token, Path: string; Client: TApiClient;
begin
  FFiscalVersion := 0;
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') or
    not FSession.HasPermission('fiscal.read') then
  begin
    ShowFiscal(nil);
    SetFiscalEnabled(False);
    if (FSession <> nil) and (FSession.Token <> '') and (FSession.EstablishmentId = '') then
      ShowStatus('Selecione uma filial no cabeçalho para configurar a NFC-e.')
    else if (FSession <> nil) and (FSession.Token <> '') then
      ShowStatus('Seu perfil não tem permissão para consultar os parâmetros fiscais.');
    Exit;
  end;
  FFiscalEstablishment := FSession.EstablishmentId;
  FiscalBody.Title := 'Parâmetros fiscais — ' + FSession.EstablishmentName;
  Token := FSession.Token; Client := FSession.Client; Path := FiscalPath;
  SetFiscalEnabled(False);
  ShowStatus('Carregando parâmetros fiscais...');
  FFiscalRunner.Run(
    function: TJSONValue begin Result := Client.TryGet(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if (AError = '') and (AResult = nil) then // filial ainda sem parâmetros fiscais
      begin
        ShowFiscal(nil); SetFiscalEnabled(True);
        ShowStatus('Filial ainda sem parâmetros fiscais: preencha e salve.');
        Exit;
      end;
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      ShowFiscal(TJSONObject(AResult)); SetFiscalEnabled(True);
      ShowStatus('Parâmetros fiscais carregados.');
    end);
end;

procedure TOrganizationFrame.ButtonFiscalReloadClick(Sender: TObject);
begin
  LoadFiscal;
end;

procedure TOrganizationFrame.ButtonFiscalSaveClick(Sender: TObject);
var Body: TJSONObject; Edits: array[0..13] of TEdit; I, Series, Next, Version: Integer;
  Token, Path, Json: string; Client: TApiClient;
begin
  if (FSession = nil) or (FFiscalEstablishment = '') then Exit;
  if not TryStrToInt(Trim(EditNfceSeries.Text), Series) or not TryStrToInt(Trim(EditNfceNextNumber.Text), Next) then
  begin
    ShowStatus('Série e próximo número da NFC-e devem ser numéricos.');
    Exit;
  end;
  Edits[0] := EditLegalName; Edits[1] := EditTradeName; Edits[2] := EditStateRegistration;
  Edits[3] := EditMunicipalRegistration; Edits[4] := EditZipCode; Edits[5] := EditStreet;
  Edits[6] := EditStreetNumber; Edits[7] := EditComplement; Edits[8] := EditDistrict; Edits[9] := EditCity;
  Edits[10] := EditCityCode; Edits[11] := EditState; Edits[12] := EditPhone; Edits[13] := EditCscId;
  Body := TJSONObject.Create;
  try
    for I := Low(Edits) to High(Edits) do
      if Trim(Edits[I].Text) = '' then Body.AddPair(FiscalTextFields[I], TJSONNull.Create)
      else Body.AddPair(FiscalTextFields[I], Trim(Edits[I].Text));
    if ComboTaxRegime.ItemIndex < 0 then Body.AddPair('tax_regime', TJSONNull.Create)
    else Body.AddPair('tax_regime', TJSONNumber.Create(ComboTaxRegime.ItemIndex + 1));
    if ComboEnvironment.ItemIndex = 1 then Body.AddPair('environment', 'production')
    else Body.AddPair('environment', 'homologation');
    Body.AddPair('nfce_enabled', TJSONBool.Create(CheckNfceEnabled.Checked));
    Body.AddPair('nfce_series', TJSONNumber.Create(Series));
    Body.AddPair('nfce_next_number', TJSONNumber.Create(Next));
    // Ausente mantém o CSC gravado; só é enviado quando digitado.
    if EditCscToken.Text <> '' then Body.AddPair('csc_token', EditCscToken.Text);
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  Token := FSession.Token; Client := FSession.Client; Path := FiscalPath; Version := FFiscalVersion;
  if not FFiscalRunner.Run(
    function: TJSONValue begin Result := Client.PutUpsert(Token, Path, Json, Version); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      ShowFiscal(TJSONObject(AResult)); SetFiscalEnabled(True);
      ShowStatus('Parâmetros fiscais salvos.');
    end) then
    ShowStatus('Aguarde a operação em andamento.');
end;

procedure TOrganizationFrame.EditCertificateFileClick(Sender: TObject);
begin
  if OpenCertificate.Execute then EditCertificateFile.Text := OpenCertificate.FileName;
end;

procedure TOrganizationFrame.ButtonCertificateSendClick(Sender: TObject);
const MaxPfxBytes = 48 * 1024; // em base64 precisa caber no limite de 64 KB da API
var Pfx: TBytes; Body: TJSONObject; Token, Path, Json: string; Client: TApiClient;
begin
  if (FSession = nil) or (FFiscalEstablishment = '') then Exit;
  if (EditCertificateFile.Text = '') or not FileExists(EditCertificateFile.Text) then
  begin
    EditCertificateFileClick(nil);
    if EditCertificateFile.Text = '' then Exit;
  end;
  if EditCertificatePassword.Text = '' then
  begin
    ShowStatus('Informe a senha do certificado.');
    Exit;
  end;
  Pfx := TFile.ReadAllBytes(EditCertificateFile.Text);
  if Length(Pfx) > MaxPfxBytes then
  begin
    ShowStatus('Arquivo grande demais para um certificado A1.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('pfx_base64', EncodeBase64(Pfx));
    Body.AddPair('password', EditCertificatePassword.Text);
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  EditCertificatePassword.Clear;
  Token := FSession.Token; Client := FSession.Client; Path := FiscalPath + '/certificate';
  if not FFiscalRunner.Run(
    function: TJSONValue begin Result := Client.PutUpsert(Token, Path, Json, 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      ShowFiscal(TJSONObject(AResult)); SetFiscalEnabled(True);
      ShowStatus('Certificado validado e gravado cifrado.');
    end) then
    ShowStatus('Aguarde a operação em andamento.');
end;

procedure TOrganizationFrame.InjectCount(const AGrid: TRhemDataGrid; const AField: string;
  const ACounts: TDictionary<string, Integer>);
var Row: TJSONObject; Count: Integer;
begin
  for Row in AGrid.Model.Rows do
  begin
    if not ACounts.TryGetValue(JsonText(Row, 'id'), Count) then Count := 0;
    Row.RemovePair(AField).Free;
    Row.AddPair(AField, TJSONNumber.Create(Count));
  end;
  AGrid.Rebuild;
end;

procedure TOrganizationFrame.LoadLookups;
var Token: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FScreen.ClearAll;
    ShowStatus('Entre no sistema para consultar os cadastros.');
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  FLookupRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('groups', Client.Get(Token, '/v1/economic-groups?page_size=100'));
        Data.AddPair('companies', Client.Get(Token, '/v1/companies?page_size=100'));
        Data.AddPair('establishments', Client.Get(Token, '/v1/establishments?page_size=100'));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONObject; Groups, Companies, Units: TJSONArray; Item: TJSONValue; Count, Active: Integer; Key: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := TJSONObject(AResult);
      Groups := (Data.GetValue('groups') as TJSONObject).GetValue('data') as TJSONArray;
      Companies := (Data.GetValue('companies') as TJSONObject).GetValue('data') as TJSONArray;
      Units := (Data.GetValue('establishments') as TJSONObject).GetValue('data') as TJSONArray;
      FLookups.Fill(ComboCompanyGroup, Groups, ['name']);
      FLookups.Fill(ComboEstablishmentCompany, Companies, ['name']);
      FNames.Clear; FCompanyCounts.Clear; FEstablishmentCounts.Clear;
      for Item in Groups do FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
      for Item in Companies do
      begin
        FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
        Key := JsonText(Item as TJSONObject, 'economic_group_id');
        if not FCompanyCounts.TryGetValue(Key, Count) then Count := 0;
        FCompanyCounts.AddOrSetValue(Key, Count + 1);
      end;
      Active := 0;
      for Item in Units do
      begin
        Key := JsonText(Item as TJSONObject, 'company_id');
        if not FEstablishmentCounts.TryGetValue(Key, Count) then Count := 0;
        FEstablishmentCounts.AddOrSetValue(Key, Count + 1);
        if JsonBool(Item as TJSONObject, 'active') then Inc(Active);
      end;
      MetricGroups.Title := IntToStr(Groups.Count);
      MetricCompanies.Title := IntToStr(Companies.Count);
      MetricEstablishments.Title := IntToStr(Units.Count);
      MetricActiveEstablishments.Title := IntToStr(Active);
      FScreen.TabChanged;
    end);
end;

procedure TOrganizationFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var AText: string);
begin
  if (AColumn.FieldName = 'economic_group_id') or (AColumn.FieldName = 'company_id') then
    if not FNames.TryGetValue(JsonText(ARow, AColumn.FieldName), AText) then AText := '';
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
