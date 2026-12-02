unit RhemAliceFood.Desktop.Customers;

// Fase 9.9: cadastro administrativo de clientes (empresa) em modal. Reutiliza os recursos
// declarativos /customers e /customer-addresses: CPF/CNPJ é normalizado para dígitos, validado
// pelo servidor e único na empresa; clientes sem CPF e a conta-corrente/fiado são preservados.
// O Desktop não acessa o banco.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.NetEncoding, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud, RhemAliceFood.UI.Theme,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TCustomersForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    Toolbar: TRhemCard;
    SearchCustomer: TRhemSearchBox;
    StatusCustomer: TRhemTabBar;
    ButtonNew: TRhemButton;
    ButtonDelete: TRhemButton;
    ButtonRefresh: TRhemButton;
    GridCustomer: TRhemDataGrid;
    Editor: TRhemCard;
    FieldName: TRhemFormField;
    EditName: TEdit;
    FieldDocument: TRhemFormField;
    EditDocument: TEdit;
    FieldPhone: TRhemFormField;
    EditPhone: TEdit;
    FieldPhone2: TRhemFormField;
    EditPhone2: TEdit;
    FieldCredit: TRhemFormField;
    EditCredit: TEdit;
    CheckActive: TCheckBox;
    AddressCard: TRhemCard;
    GridAddress: TRhemDataGrid;
    ButtonAddressAdd: TRhemButton;
    ButtonAddressRemove: TRhemButton;
    EditorActions: TRhemCard;
    ButtonSave: TRhemButton;
    ButtonCancel: TRhemButton;
    LabelMessage: TLabel;
    procedure FormShow(Sender: TObject);
    procedure ButtonNewClick(Sender: TObject);
    procedure ButtonDeleteClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure StatusChange(Sender: TObject);
    procedure GridRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure ButtonAddressAddClick(Sender: TObject);
    procedure ButtonAddressRemoveClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner: TApiRunner;
    FId: string;
    FVersion: Integer;
    // Campos sem editor nesta tela, preservados no PUT (o recurso substitui todos os campos).
    FEmail, FNote: string;
    procedure Load;
    procedure LoadRow(const ARow: TJSONObject);
    procedure ClearEditor;
    function BasePath: string;
    function BuildBody: TJSONObject;
    procedure LoadAddresses;
  public
    constructor Create(AOwner: TComponent); override;
    class procedure Execute(const ASession: TDesktopSession);
  end;

implementation

{$R *.dfm}

uses
  Vcl.Dialogs, Vcl.ExtCtrls;

constructor TCustomersForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
end;

class procedure TCustomersForm.Execute(const ASession: TDesktopSession);
var
  Form: TCustomersForm;
begin
  if (ASession = nil) or (ASession.Token = '') then Exit;
  Form := TCustomersForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

function TCustomersForm.BasePath: string;
begin
  Result := '/v1/companies/' + FSession.CompanyId;
end;

procedure TCustomersForm.FormShow(Sender: TObject);
begin
  if FSession <> nil then
    Load;
end;

procedure TCustomersForm.ClearEditor;
begin
  FId := '';
  FVersion := 0;
  EditName.Clear;
  EditDocument.Clear;
  EditPhone.Clear;
  EditPhone2.Clear;
  EditCredit.Clear;
  FEmail := '';
  FNote := '';
  CheckActive.Checked := True;
  GridAddress.ClearRows;
  Editor.Title := 'Novo cliente';
  Editor.Description := 'CPF/CNPJ é opcional; clientes sem documento continuam válidos.';
  FieldName.ErrorText := '';
  FieldDocument.ErrorText := '';
end;

procedure TCustomersForm.Load;
var
  Token, Path: string;
  Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := BasePath + '/customers?page_size=100';
  if Trim(SearchCustomer.Text) <> '' then
    Path := Path + '&q=' + TNetEncoding.URL.Encode(Trim(SearchCustomer.Text));
  case StatusCustomer.TabIndex of
    1: Path := Path + '&active=true';
    2: Path := Path + '&active=false';
  end;
  GridCustomer.ShowLoading;
  LabelMessage.Caption := 'Consultando clientes...';
  if not FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        GridCustomer.ShowError(AError);
        LabelMessage.Caption := AError;
        Exit;
      end;
      GridCustomer.SetRows(TJSONObject(AResult).GetValue('data') as TJSONArray);
      LabelMessage.Caption := Format('%d cliente(s).', [GridCustomer.Model.TotalCount]);
      if GridCustomer.FocusedRow <> nil then LoadRow(GridCustomer.FocusedRow)
      else ClearEditor;
    end) then
    LabelMessage.Caption := 'Aguarde a operação em andamento.';
end;

procedure TCustomersForm.LoadRow(const ARow: TJSONObject);
begin
  if ARow = nil then Exit;
  FId := JsonText(ARow, 'id');
  FVersion := JsonInt(ARow, 'version');
  EditName.Text := JsonText(ARow, 'name');
  EditDocument.Text := JsonText(ARow, 'document');
  EditPhone.Text := JsonText(ARow, 'phone');
  EditPhone2.Text := JsonText(ARow, 'phone2');
  FEmail := JsonText(ARow, 'email');
  FNote := JsonText(ARow, 'note');
  EditCredit.Text := JsonInt(ARow, 'credit_limit_cents').ToString;
  CheckActive.Checked := JsonBool(ARow, 'active');
  Editor.Title := 'Dados do cliente';
  Editor.Description := 'Alterações valem para o fiado e futuras compras.';
  LoadAddresses;
end;

procedure TCustomersForm.LoadAddresses;
var
  Token, Path: string;
  Client: TApiClient;
begin
  if (FId = '') or (FSession = nil) then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := BasePath + '/customer-addresses?page_size=100&customer_id=' + FId;
  GridAddress.ShowLoading;
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then GridAddress.ShowError(AError)
      else GridAddress.SetRows(TJSONObject(AResult).GetValue('data') as TJSONArray);
    end);
end;

function TCustomersForm.BuildBody: TJSONObject;

  function DigitsOnly(const AText: string): string;
  var C: Char;
  begin
    Result := '';
    for C in AText do
      if CharInSet(C, ['0'..'9']) then Result := Result + C;
  end;

var
  Document: string;
  Credit: Int64;
begin
  FieldName.ErrorText := '';
  FieldDocument.ErrorText := '';
  if Trim(EditName.Text) = '' then
  begin
    FieldName.ErrorText := 'Informe o nome do cliente.';
    raise EInputError.Create('Informe o nome do cliente.');
  end;
  Document := DigitsOnly(EditDocument.Text);
  if (Document <> '') and not (Length(Document) in [11, 14]) then
  begin
    FieldDocument.ErrorText := 'CPF (11) ou CNPJ (14) com dígitos.';
    raise EInputError.Create('CPF/CNPJ inválido.');
  end;
  Credit := 0;
  if Trim(EditCredit.Text) <> '' then
    if not TryStrToInt64(Trim(EditCredit.Text), Credit) or (Credit < 0) then
      raise EInputError.Create('Limite de fiado inválido (centavos).');
  Result := TJSONObject.Create;
  try
    Result.AddPair('name', Trim(EditName.Text));
    Result.AddPair('document', Document);
    Result.AddPair('phone', DigitsOnly(EditPhone.Text));
    Result.AddPair('phone2', DigitsOnly(EditPhone2.Text));
    Result.AddPair('email', FEmail);
    Result.AddPair('note', FNote);
    Result.AddPair('credit_limit_cents', TJSONNumber.Create(Credit));
    Result.AddPair('active', TJSONBool.Create(CheckActive.Checked or (FId = '')));
  except
    Result.Free;
    raise;
  end;
end;

procedure TCustomersForm.ButtonSaveClick(Sender: TObject);
var
  Body: TJSONObject;
  Json, ItemPath, Id: string;
  Version: Integer;
  Token: string;
  Client: TApiClient;
begin
  try
    Body := BuildBody;
  except
    on E: EInputError do
    begin
      LabelMessage.Caption := E.Message;
      Exit;
    end;
  end;
  try
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  Id := FId;
  Version := FVersion;
  ItemPath := BasePath + '/customers';
  Token := FSession.Token;
  Client := FSession.Client;
  if not FRunner.Run(
    function: TJSONValue
    begin
      if Id = '' then Result := Client.Post(Token, ItemPath, Json)
      else Result := Client.Put(Token, ItemPath + '/' + Id, Json, Version);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        if Pos('duplicate', AError) > 0 then
          LabelMessage.Caption := 'CPF/CNPJ já cadastrado nesta empresa. Consulte o cliente existente.'
        else
          LabelMessage.Caption := 'Não foi salvo: ' + AError;
        Exit;
      end;
      LabelMessage.Caption := 'Cliente salvo.';
      Load;
    end) then
    LabelMessage.Caption := 'Aguarde a operação em andamento.';
end;

procedure TCustomersForm.ButtonCancelClick(Sender: TObject);
begin
  if GridCustomer.FocusedRow <> nil then LoadRow(GridCustomer.FocusedRow)
  else ClearEditor;
end;

procedure TCustomersForm.ButtonNewClick(Sender: TObject);
begin
  GridCustomer.ClearSelection;
  ClearEditor;
  if EditName.CanFocus then EditName.SetFocus;
end;

procedure TCustomersForm.ButtonDeleteClick(Sender: TObject);
var
  Row: TJSONObject;
  Token, Id: string;
  Version: Integer;
  Client: TApiClient;
begin
  Row := GridCustomer.FocusedRow;
  if (Row = nil) or (FId = '') then Exit;
  Id := FId;
  Version := FVersion;
  if MessageDlg('Excluir definitivamente o cliente "' + JsonText(Row, 'name') + '"?' + sLineBreak + sLineBreak +
    'A ação não pode ser desfeita. Clientes com fiado, comandas, endereços ou histórico são protegidos: ' +
    'use Inativar.', mtWarning, [mbYes, mbNo], 0) <> mrYes then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  FRunner.Run(
    function: TJSONValue
    begin
      Client.DeleteWithVersion(Token, BasePath + '/customers/' + Id, Version);
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
        LabelMessage.Caption := 'Cliente não excluído: ' + AError + '. Use Inativar para preservar o histórico.'
      else
      begin
        LabelMessage.Caption := 'Cliente excluído.';
        Load;
      end;
    end);
end;

procedure TCustomersForm.ButtonRefreshClick(Sender: TObject);
begin
  Load;
end;

procedure TCustomersForm.SearchChange(Sender: TObject);
begin
  Load;
end;

procedure TCustomersForm.StatusChange(Sender: TObject);
begin
  Load;
end;

procedure TCustomersForm.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  LoadRow(ARow);
  if EditName.CanFocus then EditName.SetFocus;
end;

procedure TCustomersForm.ButtonAddressAddClick(Sender: TObject);
var
  Street, City, State, Zip, Number: string;
  Body: TJSONObject;
  Json, Token: string;
  Client: TApiClient;
  Id: string;
begin
  if FId = '' then
  begin
    LabelMessage.Caption := 'Salve o cliente antes de incluir endereços.';
    Exit;
  end;
  Street := '';
  City := '';
  State := '';
  Zip := '';
  Number := '';
  if not InputQuery('Novo endereço', 'Rua/avenida:', Street) or (Trim(Street) = '') then Exit;
  if not InputQuery('Novo endereço', 'Número (opcional):', Number) then Exit;
  if not InputQuery('Novo endereço', 'Cidade:', City) or (Trim(City) = '') then Exit;
  if not InputQuery('Novo endereço', 'UF (ex.: SP):', State) or (Length(Trim(State)) <> 2) then Exit;
  if not InputQuery('Novo endereço', 'CEP (8 dígitos, opcional):', Zip) then Exit;
  Body := TJSONObject.Create;
  try
    Body.AddPair('customer_id', FId);
    Body.AddPair('street', Trim(Street));
    Body.AddPair('number', Trim(Number));
    Body.AddPair('city', Trim(City));
    Body.AddPair('state', UpperCase(Trim(State)));
    Body.AddPair('zip_code', StringReplace(Zip, '-', '', [rfReplaceAll]));
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  Id := FId;
  Token := FSession.Token;
  Client := FSession.Client;
  FRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, BasePath + '/customer-addresses', Json); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then LabelMessage.Caption := 'Endereço não incluído: ' + AError
      else
      begin
        LabelMessage.Caption := 'Endereço incluído.';
        LoadAddresses;
      end;
    end);
end;

procedure TCustomersForm.ButtonAddressRemoveClick(Sender: TObject);
var
  Row: TJSONObject;
  Token: string;
  Client: TApiClient;
begin
  Row := GridAddress.FocusedRow;
  if Row = nil then Exit;
  if MessageDlg('Remover o endereço selecionado?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  FRunner.Run(
    function: TJSONValue
    begin
      Client.DeleteWithVersion(Token, BasePath + '/customer-addresses/' + JsonText(Row, 'id'),
        JsonInt(Row, 'version'));
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then LabelMessage.Caption := 'Endereço não removido: ' + AError
      else
      begin
        LabelMessage.Caption := 'Endereço removido.';
        LoadAddresses;
      end;
    end);
end;

end.
