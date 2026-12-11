unit RhemAliceFood.Desktop.Onboarding.Frame;

// Assistente inicial (tela do menu, não modal): conduz a criação da estrutura básica — grupo econômico,
// empresa, filial, salão/mesas e cartões-comanda — em passos curtos, cada um com uma ilustração e um exemplo.
// A tela só mostra e coleta; as regras e a criação ficam no controller.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Graphics, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Onboarding.Controller,
  RhemAliceFood.UI.Controls;

type
  TOnboardingFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonBack: TRhemButton;
    ButtonNext: TRhemButton;
    ButtonDemo: TRhemButton;
    BodyCard: TRhemCard;
    ArtCard: TRhemCard;
    PaintArt: TPaintBox;
    StepsHost: TRhemCard;
    CardWelcome: TRhemCard;
    LabelWelcome: TLabel;
    CardGroup: TRhemCard;
    LabelGroup: TLabel;
    FieldGroup: TRhemFormField;
    EditGroup: TEdit;
    CardCompany: TRhemCard;
    LabelCompany: TLabel;
    FieldCompany: TRhemFormField;
    EditCompany: TEdit;
    CardEstablishment: TRhemCard;
    LabelEstablishment: TLabel;
    FieldEstablishment: TRhemFormField;
    EditEstablishment: TEdit;
    CardFloor: TRhemCard;
    LabelFloor: TLabel;
    FieldRoom: TRhemFormField;
    EditRoom: TEdit;
    FieldTables: TRhemFormField;
    EditTables: TEdit;
    CardCards: TRhemCard;
    LabelCards: TLabel;
    FieldPrefix: TRhemFormField;
    EditPrefix: TEdit;
    FieldCards: TRhemFormField;
    EditCards: TEdit;
    CardReview: TRhemCard;
    LabelSummary: TLabel;
    LabelReviewHint: TLabel;
    CardDone: TRhemCard;
    CardTablet: TRhemCard;
    LabelTablet: TLabel;
    FieldTablet: TRhemFormField;
    EditTablet: TEdit;
    LabelDone: TLabel;
    procedure ButtonBackClick(Sender: TObject);
    procedure ButtonNextClick(Sender: TObject);
    procedure ButtonDemoClick(Sender: TObject);
    procedure PaintArtPaint(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TOnboardingController;
    FStep: TOnboardingStep;
    FOnFinished: TProc;
    function CardOf(const AStep: TOnboardingStep): TRhemCard;
    function ReadPlan: TOnboardingPlan;
    procedure ClearErrors;
    procedure ShowFieldError(const AField, AMessage: string);
    procedure FocusFirstField;
    procedure SetBusy(const ABusy: Boolean);
    class function StepTitle(const AStep: TOnboardingStep): string; static;
    class function StepIcon(const AStep: TOnboardingStep): string; static;
    class function DoneText(const APairingCode: string): string; static;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    procedure ShowStep(const AStep: TOnboardingStep);
    // Chamado quando a pessoa conclui ("Começar a usar").
    property OnFinished: TProc read FOnFinished write FOnFinished;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.UI.Theme, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Onboarding.Gateway;

const
  StepCount = 8; // passos numerados (a conclusão não conta)

constructor TOnboardingFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TOnboardingController.Create(NewTaskRunner,
    function: IOnboardingGateway
    begin
      Result := NewOnboardingGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin SetBusy(ABusy); end;
  FController.OnFinished := procedure begin ShowStep(osDone); end;
  FController.OnDemoLoaded := procedure begin if Assigned(FOnFinished) then FOnFinished(); end;
  ShowStep(osWelcome);
end;

destructor TOnboardingFrame.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

procedure TOnboardingFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

procedure TOnboardingFrame.SessionChanged;
begin
  // O assistente não consulta o servidor ao mudar de contexto: ele só cria quando a pessoa confirma.
end;

class function TOnboardingFrame.DoneText(const APairingCode: string): string;
begin
  Result := '';
  if APairingCode <> '' then
    Result := 'Código de pareamento do tablet: ' + APairingCode + sLineBreak +
      'No tablet, abra o endereço deste servidor seguido de /tablet (exemplo: https://IP-do-servidor:8443/tablet) e digite o código. ' +
      'Ele vale uma vez e por pouco tempo; se expirar, gere outro em Salão > Terminais.' + sLineBreak + sLineBreak;
  Result := Result + 'Próximos passos:' + sLineBreak + sLineBreak +
    '  •  Cadastre os produtos em Catálogo > Montar cardápio (console web).' + sLineBreak +
    '  •  Imprima os cartões-comanda em Salão > Cartões de comanda.' + sLineBreak +
    '  •  Os tutoriais em vídeo estão no menu Docs do console web.';
end;

class function TOnboardingFrame.StepTitle(const AStep: TOnboardingStep): string;
begin
  case AStep of
    osWelcome: Result := 'Bem-vindo';
    osGroup: Result := 'Grupo econômico';
    osCompany: Result := 'Empresa';
    osEstablishment: Result := 'Filial';
    osFloor: Result := 'Salão e mesas';
    osCards: Result := 'Cartões-comanda';
    osTablet: Result := 'Parear tablet';
    osReview: Result := 'Conferir e criar';
  else
    Result := 'Tudo pronto';
  end;
end;

class function TOnboardingFrame.StepIcon(const AStep: TOnboardingStep): string;
begin
  case AStep of
    osWelcome, osEstablishment: Result := 'store';
    osGroup: Result := 'organization';
    osCompany: Result := 'catalog';
    osFloor: Result := 'floor';
    osCards: Result := 'ticket';
    osTablet: Result := 'floor';
  else
    Result := 'check';
  end;
end;

function TOnboardingFrame.CardOf(const AStep: TOnboardingStep): TRhemCard;
begin
  case AStep of
    osWelcome: Result := CardWelcome;
    osGroup: Result := CardGroup;
    osCompany: Result := CardCompany;
    osEstablishment: Result := CardEstablishment;
    osFloor: Result := CardFloor;
    osCards: Result := CardCards;
    osTablet: Result := CardTablet;
    osReview: Result := CardReview;
  else
    Result := CardDone;
  end;
end;

function TOnboardingFrame.ReadPlan: TOnboardingPlan;
var
  Value: Integer;
begin
  Result := Default(TOnboardingPlan);
  Result.GroupName := Trim(EditGroup.Text);
  Result.CompanyName := Trim(EditCompany.Text);
  Result.EstablishmentName := Trim(EditEstablishment.Text);
  Result.RoomName := Trim(EditRoom.Text);
  if TryStrToInt(Trim(EditTables.Text), Value) then Result.TableCount := Value else Result.TableCount := -1;
  Result.CardPrefix := Trim(EditPrefix.Text);
  Result.TabletName := Trim(EditTablet.Text);
  if TryStrToInt(Trim(EditCards.Text), Value) then Result.CardCount := Value else Result.CardCount := -1;
end;

procedure TOnboardingFrame.ClearErrors;
begin
  FieldGroup.ErrorText := '';
  FieldCompany.ErrorText := '';
  FieldEstablishment.ErrorText := '';
  FieldRoom.ErrorText := '';
  FieldTables.ErrorText := '';
  FieldPrefix.ErrorText := '';
  FieldCards.ErrorText := '';
  FieldTablet.ErrorText := '';
  LabelMessage.Caption := '';
end;

procedure TOnboardingFrame.ShowFieldError(const AField, AMessage: string);
begin
  if AField = 'group' then FieldGroup.ErrorText := AMessage
  else if AField = 'company' then FieldCompany.ErrorText := AMessage
  else if AField = 'establishment' then FieldEstablishment.ErrorText := AMessage
  else if AField = 'room' then FieldRoom.ErrorText := AMessage
  else if AField = 'tables' then FieldTables.ErrorText := AMessage
  else if AField = 'prefix' then FieldPrefix.ErrorText := AMessage
  else if AField = 'cards' then FieldCards.ErrorText := AMessage
  else if AField = 'tablet' then FieldTablet.ErrorText := AMessage
  else LabelMessage.Caption := AMessage;
end;

procedure TOnboardingFrame.FocusFirstField;
var
  Target: TWinControl;
begin
  case FStep of
    osGroup: Target := EditGroup;
    osCompany: Target := EditCompany;
    osEstablishment: Target := EditEstablishment;
    osFloor: Target := EditRoom;
    osCards: Target := EditPrefix;
    osTablet: Target := EditTablet;
  else
    Target := nil;
  end;
  if (Target <> nil) and Target.CanFocus then
    Target.SetFocus;
end;

procedure TOnboardingFrame.ShowStep(const AStep: TOnboardingStep);
var
  Step: TOnboardingStep;
begin
  FStep := AStep;
  for Step := Low(TOnboardingStep) to High(TOnboardingStep) do
    CardOf(Step).Visible := Step = AStep;
  if AStep = osDone then
    HeaderCard.Description := 'Concluído'
  else
    HeaderCard.Description := Format('Passo %d de %d  —  %s', [Ord(AStep) + 1, StepCount, StepTitle(AStep)]);
  ButtonBack.Visible := AStep in [osGroup .. osReview];
  // A demonstração substitui o passo a passo: só é oferecida na abertura.
  ButtonDemo.Visible := AStep = osWelcome;
  case AStep of
    osWelcome: ButtonNext.Caption := 'Vamos lá';
    osReview: ButtonNext.Caption := 'Criar tudo';
    osDone: ButtonNext.Caption := 'Começar a usar';
  else
    ButtonNext.Caption := 'Continuar';
  end;
  if AStep = osReview then
    LabelSummary.Caption := TOnboardingController.Summary(ReadPlan);
  if AStep = osDone then
    LabelDone.Caption := DoneText(FController.PairingCode)
  else
    LabelMessage.Caption := '';
  PaintArt.Invalidate;
  FocusFirstField;
end;

procedure TOnboardingFrame.SetBusy(const ABusy: Boolean);
begin
  ButtonNext.Enabled := not ABusy;
  ButtonBack.Enabled := not ABusy;
  ButtonDemo.Enabled := not ABusy;
end;

procedure TOnboardingFrame.ButtonBackClick(Sender: TObject);
begin
  if FStep in [osGroup .. osReview] then
  begin
    ClearErrors;
    ShowStep(Pred(FStep));
  end;
end;

procedure TOnboardingFrame.ButtonDemoClick(Sender: TObject);
begin
  FController.LoadDemo;
end;

procedure TOnboardingFrame.ButtonNextClick(Sender: TObject);
var
  Field, Message: string;
begin
  case FStep of
    osReview:
      FController.Execute(ReadPlan);
    osDone:
      if Assigned(FOnFinished) then FOnFinished();
  else
    ClearErrors;
    Message := TOnboardingController.ValidateStep(FStep, ReadPlan, Field);
    if Message <> '' then
      ShowFieldError(Field, Message)
    else
      ShowStep(Succ(FStep));
  end;
end;

procedure TOnboardingFrame.PaintArtPaint(Sender: TObject);
var
  C: TCanvas;
  R, Circle, TextR: TRect;
  Tokens: TRhemTokens;
  CenterX, Radius, IconPx, DotSize, DotGap, DotsLeft, I: Integer;
  Title: string;

  function S(const AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, CurrentPPI, 96);
  end;

begin
  C := PaintArt.Canvas;
  R := PaintArt.ClientRect;
  Tokens := TRhemTheme.Tokens;
  C.Brush.Color := Tokens.SurfaceElevated;
  C.FillRect(R);
  CenterX := (R.Left + R.Right) div 2;
  Radius := S(96);
  // Ilustração: círculo suave com o ícone do passo, um anel externo mais claro e o título embaixo.
  Circle := Rect(CenterX - Radius - S(18), S(48) - S(18), CenterX + Radius + S(18), S(48) + Radius * 2 + S(18));
  C.Brush.Color := RhemBlend(Tokens.SurfaceElevated, Tokens.AccentSoft, 0.5);
  C.Pen.Style := psClear;
  C.Ellipse(Circle);
  Circle := Rect(CenterX - Radius, S(48), CenterX + Radius, S(48) + Radius * 2);
  C.Brush.Color := Tokens.AccentSoft;
  C.Ellipse(Circle);
  IconPx := S(88);
  TRhemIcons.Draw(C, StepIcon(FStep), Circle, IconPx, Tokens.Accent);
  // Título do passo.
  C.Brush.Style := bsClear;
  C.Font.Name := TRhemMetrics.FontName;
  C.Font.Size := 14;
  C.Font.Style := [fsBold];
  C.Font.Color := Tokens.Text;
  Title := StepTitle(FStep);
  TextR := Rect(R.Left + S(16), Circle.Bottom + S(40), R.Right - S(16), Circle.Bottom + S(80));
  DrawText(C.Handle, PChar(Title), Length(Title), TextR, DT_CENTER or DT_WORDBREAK or DT_NOPREFIX);
  // Progresso: um ponto por passo numerado; o atual em destaque.
  DotSize := S(10);
  DotGap := S(10);
  DotsLeft := CenterX - (StepCount * DotSize + (StepCount - 1) * DotGap) div 2;
  C.Pen.Style := psClear;
  for I := 0 to StepCount - 1 do
  begin
    if I <= Ord(FStep) then C.Brush.Color := Tokens.Accent else C.Brush.Color := Tokens.Border;
    C.Brush.Style := bsSolid;
    C.Ellipse(DotsLeft + I * (DotSize + DotGap), R.Bottom - S(56), DotsLeft + I * (DotSize + DotGap) + DotSize,
      R.Bottom - S(56) + DotSize);
  end;
end;

end.
