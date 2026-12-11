unit RhemAliceFood.Desktop.Onboarding.Controller;

// Assistente inicial: regras dos passos (validação, resumo) e a criação em sequência da estrutura básica
// (grupo, empresa, filial, ambiente, mesas e cartões-comanda). Sem VCL: o que já foi criado é lembrado, e
// "Criar tudo" depois de uma falha continua de onde parou, sem duplicar nada.

interface

uses
  System.SysUtils, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Onboarding.Gateway;

type
  TOnboardingStep = (osWelcome, osGroup, osCompany, osEstablishment, osFloor, osCards, osTablet, osReview, osDone);

  TOnboardingPlan = record
    GroupName: string;
    CompanyName: string;
    EstablishmentName: string;
    RoomName: string;
    TableCount: Integer;      // 0 = não criar mesas agora
    CardPrefix: string;
    CardCount: Integer;       // 0 = não gerar cartões agora
    TabletName: string;       // '' = não parear tablet agora
  end;

  TOnboardingController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IOnboardingGateway>;
    FGroupId, FCompanyId, FEstablishmentId, FRoomId, FStage: string;
    FTablesDone: Integer;
    FCardsDone: Boolean;
    FTerminalId, FPairingCode: string;
    procedure Build(const AGateway: IOnboardingGateway; const APlan: TOnboardingPlan);
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    OnFinished: TProc;
    // Demonstração carregada: a instalação já tem empresa e cardápio, o assistente termina.
    OnDemoLoaded: TProc;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOnboardingGateway>);
    // Código de pareamento do tablet criado (vazio quando nenhum tablet foi pedido).
    function PairingCode: string;
    // '' = passo válido; senão a mensagem. AField indica o campo ('group', 'company', 'establishment',
    // 'room', 'tables', 'prefix', 'cards') para marcar o erro na tela.
    class function ValidateStep(const AStep: TOnboardingStep; const APlan: TOnboardingPlan;
      out AField: string): string; static;
    class function Summary(const APlan: TOnboardingPlan): string; static;
    procedure Execute(const APlan: TOnboardingPlan);
    procedure LoadDemo;
  end;

const
  MaxTables = 99;
  MaxCards = 500;
  CardNumberWidth = 3;

implementation

const
  MaxName = 120;
  MaxPrefix = 12;

function ValidName(const AName: string): Boolean;
begin
  Result := (Trim(AName) <> '') and (Length(Trim(AName)) <= MaxName);
end;

function ValidPrefix(const APrefix: string): Boolean;
var
  C: Char;
begin
  Result := (Trim(APrefix) <> '') and (Length(Trim(APrefix)) <= MaxPrefix);
  if not Result then
    Exit;
  for C in Trim(APrefix) do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '-']) then
      Exit(False);
end;

constructor TOnboardingController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOnboardingGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
  OnStatus := procedure(AText: string) begin end;
  OnBusy := procedure(ABusy: Boolean) begin end;
  OnFinished := procedure begin end;
  OnDemoLoaded := procedure begin end;
end;

class function TOnboardingController.ValidateStep(const AStep: TOnboardingStep; const APlan: TOnboardingPlan;
  out AField: string): string;
begin
  Result := '';
  AField := '';
  case AStep of
    osGroup:
      if not ValidName(APlan.GroupName) then
      begin
        AField := 'group';
        Result := 'Informe o nome do grupo (até 120 letras).';
      end;
    osCompany:
      if not ValidName(APlan.CompanyName) then
      begin
        AField := 'company';
        Result := 'Informe o nome da empresa (até 120 letras).';
      end;
    osEstablishment:
      if not ValidName(APlan.EstablishmentName) then
      begin
        AField := 'establishment';
        Result := 'Informe o nome da filial (até 120 letras).';
      end;
    osFloor:
      if (APlan.TableCount < 0) or (APlan.TableCount > MaxTables) then
      begin
        AField := 'tables';
        Result := Format('Informe de 0 a %d mesas.', [MaxTables]);
      end
      else if (APlan.TableCount > 0) and not ValidName(APlan.RoomName) then
      begin
        AField := 'room';
        Result := 'Informe o nome do ambiente (ex.: Salão).';
      end;
    osTablet:
      if (Trim(APlan.TabletName) <> '') and not ValidName(APlan.TabletName) then
      begin
        AField := 'tablet';
        Result := 'O nome do tablet deve ter até 120 letras (ou deixe vazio para parear depois).';
      end;
    osCards:
      if (APlan.CardCount < 0) or (APlan.CardCount > MaxCards) then
      begin
        AField := 'cards';
        Result := Format('Informe de 0 a %d cartões.', [MaxCards]);
      end
      else if (APlan.CardCount > 0) and not ValidPrefix(APlan.CardPrefix) then
      begin
        AField := 'prefix';
        Result := 'O prefixo deve ter até 12 letras, números ou hífen (ex.: REST-).';
      end;
  end;
end;

class function TOnboardingController.Summary(const APlan: TOnboardingPlan): string;
begin
  Result := 'Grupo econômico: ' + Trim(APlan.GroupName) + sLineBreak +
    'Empresa: ' + Trim(APlan.CompanyName) + sLineBreak +
    'Filial: ' + Trim(APlan.EstablishmentName) + sLineBreak;
  if APlan.TableCount > 0 then
    Result := Result + Format('Salão: ambiente "%s" com %d mesa(s), numeradas de 1 a %d', [Trim(APlan.RoomName),
      APlan.TableCount, APlan.TableCount]) + sLineBreak
  else
    Result := Result + 'Salão: nenhuma mesa agora (cadastre depois em Salão e mesas)' + sLineBreak;
  if APlan.CardCount > 0 then
    Result := Result + Format('Cartões-comanda: %s e %s (%d cartões)',
      [Trim(APlan.CardPrefix) + StringOfChar('0', CardNumberWidth - 1) + '1',
       Trim(APlan.CardPrefix) + IntToStr(APlan.CardCount).PadLeft(CardNumberWidth, '0'), APlan.CardCount])
  else
    Result := Result + 'Cartões-comanda: nenhum agora (gere depois em Salão > Cartões de comanda)';
  if Trim(APlan.TabletName) <> '' then
    Result := Result + sLineBreak + 'Tablet: "' + Trim(APlan.TabletName) + '" (com código de pareamento)'
  else
    Result := Result + sLineBreak + 'Tablet: nenhum agora (pareie depois em Salão > Terminais)';
end;

procedure TOnboardingController.Build(const AGateway: IOnboardingGateway; const APlan: TOnboardingPlan);
begin
  if FGroupId = '' then
  begin
    FStage := 'Grupo econômico';
    FGroupId := AGateway.CreateGroup(Trim(APlan.GroupName));
  end;
  if FCompanyId = '' then
  begin
    FStage := 'Empresa';
    FCompanyId := AGateway.CreateCompany(FGroupId, Trim(APlan.CompanyName));
  end;
  if FEstablishmentId = '' then
  begin
    FStage := 'Filial';
    FEstablishmentId := AGateway.CreateEstablishment(FCompanyId, Trim(APlan.EstablishmentName));
  end;
  if APlan.TableCount > 0 then
  begin
    if FRoomId = '' then
    begin
      FStage := 'Ambiente do salão';
      FRoomId := AGateway.CreateRoom(FEstablishmentId, Trim(APlan.RoomName));
    end;
    while FTablesDone < APlan.TableCount do
    begin
      FStage := Format('Mesa %d', [FTablesDone + 1]);
      AGateway.CreateTable(FEstablishmentId, FRoomId, IntToStr(FTablesDone + 1));
      Inc(FTablesDone);
    end;
  end;
  if (APlan.CardCount > 0) and not FCardsDone then
  begin
    FStage := 'Cartões-comanda';
    AGateway.CreateTabCards(FEstablishmentId, Trim(APlan.CardPrefix), 1, APlan.CardCount, CardNumberWidth);
    FCardsDone := True;
  end;
  if Trim(APlan.TabletName) <> '' then
  begin
    if FTerminalId = '' then
    begin
      FStage := 'Tablet';
      FTerminalId := AGateway.CreateTerminal(FEstablishmentId, Trim(APlan.TabletName));
    end;
    if FPairingCode = '' then
    begin
      FStage := 'Código de pareamento';
      FPairingCode := AGateway.NewPairingCode(FEstablishmentId, FTerminalId);
    end;
  end;
end;

function TOnboardingController.PairingCode: string;
begin
  Result := FPairingCode;
end;

procedure TOnboardingController.LoadDemo;
var
  Gateway: IOnboardingGateway;
begin
  Gateway := FGateway();
  if Gateway = nil then
  begin
    OnStatus('Entre no sistema para continuar.');
    Exit;
  end;
  OnBusy(True);
  OnStatus('Carregando o restaurante de demonstração (cardápio, fotos, salão e mesas)...');
  if not FTasks.Run(
    procedure
    begin
      Gateway.LoadDemo;
    end,
    procedure(AError: string)
    begin
      OnBusy(False);
      if AError <> '' then
      begin
        OnStatus('Não foi possível carregar a demonstração: ' + AError);
        Exit;
      end;
      OnStatus('Demonstração carregada.');
      OnDemoLoaded();
    end) then
    OnBusy(False);
end;

procedure TOnboardingController.Execute(const APlan: TOnboardingPlan);
var
  Step: TOnboardingStep;
  Field, Message: string;
  Gateway: IOnboardingGateway;
  Plan: TOnboardingPlan;
begin
  for Step := osGroup to osTablet do
  begin
    Message := ValidateStep(Step, APlan, Field);
    if Message <> '' then
    begin
      OnStatus(Message);
      Exit;
    end;
  end;
  Gateway := FGateway();
  if Gateway = nil then
  begin
    OnStatus('Entre no sistema para continuar.');
    Exit;
  end;
  Plan := APlan;
  OnBusy(True);
  OnStatus('Criando a estrutura...');
  if not FTasks.Run(
    procedure
    begin
      Build(Gateway, Plan);
    end,
    procedure(AError: string)
    begin
      OnBusy(False);
      if AError <> '' then
      begin
        OnStatus('Parou em "' + FStage + '": ' + AError +
          ' O que já foi criado fica; clique em Criar tudo para continuar de onde parou.');
        Exit;
      end;
      OnStatus('Estrutura criada.');
      OnFinished();
    end) then
    OnBusy(False);
end;

end.
