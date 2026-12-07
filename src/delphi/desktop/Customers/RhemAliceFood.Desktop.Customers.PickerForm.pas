unit RhemAliceFood.Desktop.Customers.PickerForm;

// Modal "Marcar fiado · selecione o cliente" (como no Consumer): pesquisa por nome ou telefone,
// limite de crédito, saldo atual e disponível do cliente escolhido e o total que falta pagar.
// Devolve o cliente; a modal Receber lança o pagamento fiado na API.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TCustomerPickerForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    SearchCustomers: TRhemSearchBox;
    GridCustomers: TRhemDataGrid;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonBack: TRhemButton;
    ButtonSelect: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SearchCustomersSearch(Sender: TObject);
    procedure GridCustomersSelectionChanged(Sender: TObject);
    procedure GridCustomersRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure ButtonSelectClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner, FAccountRunner: TApiRunner;
    FBalance, FAvailable: Int64;
    FCustomerId, FAccountId: string;
  public
    constructor Create(AOwner: TComponent); override;
    // Devolve o id do cliente (ou '' se cancelado). ABalance: quanto falta pagar.
    class function Execute(ASession: TDesktopSession; const ABalance: Int64; const ACustomerId: string): string;
  end;

implementation

{$R *.dfm}

uses
  System.NetEncoding;

constructor TCustomerPickerForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FAccountRunner := TApiRunner.Create(Self);
end;

class function TCustomerPickerForm.Execute(ASession: TDesktopSession; const ABalance: Int64;
  const ACustomerId: string): string;
var
  Form: TCustomerPickerForm;
begin
  Form := TCustomerPickerForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.FBalance := ABalance;
    Form.HeaderCard.Description := 'Total faltando: ' + FormatCents(ABalance) +
      '. O valor vai para a conta do cliente (respeitando o limite de crédito).';
    if Form.ShowModal = mrOk then
      Result := Form.FCustomerId
    else
      Result := '';
  finally
    Form.Free;
  end;
end;

procedure TCustomerPickerForm.FormShow(Sender: TObject);
begin
  SearchCustomers.SetFocus;
  SearchCustomersSearch(nil); // primeira lista sem filtro
end;

procedure TCustomerPickerForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if (Key = VK_DOWN) and SearchCustomers.Edit.Focused then
  begin
    Key := 0;
    GridCustomers.SetFocus;
  end;
end;

procedure TCustomerPickerForm.SearchCustomersSearch(Sender: TObject);
var
  Token, Path: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/companies/' + FSession.CompanyId + '/customers?page_size=100&active=true&q=' +
    TNetEncoding.URL.Encode(Trim(SearchCustomers.Text));
  GridCustomers.ShowLoading('Pesquisando clientes...');
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Data: TJSONValue;
    begin
      if AError <> '' then
      begin
        GridCustomers.ShowError(AError);
        Exit;
      end;
      Data := (AResult as TJSONObject).GetValue('data');
      if Data is TJSONArray then
        GridCustomers.SetRows(TJSONArray(Data))
      else
        GridCustomers.ClearRows;
    end);
end;

procedure TCustomerPickerForm.GridCustomersSelectionChanged(Sender: TObject);
var
  Row: TJSONObject;
  Token, Path, Id: string;
  Client: TApiClient;
begin
  Row := GridCustomers.FocusedRow;
  FAccountId := '';
  FAvailable := 0;
  if Row = nil then
  begin
    LabelMessage.Caption := '';
    Exit;
  end;
  Id := JsonText(Row, 'id');
  LabelMessage.Caption := JsonText(Row, 'name') + ': consultando saldo...';
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/companies/' + FSession.CompanyId + '/customers/' + Id + '/account?limit=1';
  FAccountRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Account: TJSONObject;
    begin
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      Account := AResult as TJSONObject;
      FAccountId := Id;
      FAvailable := JsonInt(Account, 'available_cents');
      LabelMessage.Caption := Format('Limite %s · Saldo devedor %s · Disponível %s', [
        FormatCents(JsonInt(Account, 'credit_limit_cents')), FormatCents(JsonInt(Account, 'balance_cents')),
        FormatCents(FAvailable)]);
    end);
end;

procedure TCustomerPickerForm.GridCustomersRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  ButtonSelectClick(nil);
end;

procedure TCustomerPickerForm.ButtonSelectClick(Sender: TObject);
var
  Row: TJSONObject;
begin
  Row := GridCustomers.FocusedRow;
  if Row = nil then
  begin
    LabelMessage.Caption := 'Escolha o cliente na lista.';
    Exit;
  end;
  if (FAccountId = JsonText(Row, 'id')) and (FAvailable < FBalance) then
  begin
    LabelMessage.Caption := 'Limite insuficiente: disponível ' + FormatCents(FAvailable) + ', faltando ' +
      FormatCents(FBalance) + '.';
    Exit;
  end;
  FCustomerId := JsonText(Row, 'id');
  ModalResult := mrOk;
end;

end.
