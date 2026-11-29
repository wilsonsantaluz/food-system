unit RhemAliceFood.Desktop.Organization;

// Tela "Organização": grupos econômicos, empresas e estabelecimentos.
// Layout no .dfm (uma aba por cadastro). Cada aba tem um TCrudController que
// lista, cria e altera pela API. Regras (CNPJ, unicidade, versão) ficam na API.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud;

type
  TOrganizationFrame = class(TFrame, IDesktopPage)
    ButtonGroupNew: TButton;
    ButtonGroupSave: TButton;
    ButtonGroupCancel: TButton;
    ButtonGroupRefresh: TButton;
    EditGroupSearch: TEdit;
    CheckGroupActiveOnly: TCheckBox;
    PanelGroupToolbar: TPanel;
    LabelEditGroupName: TLabel;
    EditGroupName: TEdit;
    CheckGroupActive: TCheckBox;
    GroupBoxGroupEditor: TGroupBox;
    ListViewGroup: TListView;
    TabGroup: TTabSheet;
    ButtonCompanyNew: TButton;
    ButtonCompanySave: TButton;
    ButtonCompanyCancel: TButton;
    ButtonCompanyRefresh: TButton;
    EditCompanySearch: TEdit;
    CheckCompanyActiveOnly: TCheckBox;
    PanelCompanyToolbar: TPanel;
    LabelEditCompanyName: TLabel;
    EditCompanyName: TEdit;
    LabelComboCompanyGroup: TLabel;
    ComboCompanyGroup: TComboBox;
    CheckCompanyActive: TCheckBox;
    GroupBoxCompanyEditor: TGroupBox;
    ListViewCompany: TListView;
    TabCompany: TTabSheet;
    ButtonEstablishmentNew: TButton;
    ButtonEstablishmentSave: TButton;
    ButtonEstablishmentCancel: TButton;
    ButtonEstablishmentRefresh: TButton;
    EditEstablishmentSearch: TEdit;
    CheckEstablishmentActiveOnly: TCheckBox;
    PanelEstablishmentToolbar: TPanel;
    LabelEditEstablishmentName: TLabel;
    EditEstablishmentName: TEdit;
    LabelComboEstablishmentCompany: TLabel;
    ComboEstablishmentCompany: TComboBox;
    LabelEditEstablishmentCnpj: TLabel;
    EditEstablishmentCnpj: TEdit;
    CheckEstablishmentActive: TCheckBox;
    GroupBoxEstablishmentEditor: TGroupBox;
    ListViewEstablishment: TListView;
    TabEstablishment: TTabSheet;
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
  private
    FSession: TDesktopSession;
    FLookups: TLookups;
    FLookupRunner: TApiRunner;
    FGroups, FCompanies, FEstablishments: TCrudController;
    function Controller(Sender: TObject): TCrudController;
    function ControllerAt(const AIndex: Integer): TCrudController;
    function NewController(const AListView: TListView; const AEditor: TWinControl;
      const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
      const AColumns: TArray<string>): TCrudController;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
  public
    constructor Create(AOwner: TComponent); override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

constructor TOrganizationFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);

  // Aba 0: grupos econômicos
  FGroups := NewController(ListViewGroup, GroupBoxGroupEditor, ButtonGroupNew, ButtonGroupSave,
    ButtonGroupCancel, EditGroupSearch, CheckGroupActiveOnly, ['name', 'active']);
  FGroups.OnPath := function: string begin Result := '/v1/economic-groups'; end;
  FGroups.OnClear := procedure
    begin
      EditGroupName.Clear; CheckGroupActive.Checked := True; CheckGroupActive.Enabled := False;
    end;
  FGroups.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditGroupName.Text := JsonText(ARow, 'name');
      CheckGroupActive.Checked := JsonBool(ARow, 'active'); CheckGroupActive.Enabled := True;
    end;
  FGroups.OnBuild := function: TJSONObject
    begin
      if Trim(EditGroupName.Text) = '' then raise EInputError.Create('Informe o nome do grupo.');
      Result := TJSONObject.Create.AddPair('name', Trim(EditGroupName.Text));
      if not FGroups.IsNew then Result.AddPair('active', TJSONBool.Create(CheckGroupActive.Checked));
    end;
  FGroups.OnSaved := procedure begin LoadLookups; end;

  // Aba 1: empresas
  FCompanies := NewController(ListViewCompany, GroupBoxCompanyEditor, ButtonCompanyNew, ButtonCompanySave,
    ButtonCompanyCancel, EditCompanySearch, CheckCompanyActiveOnly, ['name', 'economic_group_id', 'active']);
  FCompanies.OnPath := function: string begin Result := '/v1/companies'; end;
  FCompanies.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'economic_group_id' then
        Result := FLookups.NameOf(ComboCompanyGroup, JsonText(ARow, AField)) + ' ';
    end;
  FCompanies.OnClear := procedure
    begin
      EditCompanyName.Clear; ComboCompanyGroup.ItemIndex := -1; ComboCompanyGroup.Enabled := True;
      CheckCompanyActive.Checked := True; CheckCompanyActive.Enabled := False;
    end;
  FCompanies.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditCompanyName.Text := JsonText(ARow, 'name');
      FLookups.Select(ComboCompanyGroup, JsonText(ARow, 'economic_group_id'));
      ComboCompanyGroup.Enabled := False; // a empresa não é transferida de grupo
      CheckCompanyActive.Checked := JsonBool(ARow, 'active'); CheckCompanyActive.Enabled := True;
    end;
  FCompanies.OnBuild := function: TJSONObject
    begin
      if Trim(EditCompanyName.Text) = '' then raise EInputError.Create('Informe o nome da empresa.');
      Result := TJSONObject.Create.AddPair('name', Trim(EditCompanyName.Text));
      if FCompanies.IsNew then
      begin
        if FLookups.SelectedId(ComboCompanyGroup) = '' then
        begin
          Result.Free; raise EInputError.Create('Selecione o grupo econômico.');
        end;
        Result.AddPair('economic_group_id', FLookups.SelectedId(ComboCompanyGroup));
      end
      else Result.AddPair('active', TJSONBool.Create(CheckCompanyActive.Checked));
    end;
  FCompanies.OnSaved := procedure begin LoadLookups; end;

  // Aba 2: estabelecimentos (filiais)
  FEstablishments := NewController(ListViewEstablishment, GroupBoxEstablishmentEditor, ButtonEstablishmentNew,
    ButtonEstablishmentSave, ButtonEstablishmentCancel, EditEstablishmentSearch, CheckEstablishmentActiveOnly,
    ['name', 'company_id', 'cnpj', 'active']);
  FEstablishments.OnPath := function: string begin Result := '/v1/establishments'; end;
  FEstablishments.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'company_id' then Result := FLookups.NameOf(ComboEstablishmentCompany, JsonText(ARow, AField)) + ' ';
    end;
  FEstablishments.OnClear := procedure
    begin
      EditEstablishmentName.Clear; EditEstablishmentCnpj.Clear;
      ComboEstablishmentCompany.ItemIndex := -1; ComboEstablishmentCompany.Enabled := True;
      CheckEstablishmentActive.Checked := True; CheckEstablishmentActive.Enabled := False;
    end;
  FEstablishments.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditEstablishmentName.Text := JsonText(ARow, 'name');
      EditEstablishmentCnpj.Text := JsonText(ARow, 'cnpj');
      FLookups.Select(ComboEstablishmentCompany, JsonText(ARow, 'company_id'));
      ComboEstablishmentCompany.Enabled := False;
      CheckEstablishmentActive.Checked := JsonBool(ARow, 'active'); CheckEstablishmentActive.Enabled := True;
    end;
  FEstablishments.OnBuild := function: TJSONObject
    begin
      if Trim(EditEstablishmentName.Text) = '' then raise EInputError.Create('Informe o nome do estabelecimento.');
      Result := TJSONObject.Create.AddPair('name', Trim(EditEstablishmentName.Text));
      if Trim(EditEstablishmentCnpj.Text) = '' then Result.AddPair('cnpj', TJSONNull.Create)
      else Result.AddPair('cnpj', Trim(EditEstablishmentCnpj.Text));
      if FEstablishments.IsNew then
      begin
        if FLookups.SelectedId(ComboEstablishmentCompany) = '' then
        begin
          Result.Free; raise EInputError.Create('Selecione a empresa.');
        end;
        Result.AddPair('company_id', FLookups.SelectedId(ComboEstablishmentCompany));
      end
      else Result.AddPair('active', TJSONBool.Create(CheckEstablishmentActive.Checked));
    end;
end;

function TOrganizationFrame.NewController(const AListView: TListView; const AEditor: TWinControl;
  const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
  const AColumns: TArray<string>): TCrudController;
begin
  Result := TCrudController.Create(Self);
  Result.ListView := AListView; Result.Editor := AEditor;
  Result.NewButton := ANew; Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.SearchEdit := ASearch; Result.ActiveOnly := AActive; Result.Columns := AColumns;
  Result.OnStatus := ShowStatus;
end;

function TOrganizationFrame.Controller(Sender: TObject): TCrudController;
begin
  // O Tag de cada botão/lista (definido no .dfm) indica a aba.
  Result := ControllerAt(TComponent(Sender).Tag);
end;

function TOrganizationFrame.ControllerAt(const AIndex: Integer): TCrudController;
begin
  // 0 grupos, 1 empresas, 2 estabelecimentos (mesma ordem das abas).
  case AIndex of
    0: Result := FGroups;
    1: Result := FCompanies;
  else Result := FEstablishments;
  end;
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

procedure TOrganizationFrame.LoadLookups;
var Token: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FGroups.Clear; FCompanies.Clear; FEstablishments.Clear;
    ShowStatus('Entre na tela Acesso para consultar os cadastros.');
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
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      FLookups.Fill(ComboCompanyGroup, (TJSONObject(AResult).GetValue('groups') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FLookups.Fill(ComboEstablishmentCompany, (TJSONObject(AResult).GetValue('companies') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      PageControlMainChange(nil);
    end);
end;

procedure TOrganizationFrame.PageControlMainChange(Sender: TObject);
begin
  ControllerAt(PageControlMain.ActivePageIndex).Refresh;
end;

procedure TOrganizationFrame.ButtonNewClick(Sender: TObject);
begin
  Controller(Sender).NewRecord;
end;

procedure TOrganizationFrame.ButtonSaveClick(Sender: TObject);
begin
  Controller(Sender).Save;
end;

procedure TOrganizationFrame.ButtonCancelClick(Sender: TObject);
begin
  Controller(Sender).Cancel;
end;

procedure TOrganizationFrame.ButtonRefreshClick(Sender: TObject);
begin
  Controller(Sender).Refresh;
end;

procedure TOrganizationFrame.EditSearchKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    Controller(Sender).Refresh;
  end;
end;

procedure TOrganizationFrame.ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected then Controller(Sender).SelectionChanged;
end;

end.
