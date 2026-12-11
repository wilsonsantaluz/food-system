unit RhemAliceFood.Desktop.Cash.OpenForm;

// Modal "Abrir caixa": saldo inicial e observação. Usada pelo fluxo de recebimento quando o operador tenta
// receber com o caixa fechado (a API exige caixa aberto: cash_not_open). Layout no .dfm.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.UI.Controls;

type
  TCashOpenForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FieldOpening: TRhemFormField;
    EditOpening: TEdit;
    FieldNote: TRhemFormField;
    EditNote: TEdit;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonOpen: TRhemButton;
    ButtonCancel: TRhemButton;
    procedure ButtonOpenClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FSession: TDesktopSession;
    FTasks: ITaskRunner;
    FBusy: Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // True quando o caixa foi aberto.
    class function Execute(ASession: TDesktopSession; const AReason: string = ''): Boolean;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Cash.Gateway;

constructor TCashOpenForm.Create(AOwner: TComponent);
begin
  inherited;
  FTasks := NewTaskRunner;
end;

destructor TCashOpenForm.Destroy;
begin
  // Espera a chamada em andamento antes de os controles sumirem.
  FTasks := nil;
  inherited;
end;

class function TCashOpenForm.Execute(ASession: TDesktopSession; const AReason: string): Boolean;
var
  Form: TCashOpenForm;
begin
  Form := TCashOpenForm.Create(nil);
  try
    Form.FSession := ASession;
    if AReason <> '' then
      Form.HeaderCard.Description := AReason;
    Result := Form.ShowModal = mrOk;
  finally
    Form.Free;
  end;
end;

procedure TCashOpenForm.FormShow(Sender: TObject);
begin
  EditOpening.SetFocus;
  EditOpening.SelectAll;
end;

procedure TCashOpenForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // Enter confirma e Esc cancela, como no Consumer.
  if Key = VK_RETURN then
  begin
    Key := 0;
    ButtonOpenClick(nil);
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TCashOpenForm.ButtonOpenClick(Sender: TObject);
var
  Cents: Int64;
  Note: string;
  Gateway: ICashGateway;
begin
  if FBusy then
    Exit;
  if not ParseCents(Trim(EditOpening.Text), Cents) or (Cents < 0) then
  begin
    FieldOpening.ErrorText := 'Informe o valor em dinheiro na gaveta (pode ser 0,00).';
    Exit;
  end;
  FieldOpening.ErrorText := '';
  Gateway := NewCashGateway(FSession);
  if Gateway = nil then
    Exit;
  Note := EditNote.Text;
  LabelMessage.Caption := 'Abrindo o caixa...';
  ButtonOpen.Enabled := False;
  FBusy := True;
  FTasks.Run(
    procedure
    begin
      Gateway.Open(Cents, Note).Free;
    end,
    procedure(AError: string)
    begin
      FBusy := False;
      ButtonOpen.Enabled := True;
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      ModalResult := mrOk;
    end);
end;

end.
