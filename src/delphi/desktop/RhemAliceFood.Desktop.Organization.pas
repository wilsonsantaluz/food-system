unit RhemAliceFood.Desktop.Organization;

// Tela "Organização": grupos econômicos, empresas e estabelecimentos (filiais).
// Layout no .dfm (componentes RhemAlice-Food); cada aba usa um TGridCrudController.
// A API devolve somente o que o usuário pode ver; a tela não filtra por conta própria.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels,
  RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FLookups: TLookups;
    FLookupRunner: TApiRunner;
    FGroups, FCompanies, FEstablishments: TGridCrudController;
    FNames: TDictionary<string, string>;
    FCompanyCounts, FEstablishmentCounts: TDictionary<string, Integer>;
    procedure ShowStatus(AText: string);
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
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: grupos econômicos
  FGroups := NewController(Self, GridGroup, GroupEditor, ButtonGroupSave, ButtonGroupCancel, 'Novo grupo', 'Dados do grupo');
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
  FCompanies.OnPath := function: string begin Result := '/v1/companies'; end;
  FCompanies.OnClear := procedure
    begin
      EditCompanyName.Clear; ComboCompanyGroup.ItemIndex := -1; ComboCompanyGroup.Enabled := True;
      CheckCompanyActive.Checked := True; CheckCompanyActive.Enabled := False;
      FieldCompanyName.ErrorText := ''; FieldCompanyGroup.ErrorText := '';
    end;
  FCompanies.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditCompanyName.Text := JsonText(ARow, 'name');
      FLookups.Select(ComboCompanyGroup, JsonText(ARow, 'economic_group_id'));
      ComboCompanyGroup.Enabled := False; // a empresa não é transferida de grupo
      CheckCompanyActive.Checked := JsonBool(ARow, 'active'); CheckCompanyActive.Enabled := True;
      FieldCompanyName.ErrorText := ''; FieldCompanyGroup.ErrorText := '';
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
  FScreen.Add(2, FEstablishments, 'Novo estabelecimento', EditEstablishmentName);
end;

destructor TOrganizationFrame.Destroy;
begin
  FNames.Free;
  FCompanyCounts.Free;
  FEstablishmentCounts.Free;
  inherited;
end;

procedure TOrganizationFrame.ShowStatus(AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TOrganizationFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FGroups.Session := ASession; FCompanies.Session := ASession; FEstablishments.Session := ASession;
end;

procedure TOrganizationFrame.SessionChanged;
begin
  LoadLookups;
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

end.
