unit RhemAliceFood.Desktop.SelfService.TerminalEditForm;

// Fase 9.9: cadastro/edição de terminal em modal. O Desktop não acessa o banco: monta o JSON e
// chama a API (POST/PUT com ETag). O nome obrigatório é definido no gerenciamento e preservado
// no pareamento. Nenhuma mesa é escolhida:
// a mesa efetiva vem sempre da sessão iniciada pelo garçom no tablet.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
  RhemAliceFood.Desktop.SelfService.Controllers, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls;

type
  TTerminalEditForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    DetailsCard: TRhemCard;
    FieldTerminalName: TRhemFormField;
    EditTerminalName: TEdit;
    FieldTerminalKind: TRhemFormField;
    ComboTerminalKind: TComboBox;
    CheckTerminalActive: TCheckBox;
    LabelHint: TLabel;
    FooterCard: TRhemCard;
    LabelError: TLabel;
    ButtonSave: TRhemButton;
    ButtonCancel: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FId: string;
    FVersion: Integer;
    FController: TTerminalEditController;
    FOriginalState: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class function Execute(const ASession: TDesktopSession; const ARow: TJSONObject): Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.UITypes, RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.SelfService.Gateway;

constructor TTerminalEditForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TTerminalEditController.Create(NewTaskRunner,
    function: ISelfServiceGateway
    begin
      Result := NewSelfServiceGateway(FSession);
    end);
  FController.OnIdle := procedure begin EditorChanged(nil); end;
  FController.OnError := procedure(AText: string) begin LabelError.Caption := AText; end;
  FController.OnSaved := procedure begin if ModalResult = mrNone then ModalResult := mrOk; end;
end;

destructor TTerminalEditForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

class function TTerminalEditForm.Execute(const ASession: TDesktopSession; const ARow: TJSONObject): Boolean;
var
  Form: TTerminalEditForm;
begin
  Result := False;
  if (ASession = nil) or (ASession.Token = '') then Exit;
  Form := TTerminalEditForm.Create(nil);
  try
    Form.FSession := ASession;
    if ARow <> nil then
    begin
      Form.FId := JsonText(ARow, 'id');
      Form.FVersion := JsonInt(ARow, 'version');
      Form.EditTerminalName.Text := JsonText(ARow, 'name');
      Form.ComboTerminalKind.ItemIndex := Ord(JsonText(ARow, 'kind') = 'display');
      Form.ComboTerminalKind.Enabled := False;
      Form.CheckTerminalActive.Checked := JsonBool(ARow, 'active');
      Form.HeaderCard.Title := 'Dados do terminal';
      Form.HeaderCard.Description := 'Edite o nome e a situação do aparelho nesta filial.';
    end
    else
    begin
      Form.ComboTerminalKind.ItemIndex := 0;
      Form.CheckTerminalActive.Checked := True;
      Form.HeaderCard.Title := 'Novo terminal';
      Form.HeaderCard.Description := 'Cadastre o aparelho e gere o código de pareamento.';
    end;
    Form.ShowModal;
    Result := Form.ModalResult = mrOk;
  finally
    Form.Free;
  end;
end;

procedure TTerminalEditForm.FormShow(Sender: TObject);
begin
  if ComboTerminalKind.ItemIndex < 0 then ComboTerminalKind.ItemIndex := 0;
  FOriginalState := CaptureEditorState([EditTerminalName, ComboTerminalKind, CheckTerminalActive]);
  EditorChanged(nil);
  LabelHint.StyleElements := [];
  LabelHint.Font.Color := TRhemTheme.Tokens.TextMuted;
  LabelError.StyleElements := [];
  LabelError.Font.Color := TRhemTheme.Tokens.Danger;
  if EditTerminalName.CanFocus then EditTerminalName.SetFocus;
end;

procedure TTerminalEditForm.EditorChanged(Sender: TObject);
begin
  if FController = nil then Exit;
  ButtonSave.Enabled := (CaptureEditorState([EditTerminalName, ComboTerminalKind, CheckTerminalActive]) <> FOriginalState)
    and not FController.Busy;
  ButtonCancel.Enabled := True;
end;

procedure TTerminalEditForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    ModalResult := mrCancel;
    Key := 0;
  end;
end;

procedure TTerminalEditForm.ButtonSaveClick(Sender: TObject);
var
  Body: string;
begin
  if FController.Busy then Exit;
  EditorChanged(nil);
  if not ButtonSave.Enabled then Exit;
  FieldTerminalName.ErrorText := '';
  LabelError.Caption := '';
  try
    Body := TerminalBody(FId, EditTerminalName.Text, ComboTerminalKind.ItemIndex = 1, CheckTerminalActive.Checked);
  except
    on E: EFieldError do
    begin
      FieldTerminalName.ErrorText := E.HintFor('name');
      if EditTerminalName.CanFocus then EditTerminalName.SetFocus;
      Exit;
    end;
  end;
  ButtonSave.Enabled := False;
  FController.Save(FId, Body, FVersion);
end;

end.
