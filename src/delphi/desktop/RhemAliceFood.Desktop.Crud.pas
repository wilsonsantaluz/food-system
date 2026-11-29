unit RhemAliceFood.Desktop.Crud;

// Comportamento padrão das telas de cadastro (listar, novo, salvar, cancelar).
// A tela (TFrame) desenha os controles no .dfm e liga os eventos dos botões;
// cada evento apenas chama o controlador da aba. A tela informa:
//   OnPath  -> caminho da coleção na API (vazio = sem contexto/sem sessão)
//   OnClear -> limpa os campos do editor
//   OnLoad  -> copia o registro selecionado (JSON) para os campos
//   OnBuild -> monta o JSON a gravar a partir dos campos (pode levantar EInputError)
// Nenhuma regra de negócio fica aqui: a API valida e responde com o erro.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls, RhemAliceFood.Desktop.Api;

type
  EInputError = class(Exception);

  TCrudFormat = reference to function(const AField: string; const ARow: TJSONObject): string;

  TCrudController = class(TComponent)
  private
    FRunner: TApiRunner;
    FRows: TJSONArray;
    FCurrentId: string;
    FCurrentVersion: Integer;
    FLoading: Boolean;
    procedure Fill(const ASelectId: string);
    procedure SetEditing(const AEnabled: Boolean);
    function ColumnText(const AField: string; const ARow: TJSONObject): string;
  public
    Session: TDesktopSession;
    ListView: TListView;
    Editor: TWinControl;
    SearchEdit: TEdit;
    ActiveOnly: TCheckBox;
    SaveButton, CancelButton, NewButton: TButton;
    Columns: TArray<string>;
    OnPath: TFunc<string>;
    OnClear: TProc;
    OnLoad: TProc<TJSONObject>;
    OnBuild: TFunc<TJSONObject>;
    OnFormat: TCrudFormat;
    OnSaved: TProc;
    OnStatus: TProc<string>;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Refresh(const ASelectId: string = '');
    procedure NewRecord;
    procedure Save;
    procedure Cancel;
    procedure SelectionChanged;
    procedure Clear;
    function Selected: TJSONObject;
    function IsNew: Boolean;
    property CurrentId: string read FCurrentId;
    property Runner: TApiRunner read FRunner;
  end;

  // Combos de referência (categoria, unidade, ambiente...): guarda o ID de cada item.
  TLookups = class(TComponent)
  private
    FIds: TObjectDictionary<TComboBox, TStringList>;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Fill(const ACombo: TComboBox; const AItems: TJSONArray; const ADisplay: array of string;
      const AAllowEmpty: Boolean = False);
    procedure Clear(const ACombo: TComboBox);
    function SelectedId(const ACombo: TComboBox): string;
    procedure Select(const ACombo: TComboBox; const AId: string);
    function NameOf(const ACombo: TComboBox; const AId: string): string;
  end;

implementation

uses
  System.StrUtils, System.NetEncoding;

{ TCrudController }

constructor TCrudController.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FRows := TJSONArray.Create;
end;

destructor TCrudController.Destroy;
begin
  FRows.Free;
  inherited;
end;

procedure TCrudController.SetEditing(const AEnabled: Boolean);
begin
  if Editor <> nil then Editor.Enabled := AEnabled;
  if SaveButton <> nil then SaveButton.Enabled := AEnabled;
  if CancelButton <> nil then CancelButton.Enabled := AEnabled;
  if NewButton <> nil then NewButton.Enabled := (Session <> nil) and (Session.Token <> '');
end;

function TCrudController.IsNew: Boolean;
begin
  Result := FCurrentId = '';
end;

function TCrudController.Selected: TJSONObject;
begin
  Result := nil;
  if (ListView.Selected <> nil) and (ListView.Selected.Index < FRows.Count) then
    Result := FRows.Items[Integer(ListView.Selected.Data)] as TJSONObject;
end;

function TCrudController.ColumnText(const AField: string; const ARow: TJSONObject): string;
var Value: TJSONValue;
begin
  if Assigned(OnFormat) then
  begin
    Result := OnFormat(AField, ARow);
    if Result <> '' then Exit; // vazio = formatação padrão
  end;
  Value := ARow.GetValue(AField);
  if AField = 'active' then
  begin
    if JsonBool(ARow, 'active') then Result := 'Ativo' else Result := 'Inativo';
  end
  else if Value is TJSONBool then
  begin
    if TJSONBool(Value).AsBoolean then Result := 'Sim' else Result := 'Não';
  end
  else Result := JsonText(ARow, AField);
end;

procedure TCrudController.Fill(const ASelectId: string);
var I, J: Integer; Row: TJSONObject; Item: TListItem;
begin
  FLoading := True;
  ListView.Items.BeginUpdate;
  try
    ListView.Items.Clear;
    for I := 0 to FRows.Count - 1 do
    begin
      Row := FRows.Items[I] as TJSONObject;
      Item := ListView.Items.Add;
      Item.Data := Pointer(I);
      Item.Caption := ColumnText(Columns[0], Row);
      for J := 1 to High(Columns) do Item.SubItems.Add(ColumnText(Columns[J], Row));
      if (ASelectId <> '') and (JsonText(Row, 'id') = ASelectId) then
      begin
        Item.Selected := True; Item.Focused := True;
      end;
    end;
  finally
    ListView.Items.EndUpdate;
    FLoading := False;
  end;
  if ListView.Selected <> nil then
  begin
    ListView.Selected.MakeVisible(False);
    SelectionChanged;
  end;
end;

procedure TCrudController.Clear;
begin
  FRows.Free; FRows := TJSONArray.Create;
  ListView.Items.Clear;
  FCurrentId := ''; FCurrentVersion := 0;
  if Assigned(OnClear) then OnClear();
  SetEditing(False);
end;

procedure TCrudController.Refresh(const ASelectId: string);
var Path, Token: string; Client: TApiClient; Query: string;
begin
  if (Session = nil) or (Session.Token = '') then
  begin
    Clear;
    if Assigned(OnStatus) then OnStatus('Entre na tela Acesso para consultar os cadastros.');
    Exit;
  end;
  Path := OnPath();
  if Path = '' then
  begin
    Clear;
    if Assigned(OnStatus) then OnStatus('Selecione a empresa/estabelecimento no cabeçalho.');
    Exit;
  end;
  Query := '?page_size=100';
  if (ActiveOnly <> nil) and ActiveOnly.Checked then Query := Query + '&active=true';
  if (SearchEdit <> nil) and (Trim(SearchEdit.Text) <> '') then
    Query := Query + '&q=' + TNetEncoding.URL.Encode(Trim(SearchEdit.Text));
  Token := Session.Token; Client := Session.Client;
  if not FRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Get(Token, Path + Query);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONArray; Total: Int64;
    begin
      if AError <> '' then
      begin
        Clear;
        if Assigned(OnStatus) then OnStatus(AError);
        Exit;
      end;
      Data := TJSONObject(AResult).GetValue('data') as TJSONArray;
      FRows.Free;
      FRows := Data.Clone as TJSONArray;
      Total := JsonInt(TJSONObject(AResult).GetValue('meta') as TJSONObject, 'total');
      Fill(ASelectId);
      if ListView.Selected = nil then
      begin
        FCurrentId := ''; FCurrentVersion := 0;
        if Assigned(OnClear) then OnClear();
        SetEditing(False);
      end;
      if Assigned(OnStatus) then
        if Total > FRows.Count then
          OnStatus(Format('Mostrando %d de %d registros. Use a pesquisa para refinar.', [FRows.Count, Total]))
        else OnStatus(Format('%d registro(s).', [FRows.Count]));
    end) then
    if Assigned(OnStatus) then OnStatus('Aguarde a operação em andamento.');
end;

procedure TCrudController.SelectionChanged;
var Row: TJSONObject;
begin
  if FLoading then Exit;
  Row := Selected;
  if Row = nil then Exit;
  FCurrentId := JsonText(Row, 'id');
  FCurrentVersion := JsonInt(Row, 'version');
  if Assigned(OnLoad) then OnLoad(Row);
  SetEditing(True);
end;

procedure TCrudController.NewRecord;
begin
  if (Session = nil) or (Session.Token = '') then Exit;
  if OnPath() = '' then
  begin
    if Assigned(OnStatus) then OnStatus('Selecione a empresa/estabelecimento no cabeçalho.');
    Exit;
  end;
  FCurrentId := ''; FCurrentVersion := 0;
  ListView.Selected := nil;
  if Assigned(OnClear) then OnClear();
  SetEditing(True);
  if Assigned(OnStatus) then OnStatus('Novo registro: preencha os campos e clique em Salvar.');
end;

procedure TCrudController.Cancel;
begin
  if Selected <> nil then SelectionChanged
  else
  begin
    FCurrentId := '';
    if Assigned(OnClear) then OnClear();
    SetEditing(False);
  end;
end;

procedure TCrudController.Save;
var Body: TJSONObject; Json, Path, Token, Id: string; Version: Integer; Client: TApiClient;
begin
  if (Session = nil) or (Session.Token = '') then Exit;
  try
    Body := OnBuild();
  except
    on E: EInputError do
    begin
      if Assigned(OnStatus) then OnStatus(E.Message);
      Exit;
    end;
  end;
  try Json := Body.ToJSON; finally Body.Free; end;
  Path := OnPath(); Token := Session.Token; Client := Session.Client;
  Id := FCurrentId; Version := FCurrentVersion;
  if not FRunner.Run(
    function: TJSONValue
    begin
      if Id = '' then Result := Client.Post(Token, Path, Json)
      else Result := Client.Put(Token, Path + '/' + Id, Json, Version);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var SavedId: string;
    begin
      if AError <> '' then
      begin
        if Assigned(OnStatus) then OnStatus('Não foi salvo: ' + AError);
        Exit;
      end;
      SavedId := JsonText(TJSONObject(AResult), 'id');
      if Assigned(OnStatus) then OnStatus('Registro salvo com sucesso.');
      if Assigned(OnSaved) then OnSaved();
      Refresh(SavedId);
    end) then
    if Assigned(OnStatus) then OnStatus('Aguarde a operação em andamento.');
end;

{ TLookups }

constructor TLookups.Create(AOwner: TComponent);
begin
  inherited;
  FIds := TObjectDictionary<TComboBox, TStringList>.Create([doOwnsValues]);
end;

destructor TLookups.Destroy;
begin
  FIds.Free;
  inherited;
end;

procedure TLookups.Fill(const ACombo: TComboBox; const AItems: TJSONArray; const ADisplay: array of string;
  const AAllowEmpty: Boolean);
var Ids: TStringList; Item: TJSONValue; Text, Field, Previous: string;
begin
  Previous := SelectedId(ACombo);
  if not FIds.TryGetValue(ACombo, Ids) then
  begin
    Ids := TStringList.Create;
    FIds.Add(ACombo, Ids);
  end;
  Ids.Clear;
  ACombo.Items.BeginUpdate;
  try
    ACombo.Items.Clear;
    if AAllowEmpty then begin ACombo.Items.Add('(nenhum)'); Ids.Add(''); end;
    if AItems <> nil then
      for Item in AItems do
      begin
        Text := '';
        for Field in ADisplay do
          if JsonText(Item as TJSONObject, Field) <> '' then
            Text := IfThen(Text = '', '', Text + ' - ') + JsonText(Item as TJSONObject, Field);
        if not JsonBool(Item as TJSONObject, 'active') and ((Item as TJSONObject).GetValue('active') <> nil) then
          Text := Text + ' (inativo)';
        ACombo.Items.Add(Text);
        Ids.Add(JsonText(Item as TJSONObject, 'id'));
      end;
  finally
    ACombo.Items.EndUpdate;
  end;
  Select(ACombo, Previous);
end;

procedure TLookups.Clear(const ACombo: TComboBox);
var Ids: TStringList;
begin
  ACombo.Items.Clear;
  if FIds.TryGetValue(ACombo, Ids) then Ids.Clear;
end;

function TLookups.SelectedId(const ACombo: TComboBox): string;
var Ids: TStringList;
begin
  Result := '';
  if (ACombo.ItemIndex >= 0) and FIds.TryGetValue(ACombo, Ids) and (ACombo.ItemIndex < Ids.Count) then
    Result := Ids[ACombo.ItemIndex];
end;

procedure TLookups.Select(const ACombo: TComboBox; const AId: string);
var Ids: TStringList;
begin
  ACombo.ItemIndex := -1;
  if FIds.TryGetValue(ACombo, Ids) then ACombo.ItemIndex := Ids.IndexOf(AId);
end;

function TLookups.NameOf(const ACombo: TComboBox; const AId: string): string;
var Ids: TStringList; Index: Integer;
begin
  Result := '';
  if FIds.TryGetValue(ACombo, Ids) then
  begin
    Index := Ids.IndexOf(AId);
    if Index >= 0 then Result := ACombo.Items[Index];
  end;
end;

end.
