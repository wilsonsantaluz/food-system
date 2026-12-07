unit RhemAliceFood.Desktop.Customers.Frame;

// Tela "Clientes" (Gestão): cadastro administrativo da empresa, compartilhado pelas filiais.
// Consulta com grid maximizado; o editor embutido só aparece em Novo/Editar e ocupa a área da
// consulta (desktop-crud-lifecycle.md). Usa os recursos declarativos /customers e
// /customer-addresses: CPF/CNPJ é normalizado para dígitos, validado e único na empresa.
// Valores monetários aparecem em reais e trafegam em centavos. O Desktop não acessa o banco.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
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
    FController: TGridCrudController;
    FAddressRunner: TApiRunner;
    FId: string;
    FVersion: Integer;
    FNote: string;
    FAddressId: string;
    FAddressVersion: Integer;
    FAddressCustomerId: string;
    procedure ShowStatus(const AText: string);
    procedure ClearEditor;
    procedure LoadRow(const ARow: TJSONObject);
    procedure LoadAddresses(const ASelectId: string = '');
    procedure ClearAddress;
    function BuildBody: TJSONObject;
    function BuildAddressBody: TJSONObject;
    function BasePath: string;
  public
    constructor Create(AOwner: TComponent); override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  System.Math, System.NetEncoding, System.UITypes, Vcl.Dialogs, RhemAliceFood.UI.Dialog;

var
  BrFormat: TFormatSettings;
  StateList: array[0..26] of string = ('AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF', 'ES', 'GO',
    'MA', 'MG', 'MS', 'MT', 'PA', 'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO', 'RR', 'RS', 'SC',
    'SE', 'SP', 'TO');

function OnlyDigits(const AText: string): string;
var C: Char;
begin
  Result := '';
  for C in AText do
    if CharInSet(C, ['0'..'9']) then Result := Result + C;
end;

function FormatDocument(const ADigits: string): string;
begin
  Result := ADigits;
  if Length(ADigits) = 11 then
    Result := Copy(ADigits, 1, 3) + '.' + Copy(ADigits, 4, 3) + '.' + Copy(ADigits, 7, 3) + '-' +
      Copy(ADigits, 10, 2)
  else if Length(ADigits) = 14 then
    Result := Copy(ADigits, 1, 2) + '.' + Copy(ADigits, 3, 3) + '.' + Copy(ADigits, 6, 3) + '/' +
      Copy(ADigits, 9, 4) + '-' + Copy(ADigits, 13, 2);
end;

function FormatPhone(const ADigits: string): string;
begin
  Result := ADigits;
  if Length(ADigits) = 10 then
    Result := '(' + Copy(ADigits, 1, 2) + ') ' + Copy(ADigits, 3, 4) + '-' + Copy(ADigits, 7, 4)
  else if Length(ADigits) = 11 then
    Result := '(' + Copy(ADigits, 1, 2) + ') ' + Copy(ADigits, 3, 5) + '-' + Copy(ADigits, 7, 4);
end;

function ReaisText(const ACents: Int64): string;
begin
  Result := FormatFloat('#,##0.00', ACents / 100, BrFormat);
end;

// Campos opcionais de texto/dígitos vão como null quando vazios: o contrato declarativo recusa
// string vazia, mas aceita null para "não informado".
procedure AddOptionalText(const AObject: TJSONObject; const AName, AValue: string);
begin
  if Trim(AValue) = '' then AObject.AddPair(AName, TJSONNull.Create)
  else AObject.AddPair(AName, Trim(AValue));
end;

function ParseReais(const AText: string; out ACents: Int64): Boolean;
var
  S: string;
  Value: Double;
  DotPos, I: Integer;
begin
  ACents := 0;
  S := StringReplace(Trim(AText), 'R$', '', [rfReplaceAll, rfIgnoreCase]);
  S := StringReplace(S, ' ', '', [rfReplaceAll]);
  if Pos(',', S) > 0 then
    S := StringReplace(S, '.', '', [rfReplaceAll])
  else
  begin
    // "1.000" (milhar sem centavos) não deve virar R$ 1,00.
    DotPos := LastDelimiter('.', S);
    if (DotPos > 0) and (Length(S) - DotPos = 3) then
      for I := Length(S) downto 1 do
        if S[I] = '.' then Delete(S, I, 1);
  end;
  S := StringReplace(S, ',', '.', [rfReplaceAll]);
  Result := TryStrToFloat(S, Value, TFormatSettings.Invariant) and (Value >= 0);
  if Result then ACents := Round(Value * 100);
end;

constructor TCustomersFrame.Create(AOwner: TComponent);
begin
  inherited;
  FAddressRunner := TApiRunner.Create(Self);
  FScreen := TCrudScreen.Create(Self);
  FScreen.HeaderNew := ButtonHeaderNew;
  FScreen.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController := TGridCrudController.Create(Self);
  FController.OnEditorState := function: string
    var Cents: Int64; Credit: string;
    begin
      if Trim(EditCredit.Text) = '' then Credit := '0'
      else if ParseReais(EditCredit.Text, Cents) then Credit := IntToStr(Cents)
      else Credit := Trim(EditCredit.Text);
      Result := CaptureEditorState([CheckActive, EditEmail, EditName]) + #0 + Credit + #0 +
        OnlyDigits(EditDocument.Text) + #0 + OnlyDigits(EditPhone.Text) + #0 + OnlyDigits(EditPhone2.Text);
    end;
  FController.Grid := GridCustomer;
  FController.Editor := Editor;
  FController.EditorCard := Editor;
  FController.SaveButton := ButtonSave;
  FController.CancelButton := ButtonCancel;
  FController.NewButton := ButtonHeaderNew;
  FController.NewTitle := 'Novo cliente';
  FController.EditTitle := 'Editar cliente';
  FController.ServerSort := False;
  FController.ReplaceList := True;
  FController.OnPath := function: string
    begin
      if (FSession = nil) or (FSession.CompanyId = '') then Result := ''
      else Result := '/v1/companies/' + FSession.CompanyId + '/customers';
    end;
  FController.OnClear := procedure begin ClearEditor; end;
  FController.OnLoad := procedure(ARow: TJSONObject) begin LoadRow(ARow); end;
  FController.OnBuild := BuildBody;
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FScreen.Add(0, FController, 'Novo cliente', EditName);

  ComboState.Items.Clear;
  for var State in StateList do ComboState.Items.Add(State);

  BrFormat := TFormatSettings.Create('pt_BR');
  BrFormat.ThousandSeparator := '.';
  BrFormat.DecimalSeparator := ',';
end;

function TCustomersFrame.BasePath: string;
begin
  if (FSession = nil) or (FSession.CompanyId = '') then Exit('');
  Result := '/v1/companies/' + FSession.CompanyId;
end;

procedure TCustomersFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FController.Session := ASession;
end;

procedure TCustomersFrame.SessionChanged;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FController.Clear;
    ShowStatus('Entre no sistema para consultar os clientes.');
    Exit;
  end;
  FController.Refresh;
end;

procedure TCustomersFrame.ShowStatus(const AText: string);
begin
  LabelMessage.Caption := AText;
  LabelEditorMessage.Caption := AText;
end;

procedure TCustomersFrame.ClearEditor;
begin
  FId := '';
  FVersion := 0;
  FNote := '';
  EditName.Clear;
  EditDocument.Clear;
  EditPhone.Clear;
  EditPhone2.Clear;
  EditEmail.Clear;
  EditCredit.Clear;
  CheckActive.Checked := True;
  FieldName.ErrorText := '';
  FieldDocument.ErrorText := '';
  FieldCredit.ErrorText := '';
  AddressCard.Enabled := False;
  ClearAddress;
  GridAddress.ClearRows;
  LabelAddressMessage.Caption := 'Salve o cliente antes de incluir endere'#231'os.';
end;

procedure TCustomersFrame.LoadRow(const ARow: TJSONObject);
begin
  if ARow = nil then Exit;
  FId := JsonText(ARow, 'id');
  FVersion := JsonInt(ARow, 'version');
  EditName.Text := JsonText(ARow, 'name');
  EditDocument.Text := FormatDocument(JsonText(ARow, 'document'));
  EditPhone.Text := FormatPhone(JsonText(ARow, 'phone'));
  EditPhone2.Text := FormatPhone(JsonText(ARow, 'phone2'));
  EditEmail.Text := JsonText(ARow, 'email');
  FNote := JsonText(ARow, 'note');
  EditCredit.Text := ReaisText(JsonInt(ARow, 'credit_limit_cents'));
  CheckActive.Checked := JsonBool(ARow, 'active');
  FieldName.ErrorText := '';
  FieldDocument.ErrorText := '';
  FieldCredit.ErrorText := '';
  AddressCard.Enabled := True;
  ClearAddress;
  LoadAddresses;
end;

procedure TCustomersFrame.LoadAddresses(const ASelectId: string);
var
  Token, Path, RequestedId: string;
  Client: TApiClient;
  Selected: string;
begin
  if (FId = '') or (FSession = nil) or (FSession.Token = '') then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  RequestedId := FId;
  Selected := ASelectId;
  if (Selected = '') and (GridAddress.FocusedRow <> nil) then
    Selected := JsonText(GridAddress.FocusedRow, 'id');
  Path := BasePath + '/customer-addresses?page_size=100&customer_id=' + RequestedId;
  GridAddress.ShowLoading('Carregando endere'#231'os...');
  FAddressCustomerId := RequestedId;
  FAddressRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if (RequestedId <> FId) or (RequestedId <> FAddressCustomerId) then Exit;
      if AError <> '' then
      begin
        GridAddress.ShowError(AError);
        LabelAddressMessage.Caption := AError;
        Exit;
      end;
      GridAddress.SetRows(TJSONObject(AResult).GetValue('data') as TJSONArray);
      if Selected <> '' then GridAddress.SelectById(Selected);
      LabelAddressMessage.Caption := Format('%d endere'#231'o(s).',
        [GridAddress.Model.TotalCount]);
    end);
end;

procedure TCustomersFrame.ClearAddress;
begin
  FAddressId := '';
  FAddressVersion := 0;
  EditZip.Clear;
  EditStreet.Clear;
  EditNumber.Clear;
  EditComplement.Clear;
  EditDistrict.Clear;
  EditCity.Clear;
  ComboState.ItemIndex := -1;
  EditReference.Clear;
  CheckPrimary.Checked := False;
  FieldStreet.ErrorText := '';
  FieldCity.ErrorText := '';
  FieldState.ErrorText := '';
  LabelAddressMessage.Caption := 'Selecione um endere'#231'o ou clique em Novo endere'#231'o.';
end;

function TCustomersFrame.BuildBody: TJSONObject;

  function CheckedCredit: Int64;
  begin
    if Trim(EditCredit.Text) = '' then Exit(0);
    if not ParseReais(EditCredit.Text, Result) then
    begin
      FieldCredit.ErrorText := 'Valor em reais inv'#225'lido.';
      raise EInputError.Create('Limite de fiado inv'#225'lido. Informe o valor em reais, por exemplo 250,00.');
    end;
  end;

var
  Document: string;
  Credit: Int64;
begin
  FieldName.ErrorText := '';
  FieldDocument.ErrorText := '';
  FieldCredit.ErrorText := '';
  if Trim(EditName.Text) = '' then
  begin
    FieldName.ErrorText := 'Informe o nome do cliente.';
    raise EInputError.Create('Informe o nome do cliente.');
  end;
  Document := OnlyDigits(EditDocument.Text);
  if (Document <> '') and not (Length(Document) in [11, 14]) then
  begin
    FieldDocument.ErrorText := 'CPF (11 d'#237'gitos) ou CNPJ (14 d'#237'gitos).';
    raise EInputError.Create('CPF/CNPJ inv'#225'lido.');
  end;
  Credit := CheckedCredit;
  Result := TJSONObject.Create;
  try
    Result.AddPair('name', Trim(EditName.Text));
    AddOptionalText(Result, 'document', Document);
    AddOptionalText(Result, 'phone', OnlyDigits(EditPhone.Text));
    AddOptionalText(Result, 'phone2', OnlyDigits(EditPhone2.Text));
    AddOptionalText(Result, 'email', EditEmail.Text);
    AddOptionalText(Result, 'note', FNote);
    Result.AddPair('credit_limit_cents', TJSONNumber.Create(Credit));
    Result.AddPair('active', TJSONBool.Create(CheckActive.Checked or (FId = '')));
  except
    Result.Free;
    raise;
  end;
end;

function TCustomersFrame.BuildAddressBody: TJSONObject;
var
  Street, City, State, Zip: string;
begin
  Street := Trim(EditStreet.Text);
  City := Trim(EditCity.Text);
  State := '';
  if ComboState.ItemIndex >= 0 then State := ComboState.Items[ComboState.ItemIndex];
  Zip := OnlyDigits(EditZip.Text);
  FieldStreet.ErrorText := '';
  FieldCity.ErrorText := '';
  FieldState.ErrorText := '';
  if Street = '' then
  begin
    FieldStreet.ErrorText := 'Informe a rua/avenida.';
    raise EInputError.Create('Informe a rua/avenida do endere'#231'o.');
  end;
  if City = '' then
  begin
    FieldCity.ErrorText := 'Informe a cidade.';
    raise EInputError.Create('Informe a cidade do endere'#231'o.');
  end;
  if State = '' then
  begin
    FieldState.ErrorText := 'Selecione a UF.';
    raise EInputError.Create('Selecione a UF do endere'#231'o.');
  end;
  if (Zip <> '') and (Length(Zip) <> 8) then
  begin
    FieldZip.ErrorText := 'CEP com 8 d'#237'gitos.';
    raise EInputError.Create('CEP inv'#225'lido.');
  end;
  Result := TJSONObject.Create;
  try
    Result.AddPair('customer_id', FId);
    AddOptionalText(Result, 'zip_code', Zip);
    Result.AddPair('street', Street);
    AddOptionalText(Result, 'number', EditNumber.Text);
    AddOptionalText(Result, 'complement', EditComplement.Text);
    AddOptionalText(Result, 'district', EditDistrict.Text);
    Result.AddPair('city', City);
    Result.AddPair('state', State);
    AddOptionalText(Result, 'reference', EditReference.Text);
    Result.AddPair('is_primary', TJSONBool.Create(CheckPrimary.Checked));
  except
    Result.Free;
    raise;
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
  FController.Refresh;
end;

procedure TCustomersFrame.ButtonDeleteClick(Sender: TObject);
var
  Row: TJSONObject;
  Name: string;
begin
  Row := GridCustomer.FocusedRow;
  if Row = nil then
  begin
    ShowStatus('Selecione o cliente a excluir.');
    Exit;
  end;
  Name := JsonText(Row, 'name');
  if not TRhemDialog.Confirm('Excluir cliente',
    'Excluir definitivamente o cliente "' + Name + '"?' + sLineBreak + sLineBreak +
    'Clientes com fiado, comandas, endere'#231'os ou hist'#243'rico s'#227'o protegidos: use Inativar.',
    rdkError, 'Excluir', 'Cancelar') then Exit;
  FController.Delete(Row);
end;

procedure TCustomersFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  FScreen.Edit(Sender);
end;

procedure TCustomersFrame.AddressSelectionChanged(Sender: TObject);
var
  Row: TJSONObject;
  State: string;
begin
  Row := GridAddress.FocusedRow;
  if Row = nil then Exit;
  FAddressId := JsonText(Row, 'id');
  FAddressVersion := JsonInt(Row, 'version');
  EditZip.Text := JsonText(Row, 'zip_code');
  EditStreet.Text := JsonText(Row, 'street');
  EditNumber.Text := JsonText(Row, 'number');
  EditComplement.Text := JsonText(Row, 'complement');
  EditDistrict.Text := JsonText(Row, 'district');
  EditCity.Text := JsonText(Row, 'city');
  State := JsonText(Row, 'state');
  ComboState.ItemIndex := ComboState.Items.IndexOf(State);
  EditReference.Text := JsonText(Row, 'reference');
  CheckPrimary.Checked := JsonBool(Row, 'is_primary');
  FieldStreet.ErrorText := '';
  FieldCity.ErrorText := '';
  FieldState.ErrorText := '';
  LabelAddressMessage.Caption := 'Endere'#231'o selecionado para edi'#231#227'o.';
end;

procedure TCustomersFrame.ButtonAddressNewClick(Sender: TObject);
begin
  if FId = '' then
  begin
    ShowStatus('Salve o cliente antes de incluir endere'#231'os.');
    Exit;
  end;
  ClearAddress;
  if EditStreet.CanFocus then EditStreet.SetFocus;
  LabelAddressMessage.Caption := 'Novo endere'#231'o: preencha os campos e clique em Salvar endere'#231'o.';
end;

procedure TCustomersFrame.ButtonAddressSaveClick(Sender: TObject);
var
  Body: TJSONObject;
  Json, Token, Path: string;
  Id: string;
  Version: Integer;
  Client: TApiClient;
begin
  if FId = '' then
  begin
    ShowStatus('Salve o cliente antes de incluir endere'#231'os.');
    Exit;
  end;
  try
    Body := BuildAddressBody;
  except
    on E: EInputError do
    begin
      ShowStatus(E.Message);
      Exit;
    end;
  end;
  try Json := Body.ToJSON; finally Body.Free; end;
  Id := FAddressId;
  Version := FAddressVersion;
  Path := BasePath + '/customer-addresses';
  Token := FSession.Token;
  Client := FSession.Client;
  if not FAddressRunner.Run(
    function: TJSONValue
    begin
      if Id = '' then Result := Client.Post(Token, Path, Json)
      else Result := Client.Put(Token, Path + '/' + Id, Json, Version);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        ShowStatus('Endere'#231'o n'#227'o salvo: ' + AError);
        Exit;
      end;
      ShowStatus('Endere'#231'o salvo.');
      ClearAddress;
      LoadAddresses(JsonText(TJSONObject(AResult), 'id'));
    end) then
    ShowStatus('Aguarde a opera'#231#227'o em andamento.');
end;

procedure TCustomersFrame.ButtonAddressRemoveClick(Sender: TObject);
var
  Row: TJSONObject;
  Id, Token: string;
  Version: Integer;
  Client: TApiClient;
begin
  Row := GridAddress.FocusedRow;
  if (Row = nil) and (FAddressId = '') then
  begin
    ShowStatus('Selecione o endere'#231'o a remover.');
    Exit;
  end;
  if not TRhemDialog.Confirm('Remover endere'#231'o', 'Remover o endere'#231'o selecionado?', rdkWarning, 'Remover', 'Cancelar') then Exit;
  if Row = nil then
  begin
    Id := FAddressId;
    Version := FAddressVersion;
  end
  else
  begin
    Id := JsonText(Row, 'id');
    Version := JsonInt(Row, 'version');
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  FAddressRunner.Run(
    function: TJSONValue
    begin
      Client.DeleteWithVersion(Token, BasePath + '/customer-addresses/' + Id, Version);
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus('Endere'#231'o n'#227'o removido: ' + AError)
      else
      begin
        ShowStatus('Endere'#231'o removido.');
        ClearAddress;
        LoadAddresses;
      end;
    end);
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
  if FController <> nil then FController.UpdateActions;
end;


end.
