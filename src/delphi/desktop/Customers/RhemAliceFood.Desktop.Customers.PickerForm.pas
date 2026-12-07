unit RhemAliceFood.Desktop.Customers.PickerForm;

// Modal "Marcar fiado · selecione o cliente" (como no Consumer): pesquisa por nome ou telefone,
// limite de crédito, saldo atual e disponível do cliente escolhido e o total que falta pagar.
// Devolve o cliente; a modal Receber lança o pagamento fiado na API.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Customers.PickerController,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    FController: TCustomerPickerController;
    FCustomerId: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Devolve o id do cliente (ou '' se cancelado). ABalance: quanto falta pagar.
    class function Execute(ASession: TDesktopSession; const ABalance: Int64; const ACustomerId: string): string;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.Gateway;

constructor TCustomerPickerForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TCustomerPickerController.Create(NewTaskRunner, NewTaskRunner,
    function: IOrdersGateway
    begin
      Result := NewOrdersGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnSearching := procedure begin GridCustomers.ShowLoading('Pesquisando clientes...'); end;
  FController.OnCustomers := procedure(ARows: TJSONArray) begin GridCustomers.SetRows(ARows); end;
  FController.OnSearchFailed := procedure(AText: string) begin GridCustomers.ShowError(AText); end;
end;

destructor TCustomerPickerForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

class function TCustomerPickerForm.Execute(ASession: TDesktopSession; const ABalance: Int64;
  const ACustomerId: string): string;
var
  Form: TCustomerPickerForm;
begin
  Form := TCustomerPickerForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.FController.Balance := ABalance;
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
begin
  FController.Search(SearchCustomers.Text);
end;

procedure TCustomerPickerForm.GridCustomersSelectionChanged(Sender: TObject);
var
  Row: TJSONObject;
begin
  Row := GridCustomers.FocusedRow;
  if Row = nil then
    FController.Select('', '')
  else
    FController.Select(JsonText(Row, 'id'), JsonText(Row, 'name'));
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
  if not FController.CanCharge(JsonText(Row, 'id')) then
    Exit;
  FCustomerId := JsonText(Row, 'id');
  ModalResult := mrOk;
end;

end.
