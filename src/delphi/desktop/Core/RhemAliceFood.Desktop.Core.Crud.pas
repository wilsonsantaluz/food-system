unit RhemAliceFood.Desktop.Core.Crud;

// Comportamento padrão das telas de cadastro (listar, novo, salvar, cancelar, ativar/inativar).
// A tela (TFrame) desenha os controles no .dfm e liga os eventos; cada evento apenas chama o
// TCrudScreen / TGridCrudController da aba. A tela informa:
//   OnPath  -> caminho da coleção na API (vazio = sem contexto/sem sessão)
//   OnClear -> limpa os campos do editor
//   OnLoad  -> copia o registro selecionado (JSON) para os campos
//   OnBuild -> monta o JSON a gravar a partir dos campos (pode levantar EInputError)
// Nenhuma regra de negócio fica aqui: a API valida e responde com o erro.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls, RhemAliceFood.Desktop.Core.Api,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  EInputError = class(Exception);

  // Controlador de cadastro sobre o TRhemDataGrid (listagem moderna).
  // Até 100 registros o grid trabalha no modo cliente (pesquisa, situação, filtros,
  // ordenação e paginação locais). Acima disso troca para o modo servidor: pesquisa,
  // situação, página e (quando a API suporta) ordenação vão como parâmetros da API.
  TGridCrudController = class(TComponent)
  private
    FRunner, FWriteRunner: TApiRunner;
    FGrid: TRhemDataGrid;
    FEditor: TWinControl;
    FCurrentId: string;
    FCurrentVersion: Integer;
    FLoadingRow: Boolean;
    FEditing: Boolean;
    FOriginalState: string;
    FEditGeneration: Integer;
    FRefreshAfterEdit: Boolean;
    FPendingSelect: string;
    procedure GridSelectionChanged(Sender: TObject);
    procedure GridQueryChanged(Sender: TObject);
    procedure SetGrid(const Value: TRhemDataGrid);
    procedure SetEditor(const Value: TWinControl);
    procedure SetEditing(const AEnabled: Boolean);
    procedure ShowMessageText(const AText: string);
    function ListQuery: string;
    procedure LoadRow(const ARow: TJSONObject);
  public
    Session: TDesktopSession;
    EditorCard: TRhemCard;
    NewTitle, EditTitle: string;
    SaveButton, CancelButton, NewButton: TControl;
    // A API do recurso aceita sort=campo|-campo (cadastros de catálogo, cardápio e salão).
    ServerSort: Boolean;
    // Editor grande (por exemplo, produto com imagem): visível só durante a edição.
    EditorAutoHide: Boolean;
    // True quando o editor substitui a consulta (telas com formulário largo, como Clientes e
    // Usuários) em vez de dividir a área com o grid. O grid conserva filtros e seleção.
    ReplaceList: Boolean;
    OnPath: TFunc<string>;
    OnClear: TProc;
    OnLoad: TProc<TJSONObject>;
    OnBuild: TFunc<TJSONObject>;
    // Estado dos campos persistidos por este Salvar, sem validação ou efeitos colaterais.
    OnEditorState: TFunc<string>;
    // Modais sem editor fixo serializam a linha original ao ativar/inativar.
    OnBuildActive: TFunc<TJSONObject, TJSONObject>;
    OnSaved: TProc;
    OnStatus: TProc<string>;
    // A tela pode ocultar elementos de consulta (indicadores/abas) enquanto o editor está aberto.
    OnEditingChanged: TProc<Boolean>;
    // Após carregar a lista (por exemplo, para indicadores ou colunas calculadas).
    OnRowsLoaded: TProc;
    // Editor embutido na área de trabalho. Fica oculto na consulta e só aparece em Novo/Editar.
    property Editor: TWinControl read FEditor write SetEditor;
    constructor Create(AOwner: TComponent); override;
    procedure Refresh(const ASelectId: string = '');
    procedure NewRecord;
    // Abre o editor com o registro selecionado (Editar ou duplo clique autorizado).
    procedure EditRecord;
    procedure Save;
    procedure UpdateActions;
    function HasChanges: Boolean;
    procedure Cancel;
    procedure Clear;
    // Ativa/inativa os registros pela API (mesmo PUT da edição, com controle de versão).
    procedure SetActive(const ARows: TArray<TJSONObject>; const AActive: Boolean);
    // Fase 9.9: exclusão definitiva com If-Match; 409 record_in_use pede inativação.
    procedure Delete(const ARow: TJSONObject);
    function IsNew: Boolean;
    function Busy: Boolean;
    property Grid: TRhemDataGrid read FGrid write SetGrid;
    property CurrentId: string read FCurrentId;
  end;

  // Comportamento comum de uma tela de cadastros com abas (TRhemTabBar) e um botão "Novo"
  // no cabeçalho. Cada aba de cadastro registra seu controlador; abas sem cadastro (mapa,
  // prévia) registram só a ação de atualização. Os eventos do .dfm usam o Tag do componente
  // (= índice da aba) e apenas chamam os métodos abaixo.
  TCrudScreen = class(TComponent)
  private
    type
      TSection = record
        Controller: TGridCrudController;
        NewCaption: string;
        FirstEdit: TWinControl;
        OnShow: TProc;
      end;
    var
      FSections: TArray<TSection>;
    function SectionAt(const AIndex: Integer): TSection;
    function ActiveIndex: Integer;
  public
    Tabs: TRhemTabBar;
    HeaderNew: TRhemButton;
    OnStatus: TProc<string>;
    procedure Add(const AIndex: Integer; const AController: TGridCrudController; const ANewCaption: string;
      const AFirstEdit: TWinControl);
    procedure AddView(const AIndex: Integer; const AOnShow: TProc);
    function Controller(const ASender: TObject): TGridCrudController;
    function ActiveController: TGridCrudController;
    function GridOf(const ASender: TObject): TRhemDataGrid;
    procedure TabChanged;
    procedure NewRecord;
    procedure StartNew(const AIndex: Integer);
    procedure Save(const ASender: TObject);
    procedure Cancel(const ASender: TObject);
    procedure Refresh(const ASender: TObject);
    procedure ExportList(const ASender: TObject);
    procedure Columns(const ASender: TObject);
    procedure Filter(const ASender: TObject);
    procedure Edit(const ASender: TObject);
    procedure Deactivate(const ASender: TObject);
    procedure Activate(const ASender: TObject);
    procedure Delete(const ASender: TObject);
    procedure ClearAll;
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

// Somente valores editáveis; não inclui foco, tema, validação ou seleção do grid.
function CaptureEditorState(const AControls: array of TControl): string;

implementation

uses
  System.StrUtils, System.NetEncoding, System.UITypes, System.DateUtils,
  Vcl.Dialogs, Vcl.CheckLst, RhemAliceFood.UI.Dialog;

function CaptureEditorState(const AControls: array of TControl): string;
var Control: TControl; Values: TJSONArray; I: Integer; CheckList: TCheckListBox;
  Number: Int64; Selected: TStringList; Item: string;
begin
  Values := TJSONArray.Create;
  try
    for Control in AControls do
    begin
      if Control is TCheckListBox then
      begin
        CheckList := TCheckListBox(Control);
        Selected := TStringList.Create;
        try
          Selected.Sorted := True;
          for I := 0 to CheckList.Count - 1 do
            if CheckList.Checked[I] then Selected.Add(CheckList.Items[I]);
          // Carregar opções desmarcadas ou reordenar a lista não altera permissões.
          for Item in Selected do Values.Add(Item);
        finally
          Selected.Free;
        end;
      end
      else if Control is TCheckBox then Values.Add(IntToStr(Ord(TCheckBox(Control).State)))
      else if Control is TComboBox then Values.Add(Trim(TComboBox(Control).Text))
      else if Control is TDateTimePicker then
      begin
        if TDateTimePicker(Control).Kind = dtkDate then
          Values.Add(DateToISO8601(DateOf(TDateTimePicker(Control).Date), False))
        else Values.Add(FloatToStr(TimeOf(TDateTimePicker(Control).Time), TFormatSettings.Invariant));
      end
      else if Control is TCustomEdit then
      begin
        // Senhas são significativas inclusive nos espaços das extremidades.
        if (Control is TEdit) and (TEdit(Control).PasswordChar <> #0) then
          Values.Add(TEdit(Control).Text)
        else if (Control is TEdit) and TEdit(Control).NumbersOnly and
          TryStrToInt64(Trim(TEdit(Control).Text), Number) then Values.Add(IntToStr(Number))
        else Values.Add(Trim(TEdit(Control).Text));
      end
      else raise EArgumentException.Create('Campo sem suporte no estado do editor: ' + Control.Name);
    end;
    Result := Values.ToJSON;
  finally
    Values.Free;
  end;
end;

{ TGridCrudController }

constructor TGridCrudController.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FRunner.KeepLatest := True;
  FWriteRunner := TApiRunner.Create(Self);
  ServerSort := True;
  NewTitle := 'Novo registro';
  EditTitle := 'Editar registro';
end;

procedure TGridCrudController.SetGrid(const Value: TRhemDataGrid);
begin
  FGrid := Value;
  if FGrid = nil then Exit;
  FGrid.OnSelectionChanged := GridSelectionChanged;
  FGrid.OnQueryChanged := GridQueryChanged;
end;

procedure TGridCrudController.SetEditor(const Value: TWinControl);
begin
  FEditor := Value;
  if FEditor = nil then Exit;
  // Todo cadastro abre em consulta: o editor não reserva espaço nem aparece antes de Novo/Editar.
  FEditor.Visible := False;
  FEditor.Enabled := False;
end;

function TGridCrudController.IsNew: Boolean;
begin
  Result := FCurrentId = '';
end;

function TGridCrudController.Busy: Boolean;
begin
  Result := FRunner.Busy or FWriteRunner.Busy;
end;

procedure TGridCrudController.ShowMessageText(const AText: string);
begin
  if Assigned(OnStatus) then OnStatus(AText);
end;

procedure TGridCrudController.SetEditing(const AEnabled: Boolean);
begin
  Inc(FEditGeneration);
  FEditing := AEnabled;
  FOriginalState := '';
  if AEnabled and Assigned(OnEditorState) then FOriginalState := OnEditorState();
  if Editor <> nil then
  begin
    Editor.Enabled := AEnabled;
    Editor.Visible := AEnabled;
  end;
  // Em telas de formulário largo o editor ocupa a área da consulta; o grid (com filtros,
  // ordenação, página e seleção) permanece carregado e volta intacto ao cancelar/salvar.
  if ReplaceList and (FGrid <> nil) and (FGrid.Parent is TWinControl) then
    TWinControl(FGrid.Parent).Visible := not AEnabled;
  // Fora do modo de substituição, o grid continua visível ao lado do editor. Ele fica
  // desabilitado (com a barra de consulta e a paginação) para não sugerir que outra linha
  // está sendo editada ou permitir trocar filtros durante a edição.
  if (FGrid <> nil) and not ReplaceList then
  begin
    if FGrid.Parent is TWinControl then TWinControl(FGrid.Parent).Enabled := not AEnabled;
    FGrid.Enabled := not AEnabled;
  end;
  UpdateActions;
  if NewButton <> nil then NewButton.Enabled := (not AEnabled) and (Session <> nil) and (Session.Token <> '');
  if EditorCard <> nil then
  begin
    if AEnabled and IsNew then EditorCard.Title := NewTitle else EditorCard.Title := EditTitle;
    if not AEnabled then EditorCard.Description := 'Selecione um registro na lista ou clique em Novo.'
    else if IsNew then EditorCard.Description := 'Preencha os campos e clique em Salvar.'
    else EditorCard.Description := 'Altere os campos e clique em Salvar.';
  end;
  if Assigned(OnEditingChanged) then OnEditingChanged(AEnabled);
end;

function TGridCrudController.HasChanges: Boolean;
begin
  Result := FEditing and Assigned(OnEditorState);
  if Result then Result := OnEditorState() <> FOriginalState;
end;

procedure TGridCrudController.UpdateActions;
begin
  if SaveButton <> nil then SaveButton.Enabled := HasChanges and not FWriteRunner.Busy;
  if CancelButton <> nil then CancelButton.Enabled := FEditing;
end;

procedure TGridCrudController.Clear;
begin
  FRefreshAfterEdit := False;
  FGrid.ClearRows;
  FCurrentId := ''; FCurrentVersion := 0;
  if Assigned(OnClear) then OnClear();
  SetEditing(False);
end;

function TGridCrudController.ListQuery: string;
var Sort: string;
begin
  if FGrid.DataMode = dmClient then Exit('?page_size=100');
  Result := Format('?page=%d&page_size=%d', [FGrid.PageIndex + 1, FGrid.PageSize]);
  case FGrid.StatusFilter of
    sfActive: Result := Result + '&active=true';
    sfInactive: Result := Result + '&active=false';
  end;
  if Trim(FGrid.SearchText) <> '' then
    Result := Result + '&q=' + TNetEncoding.URL.Encode(Trim(FGrid.SearchText));
  if ServerSort and (FGrid.SortField <> '') then
  begin
    Sort := FGrid.SortField;
    if FGrid.SortDescending then Sort := '-' + Sort;
    Result := Result + '&sort=' + TNetEncoding.URL.Encode(Sort);
  end;
end;

procedure TGridCrudController.Refresh(const ASelectId: string);
var Path, Token, Query: string; Client: TApiClient;
begin
  if (Session = nil) or (Session.Token = '') then
  begin
    Clear;
    ShowMessageText('Entre no sistema para consultar os cadastros.');
    Exit;
  end;
  Path := OnPath();
  if Path = '' then
  begin
    Clear;
    ShowMessageText('Selecione a empresa/estabelecimento no cabeçalho.');
    Exit;
  end;
  if ASelectId <> '' then FPendingSelect := ASelectId
  else FPendingSelect := FCurrentId;
  FGrid.Model.ServerSort := ServerSort;
  Query := ListQuery;
  Token := Session.Token; Client := Session.Client;
  FGrid.ShowLoading;
  if not FRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Get(Token, Path + Query);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONArray; Total: Int64; SelectId: string;
    begin
      if AError <> '' then
      begin
        FGrid.ShowError(AError);
        FCurrentId := ''; FCurrentVersion := 0;
        if Assigned(OnClear) then OnClear();
        SetEditing(False);
        ShowMessageText(AError);
        Exit;
      end;
      Data := TJSONObject(AResult).GetValue('data') as TJSONArray;
      Total := JsonInt(TJSONObject(AResult).GetValue('meta') as TJSONObject, 'total');
      if (FGrid.DataMode = dmClient) and (Total > Data.Count) then
      begin
        // Volume maior que uma página da API: filtros, ordenação e paginação passam ao servidor.
        FGrid.DataMode := dmServer;
        Refresh(FPendingSelect);
        Exit;
      end;
      FGrid.SetRows(Data, Total);
      if Assigned(OnRowsLoaded) then OnRowsLoaded();
      SelectId := FPendingSelect;
      FPendingSelect := '';
      FLoadingRow := True;
      try
        // Em consulta, restaurar a seleção não abre o editor. Durante a edição, manter o
        // registro atual selecionado sem recarregar os campos digitados.
        if FEditing and (FCurrentId <> '') then
          FGrid.SelectById(FCurrentId)
        else if (SelectId = '') or not FGrid.SelectById(SelectId) then
          FGrid.ClearSelection;
      finally
        FLoadingRow := False;
      end;
      if not FEditing then SetEditing(False);
      // A contagem fica na paginação do grid; o rodapé informa só o modo e o horário.
      if FGrid.DataMode = dmServer then
        ShowMessageText(Format('Lista atualizada às %s. %d registros: pesquisa, situação, ordenação e páginas consultam a API.',
          [FormatDateTime('hh:nn', Now), Total]))
      else ShowMessageText('Lista atualizada às ' + FormatDateTime('hh:nn', Now) + '.');
    end) then
    ShowMessageText('Aguarde a operação em andamento.');
end;

procedure TGridCrudController.GridQueryChanged(Sender: TObject);
begin
  Refresh;
end;

procedure TGridCrudController.LoadRow(const ARow: TJSONObject);
begin
  if ARow = nil then Exit;
  FCurrentId := JsonText(ARow, 'id');
  FCurrentVersion := JsonInt(ARow, 'version');
  if Assigned(OnLoad) then OnLoad(ARow);
end;

procedure TGridCrudController.GridSelectionChanged(Sender: TObject);
begin
  // Seleção simples não abre o editor nem substitui os dados em edição.
  // A edição começa em Novo, Editar no menu do grid ou duplo clique (OnRowActivate).
  if FLoadingRow or not FEditing then Exit;
end;

procedure TGridCrudController.EditRecord;
begin
  if (FGrid = nil) or (FGrid.FocusedRow = nil) then
  begin
    ShowMessageText('Selecione um registro na lista para editar.');
    Exit;
  end;
  if (Session = nil) or (Session.Token = '') then Exit;
  LoadRow(FGrid.FocusedRow);
  SetEditing(True);
  ShowMessageText('Editando o registro selecionado.');
end;

procedure TGridCrudController.NewRecord;
begin
  if (Session = nil) or (Session.Token = '') then Exit;
  if OnPath() = '' then
  begin
    ShowMessageText('Selecione a empresa/estabelecimento no cabeçalho.');
    Exit;
  end;
  FCurrentId := ''; FCurrentVersion := 0;
  FLoadingRow := True;
  try FGrid.ClearSelection; finally FLoadingRow := False; end;
  if Assigned(OnClear) then OnClear();
  SetEditing(True);
  ShowMessageText('Novo registro: preencha os campos e clique em Salvar.');
end;

procedure TGridCrudController.Cancel;
begin
  // Cancela descarta o que foi digitado, fecha o editor e devolve a consulta com filtros,
  // ordenação, página e seleção preservados.
  FCurrentId := ''; FCurrentVersion := 0;
  if Assigned(OnClear) then OnClear();
  SetEditing(False);
  ShowMessageText('Edição cancelada. A consulta permanece como estava.');
  if FRefreshAfterEdit then
  begin
    FRefreshAfterEdit := False;
    Refresh;
  end;
end;

procedure TGridCrudController.Save;
var Body: TJSONObject; Json, Path, Token, Id: string; Version, Generation: Integer; Client: TApiClient;
begin
  if (Session = nil) or (Session.Token = '') then Exit;
  UpdateActions;
  if not HasChanges or FWriteRunner.Busy then Exit;
  try
    Body := OnBuild();
  except
    on E: EInputError do
    begin
      ShowMessageText(E.Message);
      Exit;
    end;
  end;
  try Json := Body.ToJSON; finally Body.Free; end;
  Path := OnPath(); Token := Session.Token; Client := Session.Client;
  Id := FCurrentId; Version := FCurrentVersion;
  Generation := FEditGeneration;
  if not FWriteRunner.Run(
    function: TJSONValue
    begin
      if Id = '' then Result := Client.Post(Token, Path, Json)
      else Result := Client.Put(Token, Path + '/' + Id, Json, Version);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var SavedId: string;
    begin
      // Cancelar pode fechar e abrir outra edição enquanto a API termina o envio anterior.
      if Generation <> FEditGeneration then
      begin
        UpdateActions;
        if AError <> '' then ShowMessageText('Não foi salvo: ' + AError)
        else if FEditing then FRefreshAfterEdit := True
        else Refresh(JsonText(TJSONObject(AResult), 'id'));
        Exit;
      end;
      UpdateActions;
      if AError <> '' then
      begin
        ShowMessageText('Não foi salvo: ' + AError);
        Exit;
      end;
      SavedId := JsonText(TJSONObject(AResult), 'id');
      FCurrentId := SavedId;
      FRefreshAfterEdit := False;
      // A consulta só é restaurada depois da confirmação da API.
      SetEditing(False);
      ShowMessageText('Registro salvo com sucesso.');
      if Assigned(OnSaved) then OnSaved();
      Refresh(SavedId);
    end) then
    ShowMessageText('Aguarde a operação em andamento.');
  UpdateActions;
end;

procedure TGridCrudController.SetActive(const ARows: TArray<TJSONObject>; const AActive: Boolean);
var
  Bodies, Ids: TArray<string>; Versions: TArray<Integer>; Row, Body: TJSONObject;
  Count, KeepVersion: Integer; Path, Token, KeepId: string; Client: TApiClient;
begin
  if (Session = nil) or (Session.Token = '') or (Length(ARows) = 0) then Exit;
  // O corpo do PUT é montado pelo próprio editor da tela (mesmas validações da edição).
  KeepId := FCurrentId; KeepVersion := FCurrentVersion;
  Count := 0;
  SetLength(Bodies, Length(ARows)); SetLength(Ids, Length(ARows)); SetLength(Versions, Length(ARows));
  try
    try
      for Row in ARows do
      begin
        if JsonBool(Row, 'active') = AActive then Continue;
        FCurrentId := JsonText(Row, 'id');
        FCurrentVersion := JsonInt(Row, 'version');
        if Assigned(OnLoad) then OnLoad(Row);
        // Cada tela preserva os campos exigidos por seu contrato de atualização.
        if Assigned(OnBuildActive) then Body := OnBuildActive(Row)
        else if Assigned(OnBuild) then Body := OnBuild()
        else Body := TJSONObject.Create.AddPair('active', TJSONBool.Create(JsonBool(Row, 'active')));
        try
          Body.RemovePair('active').Free;
          Body.AddPair('active', TJSONBool.Create(AActive));
          Bodies[Count] := Body.ToJSON;
        finally
          Body.Free;
        end;
        Ids[Count] := FCurrentId; Versions[Count] := FCurrentVersion;
        Inc(Count);
      end;
    except
      on E: EInputError do
      begin
        ShowMessageText('Não foi possível alterar a situação: ' + E.Message);
        Exit;
      end;
    end;
  finally
    FCurrentId := KeepId; FCurrentVersion := KeepVersion;
    if (FGrid.FocusedRow <> nil) and Assigned(OnLoad) then OnLoad(FGrid.FocusedRow);
  end;
  if Count = 0 then
  begin
    ShowMessageText('Nenhum registro precisava ser alterado.');
    Exit;
  end;
  SetLength(Bodies, Count); SetLength(Ids, Count); SetLength(Versions, Count);
  Path := OnPath(); Token := Session.Token; Client := Session.Client;
  if not FWriteRunner.Run(
    function: TJSONValue
    var I: Integer;
    begin
      for I := 0 to High(Ids) do Client.Put(Token, Path + '/' + Ids[I], Bodies[I], Versions[I]).Free;
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowMessageText('Situação não alterada: ' + AError)
      else if AActive then ShowMessageText(Format('%d registro(s) ativado(s).', [Count]))
      else ShowMessageText(Format('%d registro(s) inativado(s).', [Count]));
      if Assigned(OnSaved) then OnSaved();
      Refresh(KeepId);
    end) then
    ShowMessageText('Aguarde a operação em andamento.');
end;

procedure TGridCrudController.Delete(const ARow: TJSONObject);
var
  Id, Path, Token: string;
  Version: Integer;
  Client: TApiClient;
begin
  if (ARow = nil) or (Session = nil) or (Session.Token = '') then Exit;
  Id := JsonText(ARow, 'id');
  Version := JsonInt(ARow, 'version');
  if Id = '' then Exit;
  Path := OnPath(); Token := Session.Token; Client := Session.Client;
  if not FWriteRunner.Run(
    function: TJSONValue
    begin
      Client.DeleteWithVersion(Token, Path + '/' + Id, Version);
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        case AStatus of
          404: ShowMessageText('Registro não encontrado. Atualize a lista.');
          403: ShowMessageText('Sem permissão para excluir este registro.');
          409: ShowMessageText('Registro em uso: possui vínculos ou histórico. Use Inativar.');
          412: ShowMessageText('O registro foi alterado por outra pessoa. Atualize a lista.');
        else
          ShowMessageText('Não excluído: ' + AError);
        end;
      end
      else
      begin
        ShowMessageText('Registro excluído.');
        if Id = FCurrentId then
        begin
          FCurrentId := ''; FCurrentVersion := 0;
          if Assigned(OnClear) then OnClear();
          SetEditing(False);
        end;
        Refresh;
      end;
    end) then
    ShowMessageText('Aguarde a operação em andamento.');
end;

{ TCrudScreen }

procedure TCrudScreen.Add(const AIndex: Integer; const AController: TGridCrudController; const ANewCaption: string;
  const AFirstEdit: TWinControl);
begin
  if Length(FSections) <= AIndex then SetLength(FSections, AIndex + 1);
  FSections[AIndex].Controller := AController;
  FSections[AIndex].NewCaption := ANewCaption;
  FSections[AIndex].FirstEdit := AFirstEdit;
  if HeaderNew <> nil then AController.NewButton := HeaderNew;
  if Assigned(OnStatus) then AController.OnStatus := OnStatus;
end;

procedure TCrudScreen.AddView(const AIndex: Integer; const AOnShow: TProc);
begin
  if Length(FSections) <= AIndex then SetLength(FSections, AIndex + 1);
  FSections[AIndex].OnShow := AOnShow;
end;

function TCrudScreen.SectionAt(const AIndex: Integer): TSection;
begin
  if (AIndex >= 0) and (AIndex < Length(FSections)) then Result := FSections[AIndex]
  else Result := Default(TSection);
end;

function TCrudScreen.ActiveIndex: Integer;
begin
  // Telas de cadastro único (por exemplo, Clientes) não usam barra de abas.
  if Tabs <> nil then Result := Tabs.TabIndex else Result := 0;
end;

function TCrudScreen.Controller(const ASender: TObject): TGridCrudController;
begin
  Result := SectionAt(TComponent(ASender).Tag).Controller; // Tag do .dfm = índice da aba
end;

function TCrudScreen.ActiveController: TGridCrudController;
begin
  Result := SectionAt(ActiveIndex).Controller;
end;

function TCrudScreen.GridOf(const ASender: TObject): TRhemDataGrid;
begin
  if Controller(ASender) <> nil then Result := Controller(ASender).Grid else Result := nil;
end;

procedure TCrudScreen.TabChanged;
var Section: TSection;
begin
  Section := SectionAt(ActiveIndex);
  if HeaderNew <> nil then
  begin
    // O botão "Novo" do cabeçalho acompanha a aba ativa (oculto em abas sem cadastro).
    HeaderNew.Visible := Section.Controller <> nil;
    if Section.NewCaption <> '' then HeaderNew.Caption := Section.NewCaption;
  end;
  if Section.Controller <> nil then Section.Controller.Refresh
  else if Assigned(Section.OnShow) then Section.OnShow();
end;

procedure TCrudScreen.NewRecord;
var Section: TSection;
begin
  Section := SectionAt(ActiveIndex);
  if Section.Controller = nil then Exit;
  Section.Controller.NewRecord;
  if (Section.FirstEdit <> nil) and Section.FirstEdit.CanFocus then Section.FirstEdit.SetFocus;
end;

procedure TCrudScreen.StartNew(const AIndex: Integer);
begin
  if Tabs <> nil then Tabs.TabIndex := AIndex;
  NewRecord;
end;

procedure TCrudScreen.Save(const ASender: TObject);
begin
  if Controller(ASender) <> nil then Controller(ASender).Save;
end;

procedure TCrudScreen.Cancel(const ASender: TObject);
begin
  if Controller(ASender) <> nil then Controller(ASender).Cancel;
end;

procedure TCrudScreen.Refresh(const ASender: TObject);
begin
  if Controller(ASender) <> nil then Controller(ASender).Refresh;
end;

procedure TCrudScreen.ExportList(const ASender: TObject);
begin
  if (GridOf(ASender) <> nil) and GridOf(ASender).ExportWithDialog and Assigned(OnStatus) then
    OnStatus('Lista exportada em CSV (separador ponto e vírgula).');
end;

procedure TCrudScreen.Columns(const ASender: TObject);
begin
  if GridOf(ASender) <> nil then GridOf(ASender).ShowColumnChooser(ASender as TControl);
end;

procedure TCrudScreen.Filter(const ASender: TObject);
begin
  if GridOf(ASender) <> nil then GridOf(ASender).ShowFilterPanel(ASender as TControl);
end;

procedure TCrudScreen.Edit(const ASender: TObject);
var Section: TSection;
begin
  Section := SectionAt(TComponent(ASender).Tag);
  if Section.Controller = nil then Exit;
  Section.Controller.EditRecord;
  if Section.Controller.Grid.FocusedRow = nil then Exit;
  if (Section.FirstEdit <> nil) and Section.FirstEdit.CanFocus then Section.FirstEdit.SetFocus;
end;

procedure TCrudScreen.Deactivate(const ASender: TObject);
var Rows: TArray<TJSONObject>;
begin
  if GridOf(ASender) = nil then Exit;
  Rows := GridOf(ASender).SelectedRows;
  if Length(Rows) = 0 then Exit;
  if not TRhemDialog.Confirm('Inativar registros',
    Format('%d registro(s) deixarão de aparecer nas operações, mas o histórico é mantido.',
      [Length(Rows)]), rdkWarning, 'Inativar', 'Cancelar') then Exit;
  Controller(ASender).SetActive(Rows, False);
end;

procedure TCrudScreen.Activate(const ASender: TObject);
begin
  if GridOf(ASender) <> nil then Controller(ASender).SetActive(GridOf(ASender).SelectedRows, True);
end;

procedure TCrudScreen.Delete(const ASender: TObject);
var
  Row: TJSONObject;
  Name: string;
begin
  if (GridOf(ASender) = nil) or (Controller(ASender) = nil) then Exit;
  Row := GridOf(ASender).FocusedRow;
  if Row = nil then Exit;
  Name := '';
  if Row.GetValue('name') <> nil then Name := Row.GetValue('name').Value
  else if Row.GetValue('description') <> nil then Name := Row.GetValue('description').Value
  else if Row.GetValue('identification') <> nil then Name := Row.GetValue('identification').Value;
  if not TRhemDialog.Confirm('Excluir registro',
    'Excluir definitivamente "' + Name + '"?' + sLineBreak + sLineBreak +
    'Esta ação não pode ser desfeita. Registros com histórico são protegidos; use Inativar.',
    rdkError, 'Excluir', 'Cancelar') then Exit;
  Controller(ASender).Delete(Row);
end;

procedure TCrudScreen.ClearAll;
var Section: TSection;
begin
  for Section in FSections do
    if Section.Controller <> nil then Section.Controller.Clear;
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
