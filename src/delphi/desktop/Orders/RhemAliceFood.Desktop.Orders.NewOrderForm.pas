unit RhemAliceFood.Desktop.Orders.NewOrderForm;

// Modal "Novo pedido": tipo (salão, balcão, retirada, entrega), mesa, cliente pesquisado numa
// grade (nome ou telefone), endereço e região de entrega, observação. Devolve o corpo do
// POST .../orders; quem chama envia. Layout no .dfm.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    FRunner, FAddressRunner: TApiRunner;
    FTables, FZones, FAddresses: TStringList;
    FCustomerId: string;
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
  System.NetEncoding;

const
  Channels: array[0..3] of string = ('salon', 'counter', 'pickup', 'delivery');

constructor TNewOrderForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FAddressRunner := TApiRunner.Create(Self);
  FTables := TStringList.Create;
  FZones := TStringList.Create;
  FAddresses := TStringList.Create;
end;

destructor TNewOrderForm.Destroy;
begin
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
var
  Token, Path: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/companies/' + FSession.CompanyId + '/customers?page_size=50&active=true&q=' +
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

procedure TNewOrderForm.GridCustomersSelectionChanged(Sender: TObject);
var
  Row: TJSONObject;
  Token, Path: string;
  Client: TApiClient;
begin
  Row := GridCustomers.FocusedRow;
  if Row = nil then
    FCustomerId := ''
  else
    FCustomerId := JsonText(Row, 'id');
  FAddresses.Clear;
  Fill(ComboAddress, FAddresses);
  if FCustomerId = '' then
  begin
    LabelMessage.Caption := '';
    Exit;
  end;
  LabelMessage.Caption := 'Cliente: ' + JsonText(Row, 'name');
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/companies/' + FSession.CompanyId + '/customer-addresses?page_size=50&active=true&customer_id=' +
    FCustomerId;
  FAddressRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Item: TJSONValue;
      Data: TJSONValue;
      Line: TJSONObject;
    begin
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      FAddresses.Clear;
      Data := (AResult as TJSONObject).GetValue('data');
      if Data is TJSONArray then
        for Item in TJSONArray(Data) do
        begin
          Line := Item as TJSONObject;
          FAddresses.AddPair(JsonText(Line, 'id'), JsonText(Line, 'street') + ', ' + JsonText(Line, 'number') +
            ' - ' + JsonText(Line, 'district'));
        end;
      Fill(ComboAddress, FAddresses);
    end);
end;

procedure TNewOrderForm.ButtonCreateClick(Sender: TObject);
var
  Body: TJSONObject;
  Id: string;
begin
  if (Channel = 'salon') and (Selected(ComboTable, FTables) = '') then
  begin
    FieldTable.ErrorText := 'Escolha a mesa.';
    Exit;
  end;
  FieldTable.ErrorText := '';
  Body := TJSONObject.Create;
  try
    Body.AddPair('channel', Channel);
    if Channel = 'salon' then
      Body.AddPair('table_id', Selected(ComboTable, FTables));
    if FCustomerId <> '' then
      Body.AddPair('customer_id', FCustomerId);
    if Channel = 'delivery' then
    begin
      Id := Selected(ComboAddress, FAddresses);
      if Id <> '' then
        Body.AddPair('address_id', Id);
      Id := Selected(ComboZone, FZones);
      if Id <> '' then
        Body.AddPair('delivery_zone_id', Id);
    end;
    if Trim(EditNote.Text) <> '' then
      Body.AddPair('note', Trim(EditNote.Text));
    if CheckFinishOnPayment.Visible and CheckFinishOnPayment.Checked then
      Body.AddPair('finish_on_payment', TJSONBool.Create(True));
    FBody := Body.ToJSON;
  finally
    Body.Free;
  end;
  ModalResult := mrOk;
end;

end.
