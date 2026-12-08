unit RhemAliceFood.Desktop.Users.PinForm;

// Modal operacional do PIN de atendimento: exibe em claro apenas o valor recém-gerado pelo
// servidor. Não consulta a API, não guarda o PIN e não reabre valores antigos.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.UI.Controls;

type
  TPinDisplayForm = class(TForm)
    PageBody: TRhemCard;
    PinCard: TRhemCard;
    LabelUser: TLabel;
    CardPinValue: TRhemCard;
    LabelPin: TLabel;
    LabelHint: TLabel;
    Actions: TRhemCard;
    ButtonClose: TRhemButton;
  public
    class procedure ShowPin(const AUserName, APin: string);
  end;

implementation

{$R *.dfm}

class procedure TPinDisplayForm.ShowPin(const AUserName, APin: string);
var
  Form: TPinDisplayForm;
begin
  Form := TPinDisplayForm.Create(nil);
  try
    Form.LabelUser.Caption := 'Funcion'#225'rio: ' + AUserName;
    Form.LabelPin.Caption := APin;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

end.
