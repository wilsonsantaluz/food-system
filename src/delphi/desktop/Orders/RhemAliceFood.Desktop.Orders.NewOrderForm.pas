unit RhemAliceFood.Desktop.Orders.NewOrderForm;

// Modal "Novo pedido": tipo (salão, balcão, retirada, entrega), mesa, cliente pesquisado numa
// grade (nome ou telefone), endereço e região de entrega, observação. Devolve o corpo do
// POST .../orders; quem chama envia. Layout no .dfm.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Orders.EntryControllers,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TNewOrderForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    OrderRow: TRhemCard;
    FieldChannel: TRhemFormField;
    ComboChannel: TComboBox;
    FieldTable: TRhemFormField;
    ComboTable: TComboBox;
    FieldZone: TRhemFormField;
    ComboZone: TComboBox;
    CustomerCard: TRhemCard;
    SearchCustomers: TRhemSearchBox;
    GridCustomers: TRhemDataGrid;
    DetailsRow: TRhemCard;
    FieldAddress: TRhemFormField;
    ComboAddress: TComboBox;
    FieldNote: TRhemFormField;
    EditNote: TEdit;
    CheckFinishOnPayment: TCheckBox;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonCancel: TRhemButton;
    ButtonCreate: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ComboChannelChange(Sender: TObject);
    procedure SearchCustomersSearch(Sender: TObject);
    procedure GridCustomersSelectionChanged(Sender: TObject);
    procedure ButtonCreateClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TNewOrderController;
    FTables, FZones, FAddresses: TStringList;
    FBody: string;
    function Channel: string;
    procedure Fill(const ACombo: TComboBox; const AList: TStringList);
    function Selected(const ACombo: TComboBox; const AList: TStringList): string;
    procedure UpdateFields;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // ATables/AZones: "id=texto". Devolve o JSON do pedido novo ou '' se cancelado.
    class function Execute(ASession: TDesktopSession; const ATables, AZones: TStringList): string;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.Gateway;

const
  Channels: array[0..3] of string = ('salon', 'counter', 'pickup', 'delivery');

constructor TNewOrderForm.Create(AOwner: TComponent);
begin
  inherited;
  FTables := TStringList.Create;
  FZones := TStringList.Create;
  FAddresses := TStringList.Create;
  FController := TNewOrderController.Create(NewTaskRunner, NewTaskRunner,
    function: IOrdersGateway
    begin
      Result := NewOrdersGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnSearching := procedure begin GridCustomers.ShowLoading('Pesquisando clientes...'); end;
  FController.OnCustomers := procedure(ARows: TJSONArray) begin GridCustomers.SetRows(ARows); end;
  FController.OnSearchFailed := procedure(AText: string) begin GridCustomers.ShowError(AText); end;
  FController.OnAddresses := procedure(ARows: TArray<string>)
    var Row: string;
    begin
      FAddresses.Clear;
      for Row in ARows do FAddresses.Add(Row);
      Fill(ComboAddress, FAddresses);
    end;
end;

destructor TNewOrderForm.Destroy;
begin
  FreeAndNil(FController);
  FTables.Free;
  FZones.Free;
  FAddresses.Free;
  inherited;
end;

class function TNewOrderForm.Execute(ASession: TDesktopSession; const ATables, AZones: TStringList): string;
var
  Form: TNewOrderForm;
begin
  Form := TNewOrderForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.FTables.Assign(ATables);
    Form.FZones.Assign(AZones);
    Form.Fill(Form.ComboTable, Form.FTables);
    Form.Fill(Form.ComboZone, Form.FZones);
    Form.ComboChannel.ItemIndex := 0;
    Form.UpdateFields;
    if Form.ShowModal = mrOk then
      Result := Form.FBody
    else
      Result := '';
  finally
    Form.Free;
  end;
end;

function TNewOrderForm.Channel: string;
begin
  if (ComboChannel.ItemIndex >= 0) and (ComboChannel.ItemIndex <= High(Channels)) then
    Result := Channels[ComboChannel.ItemIndex]
  else
    Result := 'salon';
end;

procedure TNewOrderForm.Fill(const ACombo: TComboBox; const AList: TStringList);
var
  I: Integer;
begin
  ACombo.Items.BeginUpdate;
  try
    ACombo.Items.Clear;
    for I := 0 to AList.Count - 1 do
      ACombo.Items.Add(AList.ValueFromIndex[I]);
  finally
    ACombo.Items.EndUpdate;
  end;
  if ACombo.Items.Count > 0 then
    ACombo.ItemIndex := 0;
end;

function TNewOrderForm.Selected(const ACombo: TComboBox; const AList: TStringList): string;
begin
  if (ACombo.ItemIndex < 0) or (ACombo.ItemIndex >= AList.Count) then
    Result := ''
  else
    Result := AList.Names[ACombo.ItemIndex];
end;

procedure TNewOrderForm.UpdateFields;
begin
  FieldTable.Visible := Channel = 'salon';
  FieldZone.Visible := Channel = 'delivery';
  FieldAddress.Visible := Channel = 'delivery';
  CheckFinishOnPayment.Visible := (Channel = 'pickup') or (Channel = 'delivery');
  if Channel = 'delivery' then
    CustomerCard.Description := 'Entrega exige cliente com endereço. Pesquise por nome ou telefone.'
  else
    CustomerCard.Description := 'Opcional (obrigatório para fiado). Pesquise por nome ou telefone.';
end;

procedure TNewOrderForm.FormShow(Sender: TObject);
begin
  ComboChannel.SetFocus;
end;

procedure TNewOrderForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if Key = VK_F11 then
  begin
    Key := 0;
    ButtonCreateClick(nil);
  end;
end;

procedure TNewOrderForm.ComboChannelChange(Sender: TObject);
begin
  UpdateFields;
end;

procedure TNewOrderForm.SearchCustomersSearch(Sender: TObject);
begin
  FController.Search(SearchCustomers.Text);
end;

procedure TNewOrderForm.GridCustomersSelectionChanged(Sender: TObject);
var
  Row: TJSONObject;
begin
  Row := GridCustomers.FocusedRow;
  if Row = nil then
    FController.SelectCustomer('', '')
  else
    FController.SelectCustomer(JsonText(Row, 'id'), JsonText(Row, 'name'));
end;

procedure TNewOrderForm.ButtonCreateClick(Sender: TObject);
var
  Data: TNewOrderData;
begin
  Data.Channel := Channel;
  Data.TableId := Selected(ComboTable, FTables);
  Data.CustomerId := FController.CustomerId;
  Data.AddressId := Selected(ComboAddress, FAddresses);
  Data.ZoneId := Selected(ComboZone, FZones);
  Data.Note := EditNote.Text;
  Data.FinishOnPayment := CheckFinishOnPayment.Checked;
  FieldTable.ErrorText := '';
  try
    FBody := NewOrderBody(Data);
  except
    on E: EFieldError do
    begin
      FieldTable.ErrorText := E.HintFor('table');
      Exit;
    end;
  end;
  ModalResult := mrOk;
end;

end.
