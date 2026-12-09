unit RhemAliceFood.Desktop.Orders.ItemPickerForm;

// Modal "Lançar item" do pedido (como "Adicionar/Personalizar" do Consumer): pesquisa o
// cardápio do canal numa grade (código, descrição, categoria, preço), mostra os complementos do
// produto escolhido e lança na API. Fica aberta para lançar vários itens seguidos.
// Abas por categoria (como no Consumer). Teclas: digite para pesquisar, setas para escolher,
// Enter/F11 lança, +/- no complemento, Esc fecha.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Orders.EntryControllers,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TItemPickerForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    SearchRow: TRhemCard;
    SearchProducts: TRhemSearchBox;
    FieldQuantity: TRhemFormField;
    EditQuantity: TEdit;
    TabsCategory: TRhemTabBar;
    ProductsCard: TRhemCard;
    GridProducts: TRhemDataGrid;
    OptionsCard: TRhemCard;
    OptionsHeader: TRhemCard;
    ButtonOptionLess: TRhemButton;
    ButtonOptionMore: TRhemButton;
    GridOptions: TRhemDataGrid;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonClose: TRhemButton;
    ButtonAdd: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridProductsSelectionChanged(Sender: TObject);
    procedure GridProductsRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure GridOptionsRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure ButtonOptionMoreClick(Sender: TObject);
    procedure ButtonOptionLessClick(Sender: TObject);
    procedure ButtonAddClick(Sender: TObject);
    procedure TabsCategoryChange(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TItemPickerController;
    procedure Bind(const AOrderId: string);
    procedure ShowOptions(const ARows: TJSONArray);
    procedure ItemAdded;
    procedure ChangeOption(const ARow: TJSONObject; const ADelta: Integer);
  public
    destructor Destroy; override;
    // AMenu: linhas do menu-view do canal (com amount_cents).
    // Devolve quantos itens foram lançados (o chamador recarrega o pedido se > 0).
    class function Execute(ASession: TDesktopSession; const AMenu: TJSONArray; const AOrderId,
      ATitle: string): Integer;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.Gateway;

procedure TItemPickerForm.Bind(const AOrderId: string);
begin
  FController := TItemPickerController.Create(NewTaskRunner, NewTaskRunner,
    function: IOrdersGateway
    begin
      Result := NewOrdersGateway(FSession);
    end, AOrderId);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnOptions := procedure(ARows: TJSONArray) begin ShowOptions(ARows); end;
  FController.OnAdded := procedure begin ItemAdded; end;
end;

destructor TItemPickerForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

class function TItemPickerForm.Execute(ASession: TDesktopSession; const AMenu: TJSONArray; const AOrderId,
  ATitle: string): Integer;
var
  Form: TItemPickerForm;
  Rows: TJSONArray;
begin
  Form := TItemPickerForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.Bind(AOrderId);
    Form.HeaderCard.Title := 'Lançar item · ' + ATitle;
    // Produto com tamanhos aparece uma vez por tamanho (o servidor exige o tamanho).
    Rows := ExpandMenuBySize(AMenu);
    try
      Form.GridProducts.SetRows(Rows);
    finally
      Rows.Free;
    end;
    // Abas: "Todas" e uma por categoria do cardápio (na ordem em que aparecem).
    Form.TabsCategory.Tabs.BeginUpdate;
    try
      Form.TabsCategory.Tabs.Clear;
      Form.TabsCategory.Tabs.Add('Todas');
      for var Value in AMenu do
        if Form.TabsCategory.Tabs.IndexOf(JsonText(Value as TJSONObject, 'category')) < 0 then
          Form.TabsCategory.Tabs.Add(JsonText(Value as TJSONObject, 'category'));
    finally
      Form.TabsCategory.Tabs.EndUpdate;
    end;
    Form.TabsCategory.TabIndex := 0;
    Form.OptionsCard.Visible := False;
    Form.ShowModal;
    Result := Form.FController.Added;
  finally
    Form.Free;
  end;
end;

procedure TItemPickerForm.TabsCategoryChange(Sender: TObject);
begin
  if TabsCategory.TabIndex <= 0 then
    GridProducts.ColumnFilter['category'] := ''
  else
    GridProducts.ColumnFilter['category'] := TabsCategory.Tabs[TabsCategory.TabIndex];
end;

procedure TItemPickerForm.FormShow(Sender: TObject);
begin
  SearchProducts.SetFocus;
end;

procedure TItemPickerForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE:
      begin
        Key := 0;
        ModalResult := mrCancel;
      end;
    VK_F11:
      begin
        Key := 0;
        ButtonAddClick(nil);
      end;
    VK_DOWN:
      // Da pesquisa desce direto para a grade de produtos.
      if SearchProducts.Edit.Focused then
      begin
        Key := 0;
        GridProducts.SetFocus;
      end;
    VK_ADD:
      if GridOptions.Focused then begin Key := 0; ChangeOption(GridOptions.FocusedRow, 1); end;
    VK_SUBTRACT:
      if GridOptions.Focused then begin Key := 0; ChangeOption(GridOptions.FocusedRow, -1); end;
  end;
end;

procedure TItemPickerForm.GridProductsSelectionChanged(Sender: TObject);
var
  Row: TJSONObject;
begin
  if FController = nil then
    Exit;
  Row := GridProducts.FocusedRow;
  if Row = nil then
    FController.SelectProduct('')
  else
    FController.SelectProduct(JsonText(Row, 'product_id'), JsonText(Row, 'size_id'));
end;

procedure TItemPickerForm.GridProductsRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  // Enter/duplo clique: com complementos, vai escolher; sem, lança direto.
  if OptionsCard.Visible and FController.OptionsReady then
    GridOptions.SetFocus
  else
    ButtonAddClick(nil);
end;

procedure TItemPickerForm.ShowOptions(const ARows: TJSONArray);
begin
  if ARows.Count = 0 then
    GridOptions.ClearRows
  else
    GridOptions.SetRows(ARows);
  OptionsCard.Visible := ARows.Count > 0;
end;

procedure TItemPickerForm.ChangeOption(const ARow: TJSONObject; const ADelta: Integer);
var
  Quantity, Limit: Integer;
  Capped: Boolean;
begin
  if ARow = nil then
    Exit;
  Limit := JsonInt(ARow, 'max_quantity');
  Quantity := OptionQuantity(JsonInt(ARow, 'quantity'), ADelta, Limit, Capped);
  if Capped then
    LabelMessage.Caption := Format('No máximo %d unidade(s) nesta pergunta.', [Limit]);
  ARow.RemovePair('quantity').Free;
  ARow.AddPair('quantity', TJSONNumber.Create(Quantity));
  GridOptions.Rebuild;
end;

procedure TItemPickerForm.GridOptionsRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  ChangeOption(ARow, 1);
end;

procedure TItemPickerForm.ButtonOptionMoreClick(Sender: TObject);
begin
  ChangeOption(GridOptions.FocusedRow, 1);
end;

procedure TItemPickerForm.ButtonOptionLessClick(Sender: TObject);
begin
  ChangeOption(GridOptions.FocusedRow, -1);
end;

procedure TItemPickerForm.ButtonAddClick(Sender: TObject);
var
  Choices: TArray<TOptionChoice>;
  Choice: TOptionChoice;
  Row: TJSONObject;
  Name: string;
begin
  Choices := [];
  for Row in GridOptions.Model.Rows do
  begin
    Choice.OptionId := JsonText(Row, 'id');
    Choice.Quantity := JsonInt(Row, 'quantity');
    Choices := Choices + [Choice];
  end;
  Name := '';
  if GridProducts.FocusedRow <> nil then
    Name := JsonText(GridProducts.FocusedRow, 'description');
  FieldQuantity.ErrorText := '';
  if not FController.Add(EditQuantity.Text, Name, Choices) then
    FieldQuantity.ErrorText := 'Quantidade inválida.';
end;

procedure TItemPickerForm.ItemAdded;
var
  Row: TJSONObject;
begin
  EditQuantity.Text := '1';
  for Row in GridOptions.Model.Rows do
  begin
    Row.RemovePair('quantity').Free;
    Row.AddPair('quantity', TJSONNumber.Create(0));
  end;
  GridOptions.Rebuild;
  SearchProducts.Clear;
  SearchProducts.SetFocus;
end;

end.
