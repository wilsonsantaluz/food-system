unit RhemAliceFood.Desktop.Customers.Frame;

// Tela "Clientes" (Gestão): cadastro administrativo da empresa, compartilhado pelas filiais.
// Consulta com grid maximizado; o editor embutido só aparece em Novo/Editar e ocupa a área da
// consulta (desktop-crud-lifecycle.md). Usa os recursos declarativos /customers e
// /customer-addresses: CPF/CNPJ é normalizado para dígitos, validado e único na empresa.
// Valores monetários aparecem em reais e trafegam em centavos. O Desktop não acessa o banco.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Customers.Gateway, RhemAliceFood.Desktop.Customers.Controller,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TCustomersFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonHeaderNew: TRhemButton;
    ListArea: TRhemCard;
    Toolbar: TRhemCard;
    SearchCustomer: TRhemSearchBox;
    StatusCustomer: TRhemTabBar;
    ButtonRefresh: TRhemButton;
    ButtonDelete: TRhemButton;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    PagerCustomer: TRhemPagination;
    GridCustomer: TRhemDataGrid;
    Editor: TRhemCard;
    EditorColumns: TRhemCard;
    PersonalColumn: TRhemCard;
    PersonalCard: TRhemCard;
    FieldName: TRhemFormField;
    EditName: TEdit;
    FieldDocument: TRhemFormField;
    EditDocument: TEdit;
    CheckActive: TCheckBox;
    DocumentRow: TRhemCard;
    PhoneRow: TRhemCard;
    FieldPhone: TRhemFormField;
    EditPhone: TEdit;
    FieldPhone2: TRhemFormField;
    EditPhone2: TEdit;
    FieldEmail: TRhemFormField;
    EditEmail: TEdit;
    CreditRow: TRhemCard;
    FieldCredit: TRhemFormField;
    EditCredit: TEdit;
    AddressCard: TRhemCard;
    AddressRow1: TRhemCard;
    FieldZip: TRhemFormField;
    EditZip: TEdit;
    FieldStreet: TRhemFormField;
    EditStreet: TEdit;
    FieldNumber: TRhemFormField;
    EditNumber: TEdit;
    AddressRow2: TRhemCard;
    FieldComplement: TRhemFormField;
    EditComplement: TEdit;
    FieldDistrict: TRhemFormField;
    EditDistrict: TEdit;
    FieldCity: TRhemFormField;
    EditCity: TEdit;
    FieldState: TRhemFormField;
    ComboState: TComboBox;
    AddressRow3: TRhemCard;
    FieldReference: TRhemFormField;
    EditReference: TEdit;
    CheckPrimary: TCheckBox;
    AddressActions: TRhemCard;
    ButtonAddressNew: TRhemButton;
    ButtonAddressSave: TRhemButton;
    ButtonAddressRemove: TRhemButton;
    LabelAddressMessage: TLabel;
    GridAddress: TRhemDataGrid;
    EditorActions: TRhemCard;
    ButtonSave: TRhemButton;
    ButtonCancel: TRhemButton;
    LabelEditorMessage: TLabel;
    procedure ButtonHeaderNewClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonDeleteClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure GridRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure ButtonAddressNewClick(Sender: TObject);
    procedure ButtonAddressSaveClick(Sender: TObject);
    procedure ButtonAddressRemoveClick(Sender: TObject);
    procedure AddressSelectionChanged(Sender: TObject);
    procedure EditDocumentExit(Sender: TObject);
    procedure EditPhoneExit(Sender: TObject);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FCrud: TGridCrudController;
    FController: TCustomersController;
    procedure ShowStatus(const AText: string);
    function ReadForm: TCustomerForm;
    procedure ShowForm(const AForm: TCustomerForm);
    function ReadAddressForm: TAddressRow;
    procedure ShowAddress(const ARow: TAddressRow);
    procedure ClearErrors;
    procedure ClearEditor;
    procedure LoadRow(const ARow: TJSONObject);
    procedure ClearAddress;
    procedure ShowFieldError(const AError: ECustomerField);
    function BuildBody: TJSONObject;
    function NewGateway: ICustomersGateway;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  System.UITypes, RhemAliceFood.UI.Dialog;

const
  StateList: array[0..26] of string = ('AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF', 'ES', 'GO',
    'MA', 'MG', 'MS', 'MT', 'PA', 'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO', 'RR', 'RS', 'SC',
    'SE', 'SP', 'TO');

constructor TCustomersFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TCustomersController.Create(NewTaskRunner,
    function: ICustomersGateway
    begin
      Result := NewGateway;
    end);
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController.OnAddressesLoading := procedure begin GridAddress.ShowLoading('Carregando endere'#231'os...'); end;
  FController.OnAddresses :=
    procedure(ARows: TJSONArray; ASelectId: string)
    begin
      GridAddress.SetRows(ARows);
      if ASelectId <> '' then GridAddress.SelectById(ASelectId);
      LabelAddressMessage.Caption := Format('%d endere'#231'o(s).', [GridAddress.Model.TotalCount]);
    end;
  FController.OnAddressesFailed :=
    procedure(AText: string)
    begin
      GridAddress.ShowError(AText);
      LabelAddressMessage.Caption := AText;
    end;
  FController.OnAddressCleared := procedure begin ClearAddress; end;

  FScreen := TCrudScreen.Create(Self);
  FScreen.HeaderNew := ButtonHeaderNew;
  FScreen.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FCrud := TGridCrudController.Create(Self);
  FCrud.OnEditorState := function: string
    begin
      Result := CaptureEditorState([CheckActive, EditEmail, EditName]) + #0 + CreditState(EditCredit.Text) + #0 +
        OnlyDigits(EditDocument.Text) + #0 + OnlyDigits(EditPhone.Text) + #0 + OnlyDigits(EditPhone2.Text);
    end;
  FCrud.Grid := GridCustomer;
  FCrud.Editor := Editor;
  FCrud.EditorCard := Editor;
  FCrud.SaveButton := ButtonSave;
  FCrud.CancelButton := ButtonCancel;
  FCrud.NewButton := ButtonHeaderNew;
  FCrud.NewTitle := 'Novo cliente';
  FCrud.EditTitle := 'Editar cliente';
  FCrud.ServerSort := False;
  FCrud.ReplaceList := True;
  FCrud.OnPath := function: string
    begin
      if FSession = nil then Result := '' else Result := CustomersPath(FSession.CompanyId);
    end;
  FCrud.OnClear := procedure begin ClearEditor; end;
  FCrud.OnLoad := procedure(ARow: TJSONObject) begin LoadRow(ARow); end;
  FCrud.OnBuild := BuildBody;
  FCrud.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FScreen.Add(0, FCrud, 'Novo cliente', EditName);

  ComboState.Items.Clear;
  for var State in StateList do ComboState.Items.Add(State);
end;

destructor TCustomersFrame.Destroy;
begin
  // O controller espera a chamada em andamento antes de os controles sumirem.
  FreeAndNil(FController);
  inherited;
end;

function TCustomersFrame.NewGateway: ICustomersGateway;
begin
  if (FSession = nil) or (FSession.Token = '') then
    Exit(nil);
  Result := THttpCustomersGateway.Create(FSession.Client, FSession.Token, FSession.CompanyId);
end;

procedure TCustomersFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FCrud.Session := ASession;
end;

procedure TCustomersFrame.SessionChanged;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FCrud.Clear;
    ShowStatus('Entre no sistema para consultar os clientes.');
    Exit;
  end;
  FCrud.Refresh;
end;

procedure TCustomersFrame.ShowStatus(const AText: string);
begin
  LabelMessage.Caption := AText;
  LabelEditorMessage.Caption := AText;
end;

procedure TCustomersFrame.ClearErrors;
begin
  FieldName.ErrorText := '';
  FieldDocument.ErrorText := '';
  FieldCredit.ErrorText := '';
  FieldStreet.ErrorText := '';
  FieldCity.ErrorText := '';
  FieldState.ErrorText := '';
  FieldZip.ErrorText := '';
end;

procedure TCustomersFrame.ShowFieldError(const AError: ECustomerField);
begin
  case AError.Field of
    cfName: FieldName.ErrorText := AError.Hint;
    cfDocument: FieldDocument.ErrorText := AError.Hint;
    cfCredit: FieldCredit.ErrorText := AError.Hint;
    cfStreet: FieldStreet.ErrorText := AError.Hint;
    cfCity: FieldCity.ErrorText := AError.Hint;
    cfState: FieldState.ErrorText := AError.Hint;
    cfZip: FieldZip.ErrorText := AError.Hint;
  end;
end;

function TCustomersFrame.ReadForm: TCustomerForm;
begin
  Result.Name := EditName.Text;
  Result.Document := EditDocument.Text;
  Result.Phone := EditPhone.Text;
  Result.Phone2 := EditPhone2.Text;
  Result.Email := EditEmail.Text;
  Result.Credit := EditCredit.Text;
  Result.Active := CheckActive.Checked;
end;

procedure TCustomersFrame.ShowForm(const AForm: TCustomerForm);
begin
  EditName.Text := AForm.Name;
  EditDocument.Text := AForm.Document;
  EditPhone.Text := AForm.Phone;
  EditPhone2.Text := AForm.Phone2;
  EditEmail.Text := AForm.Email;
  EditCredit.Text := AForm.Credit;
  CheckActive.Checked := AForm.Active;
end;

procedure TCustomersFrame.ClearEditor;
var
  Empty: TCustomerForm;
begin
  FController.NewCustomer;
  Empty := Default(TCustomerForm);
  Empty.Active := True;
  ShowForm(Empty);
  ClearErrors;
  AddressCard.Enabled := False;
  ClearAddress;
  GridAddress.ClearRows;
  LabelAddressMessage.Caption := 'Salve o cliente antes de incluir endere'#231'os.';
end;

procedure TCustomersFrame.LoadRow(const ARow: TJSONObject);
begin
  if ARow = nil then Exit;
  ShowForm(FController.LoadCustomer(ARow));
  ClearErrors;
  AddressCard.Enabled := True;
  ClearAddress;
  FController.LoadAddresses;
end;

function TCustomersFrame.ReadAddressForm: TAddressRow;
begin
  Result := Default(TAddressRow);
  Result.ZipCode := EditZip.Text;
  Result.Street := EditStreet.Text;
  Result.Number := EditNumber.Text;
  Result.Complement := EditComplement.Text;
  Result.District := EditDistrict.Text;
  Result.City := EditCity.Text;
  if ComboState.ItemIndex >= 0 then Result.State := ComboState.Items[ComboState.ItemIndex];
  Result.Reference := EditReference.Text;
  Result.IsPrimary := CheckPrimary.Checked;
end;

procedure TCustomersFrame.ShowAddress(const ARow: TAddressRow);
begin
  EditZip.Text := ARow.ZipCode;
  EditStreet.Text := ARow.Street;
  EditNumber.Text := ARow.Number;
  EditComplement.Text := ARow.Complement;
  EditDistrict.Text := ARow.District;
  EditCity.Text := ARow.City;
  ComboState.ItemIndex := ComboState.Items.IndexOf(ARow.State);
  EditReference.Text := ARow.Reference;
  CheckPrimary.Checked := ARow.IsPrimary;
end;

procedure TCustomersFrame.ClearAddress;
begin
  FController.NewAddress;
  ShowAddress(Default(TAddressRow));
  ClearErrors;
  LabelAddressMessage.Caption := 'Selecione um endere'#231'o ou clique em Novo endere'#231'o.';
end;

function TCustomersFrame.BuildBody: TJSONObject;
begin
  ClearErrors;
  try
    Result := FController.BuildBody(ReadForm);
  except
    on E: ECustomerField do
    begin
      ShowFieldError(E);
      raise EInputError.Create(E.Message);
    end;
  end;
end;

procedure TCustomersFrame.ButtonHeaderNewClick(Sender: TObject);
begin
  FScreen.NewRecord;
end;

procedure TCustomersFrame.ButtonSaveClick(Sender: TObject);
begin
  FScreen.Save(Sender);
end;

procedure TCustomersFrame.ButtonCancelClick(Sender: TObject);
begin
  FScreen.Cancel(Sender);
end;

procedure TCustomersFrame.ButtonRefreshClick(Sender: TObject);
begin
  FCrud.Refresh;
end;

procedure TCustomersFrame.ButtonDeleteClick(Sender: TObject);
var
  Row: TJSONObject;
begin
  Row := GridCustomer.FocusedRow;
  if Row = nil then
  begin
    ShowStatus('Selecione o cliente a excluir.');
    Exit;
  end;
  if not TRhemDialog.Confirm('Excluir cliente',
    'Excluir definitivamente o cliente "' + ParseCustomer(Row).Name + '"?' + sLineBreak + sLineBreak +
    'Clientes com fiado, comandas, endere'#231'os ou hist'#243'rico s'#227'o protegidos: use Inativar.',
    rdkError, 'Excluir', 'Cancelar') then Exit;
  FCrud.Delete(Row);
end;

procedure TCustomersFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  FScreen.Edit(Sender);
end;

procedure TCustomersFrame.AddressSelectionChanged(Sender: TObject);
begin
  if GridAddress.FocusedRow = nil then Exit;
  ShowAddress(FController.SelectAddress(GridAddress.FocusedRow));
  ClearErrors;
  LabelAddressMessage.Caption := 'Endere'#231'o selecionado para edi'#231#227'o.';
end;

procedure TCustomersFrame.ButtonAddressNewClick(Sender: TObject);
begin
  if not FController.HasCustomer then
  begin
    ShowStatus('Salve o cliente antes de incluir endere'#231'os.');
    Exit;
  end;
  ClearAddress;
  if EditStreet.CanFocus then EditStreet.SetFocus;
  LabelAddressMessage.Caption := 'Novo endere'#231'o: preencha os campos e clique em Salvar endere'#231'o.';
end;

procedure TCustomersFrame.ButtonAddressSaveClick(Sender: TObject);
begin
  ClearErrors;
  try
    FController.SaveAddress(ReadAddressForm);
  except
    on E: ECustomerField do
    begin
      ShowFieldError(E);
      ShowStatus(E.Message);
    end;
  end;
end;

procedure TCustomersFrame.ButtonAddressRemoveClick(Sender: TObject);
var
  Target: TAddressRow;
begin
  Target := FController.Address;
  if GridAddress.FocusedRow <> nil then Target := ParseAddress(GridAddress.FocusedRow);
  if Target.Id = '' then
  begin
    ShowStatus('Selecione o endere'#231'o a remover.');
    Exit;
  end;
  if not TRhemDialog.Confirm('Remover endere'#231'o', 'Remover o endere'#231'o selecionado?', rdkWarning,
    'Remover', 'Cancelar') then Exit;
  FController.RemoveAddress(Target.Id, Target.Version);
end;

procedure TCustomersFrame.EditDocumentExit(Sender: TObject);
begin
  EditDocument.Text := FormatDocument(OnlyDigits(EditDocument.Text));
end;

procedure TCustomersFrame.EditPhoneExit(Sender: TObject);
var
  Edit: TEdit;
begin
  Edit := Sender as TEdit;
  Edit.Text := FormatPhone(OnlyDigits(Edit.Text));
end;

procedure TCustomersFrame.EditorChanged(Sender: TObject);
begin
  if FCrud <> nil then FCrud.UpdateActions;
end;

end.
