unit RhemAliceFood.Desktop.Orders.ItemPickerForm;

// Modal "Lançar item" do pedido (como "Adicionar/Personalizar" do Consumer): pesquisa o
// cardápio do canal numa grade (código, descrição, categoria, preço), mostra os complementos do
// produto escolhido e lança na API. Fica aberta para lançar vários itens seguidos.
// Abas por categoria (como no Consumer). Teclas: digite para pesquisar, setas para escolher,
// Enter/F11 lança, +/- no complemento, Esc fecha.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    FItemsPath: string;
    FRunner, FOptionsRunner: TApiRunner;
    FProductId, FOptionsProduct: string;
    FGeneration: Integer;
    FAdded: Integer;
    procedure LoadOptions;
    procedure ChangeOption(const ARow: TJSONObject; const ADelta: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    // AMenu: linhas do menu-view do canal (com amount_cents). AItemsPath: .../orders/{id}/items.
    // Devolve quantos itens foram lançados (o chamador recarrega o pedido se > 0).
    class function Execute(ASession: TDesktopSession; const AMenu: TJSONArray; const AItemsPath,
      ATitle: string): Integer;
  end;

implementation

{$R *.dfm}

constructor TItemPickerForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FOptionsRunner := TApiRunner.Create(Self);
end;

class function TItemPickerForm.Execute(ASession: TDesktopSession; const AMenu: TJSONArray; const AItemsPath,
  ATitle: string): Integer;
var
  Form: TItemPickerForm;
begin
  Form := TItemPickerForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.FItemsPath := AItemsPath;
    Form.HeaderCard.Title := 'Lançar item · ' + ATitle;
    Form.GridProducts.SetRows(AMenu);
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
    Result := Form.FAdded;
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
  Row := GridProducts.FocusedRow;
  if Row = nil then
    FProductId := ''
  else
    FProductId := JsonText(Row, 'product_id');
  LoadOptions;
end;

procedure TItemPickerForm.GridProductsRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  // Enter/duplo clique: com complementos, vai escolher; sem, lança direto.
  if OptionsCard.Visible and (FOptionsProduct = FProductId) then
    GridOptions.SetFocus
  else
    ButtonAddClick(nil);
end;

procedure TItemPickerForm.LoadOptions;
var
  Token, Path, Product: string;
  Client: TApiClient;
  Generation: Integer;
begin
  Inc(FGeneration);
  Generation := FGeneration;
  FOptionsProduct := '';
  GridOptions.ClearRows;
  OptionsCard.Visible := False;
  Product := FProductId;
  if Product = '' then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/establishments/' + FSession.EstablishmentId + '/order-options/' + Product;
  FOptionsRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      GroupValue, OptionValue, Data: TJSONValue;
      Group, Option, Row: TJSONObject;
      Rows: TJSONArray;
    begin
      // Outro produto foi escolhido enquanto carregava: carrega o atual.
      if Generation <> FGeneration then
      begin
        LoadOptions;
        Exit;
      end;
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      Rows := TJSONArray.Create;
      try
        Data := (AResult as TJSONObject).GetValue('data');
        if Data is TJSONArray then
          for GroupValue in TJSONArray(Data) do
          begin
            Group := GroupValue as TJSONObject;
            for OptionValue in Group.GetValue('options') as TJSONArray do
            begin
              Option := OptionValue as TJSONObject;
              Row := TJSONObject.Create;
              Rows.AddElement(Row);
              Row.AddPair('id', JsonText(Option, 'id'));
              Row.AddPair('question', JsonText(Group, 'question'));
              Row.AddPair('limits', Format('%d a %d resposta(s); %d a %d un.', [
                JsonInt(Group, 'min_answers'), JsonInt(Group, 'max_answers'),
                JsonInt(Group, 'min_quantity'), JsonInt(Group, 'max_quantity')]));
              Row.AddPair('description', JsonText(Option, 'description'));
              if JsonText(Group, 'pricing') = 'average' then
                Row.AddPair('price_label', 'Média dos sabores')
              else if JsonInt(Option, 'additional_cents') = 0 then
                Row.AddPair('price_label', 'Incluso')
              else
                Row.AddPair('price_label', '+ ' + FormatCents(JsonInt(Option, 'additional_cents')));
              Row.AddPair('max_quantity', TJSONNumber.Create(JsonInt(Group, 'max_quantity')));
              Row.AddPair('quantity', TJSONNumber.Create(0));
            end;
          end;
        GridOptions.SetRows(Rows);
        OptionsCard.Visible := Rows.Count > 0;
      finally
        Rows.Free;
      end;
      FOptionsProduct := Product;
    end);
end;

procedure TItemPickerForm.ChangeOption(const ARow: TJSONObject; const ADelta: Integer);
var
  Quantity, Limit: Integer;
begin
  if ARow = nil then
    Exit;
  Quantity := JsonInt(ARow, 'quantity') + ADelta;
  Limit := JsonInt(ARow, 'max_quantity');
  if Quantity < 0 then
    Quantity := 0;
  if (Limit > 0) and (Quantity > Limit) then
  begin
    Quantity := Limit;
    LabelMessage.Caption := Format('No máximo %d unidade(s) nesta pergunta.', [Limit]);
  end;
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
  Quantity, Chosen: Integer;
  Body, Option, Row: TJSONObject;
  Options: TJSONArray;
  Token, Path, Text, Name: string;
  Client: TApiClient;
begin
  if FRunner.Busy then
    Exit;
  if FProductId = '' then
  begin
    LabelMessage.Caption := 'Escolha o produto na lista.';
    Exit;
  end;
  if FOptionsProduct <> FProductId then
  begin
    LabelMessage.Caption := 'Carregando os complementos do produto...';
    Exit;
  end;
  if not TryStrToInt(Trim(EditQuantity.Text), Quantity) or (Quantity < 1) then
  begin
    FieldQuantity.ErrorText := 'Quantidade inválida.';
    Exit;
  end;
  FieldQuantity.ErrorText := '';
  Body := TJSONObject.Create;
  try
    Options := TJSONArray.Create;
    Body.AddPair('options', Options);
    for Row in GridOptions.Model.Rows do
    begin
      Chosen := JsonInt(Row, 'quantity');
      if Chosen <= 0 then
        Continue;
      Option := TJSONObject.Create;
      Options.AddElement(Option);
      Option.AddPair('option_id', JsonText(Row, 'id'));
      Option.AddPair('quantity', TJSONNumber.Create(Chosen));
    end;
    Body.AddPair('product_id', FProductId);
    Body.AddPair('quantity', TJSONNumber.Create(Quantity));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Name := '';
  if GridProducts.FocusedRow <> nil then
    Name := JsonText(GridProducts.FocusedRow, 'description');
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FItemsPath;
  LabelMessage.Caption := 'Lançando...';
  FRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Path, Text); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Row: TJSONObject;
    begin
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      Inc(FAdded);
      LabelMessage.Caption := Format('%d x %s lançado. %d item(ns) nesta janela.', [Quantity, Name, FAdded]);
      EditQuantity.Text := '1';
      for Row in GridOptions.Model.Rows do
      begin
        Row.RemovePair('quantity').Free;
        Row.AddPair('quantity', TJSONNumber.Create(0));
      end;
      GridOptions.Rebuild;
      SearchProducts.Clear;
      SearchProducts.SetFocus;
    end);
end;

end.
