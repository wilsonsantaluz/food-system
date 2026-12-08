unit RhemAliceFood.Application.Orders.CardPayments;

// Cobrança em maquininha (Smart TEF ou simulador). A intenção é gravada antes de falar com o
// provedor, nenhuma transação fica aberta durante a chamada externa e o recebimento só é lançado
// depois da aprovação, pelas regras de TOrderService. Uma aprovação que não possa ser lançada
// (caixa fechado, comanda alterada) fica retida como "approved" com o motivo, para recuperação
// pelo operador; nunca é descartada nem cobrada de novo.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Application.Orders.Services,
  RhemAliceFood.Application.Orders.CardPorts;

type
  TCardSettingsView = record
    Enabled: Boolean;
    Environment: string;
    HasCredentials, BlockManual: Boolean;
    Terminals: TArray<TCardTerminal>;
    Methods: TArray<TCardMethod>;
  end;

  // Credenciais em branco mantêm as gravadas; elas nunca voltam ao cliente.
  TCardSettingsInput = record
    Enabled, BlockManual: Boolean;
    Environment, StoreToken, GatewayKey: string;
    Terminals: TArray<TCardTerminal>;
    Methods: TArray<TCardMethod>;
  end;

  TCardStart = record
    PaymentMethodId, TerminalId: string;
    AmountCents: Int64;
    Installments: Integer;
    Note, IdempotencyKey: string;
    Items: TArray<TPaymentItem>;
  end;

  TCardPaymentService = class(TScopedService)
  private
    FCards: ICardPaymentRepository;
    FOrders: TOrderService;
    FVault: ICardSecrets;
    FSimulator, FSmartTef: IPaymentGateway;
    function Gateway(const AEnvironment: string): IPaymentGateway;
    function Account(const AIntent: TCardIntent): TGatewayAccount;
    function Load(const AEstablishmentId, AId: string; const ALock: Boolean): TCardIntent;
    function Reload(const AEstablishmentId, AId: string): TCardIntent;
    procedure Apply(const AEstablishmentId, AId: string; const AResult: TCardResult);
    procedure Mark(const AEstablishmentId, AId, AFrom, AStatus, AReason: string);
    procedure TryRecord(const AContext: TAccessContext; const AId, ACashSessionId: string);
    procedure Follow(const AEstablishmentId, AId: string);
    procedure TryReverse(const AContext: TAccessContext; const AId: string);
    function SystemContext(const AIntent: TCardIntent): TAccessContext;
    function Authorize(const ACaller: TCaller; const AEstablishmentId, APermission, AId: string;
      out AContext: TAccessContext): TCardIntent;
    function Settings(const AEstablishmentId: string; const AWithKeys: Boolean): TCardSettingsView;
  public
    // AOrders precisa usar a mesma unidade de trabalho; passa a pertencer a este serviço.
    constructor Create(const AWork: IUnitOfWork; const ACards: ICardPaymentRepository; const AOrders: TOrderService;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AVault: ICardSecrets; const ASimulator, ASmartTef: IPaymentGateway);
    destructor Destroy; override;
    function GetSettings(const ACaller: TCaller; const AEstablishmentId: string): TCardSettingsView;
    function SaveSettings(const ACaller: TCaller; const AEstablishmentId: string;
      const AInput: TCardSettingsInput): TCardSettingsView;
    function Options(const ACaller: TCaller; const AEstablishmentId: string): TCardSettingsView;
    function List(const ACaller: TCaller; const AEstablishmentId, AOrderId: string): TArray<TCardPaymentView>;
    function Start(const ACaller: TCaller; const AEstablishmentId, AOrderId: string;
      const AInput: TCardStart): TCardPaymentView;
    function Sync(const ACaller: TCaller; const AEstablishmentId, AId: string): TCardPaymentView;
    function Cancel(const ACaller: TCaller; const AEstablishmentId, AId: string): TCardPaymentView;
    // Lança, no caixa aberto de quem pede, uma aprovação que ficou retida.
    function RecordApproved(const ACaller: TCaller; const AEstablishmentId, AId: string): TCardPaymentView;
    function Refund(const ACaller: TCaller; const AEstablishmentId, AId: string): TCardPaymentView;
    // Servidor (acompanhamento em segundo plano e simulador), sem usuário.
    function Watched: TArray<TCardIntent>;
    procedure Reconcile(const AEstablishmentId, AId: string);
  end;

  // Página do simulador, aberta no celular: autorizada pela chave do terminal virtual.
  TPaymentSimulatorService = class
  private
    FWork: IUnitOfWork;
    FSimulator: ICardSimulator;
  public
    constructor Create(const AWork: IUnitOfWork; const ASimulator: ICardSimulator);
    destructor Destroy; override;
    function Screen(const AKey: string): TSimulatorScreen;
    // Devolve a filial da cobrança, para o servidor acompanhá-la em seguida.
    function Act(const AKey, AIntentId, AAction: string): string;
  end;

implementation

uses
  System.DateUtils, System.StrUtils, RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Domain.Orders.CardRules;

const
  // Sem resposta do provedor por este tempo, a cobrança passa a "desconhecida".
  SilentSeconds = 30;
  // Cobrança de resultado desconhecido que o provedor não conhece depois deste prazo não existe.
  MissingSeconds = 120;

procedure Keep(var ATarget: string; const AValue: string; const ASize: Integer);
begin
  if AValue <> '' then
    ATarget := Copy(AValue, 1, ASize);
end;

function ItemsText(const AItems: TArray<TPaymentItem>): string;
var
  Item: TPaymentItem;
begin
  Result := '';
  for Item in AItems do
    Result := Result + Item.ItemId + ':' + IntToStr(Item.Quantity) + ';';
end;

function ItemsOf(const AText: string): TArray<TPaymentItem>;
var
  Part: string;
  Item: TPaymentItem;
begin
  Result := nil;
  for Part in AText.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    Item := Default(TPaymentItem);
    Item.ItemId := Part.Split([':'])[0];
    Item.Quantity := StrToInt(Part.Split([':'])[1]);
    Result := Result + [Item];
  end;
end;

constructor TPaymentSimulatorService.Create(const AWork: IUnitOfWork; const ASimulator: ICardSimulator);
begin
  inherited Create;
  FWork := AWork;
  FSimulator := ASimulator;
end;

destructor TPaymentSimulatorService.Destroy;
begin
  FSimulator := nil;
  inherited;
end;

function TPaymentSimulatorService.Screen(const AKey: string): TSimulatorScreen;
begin
  FWork.BeginTransaction;
  try
    if not FSimulator.Screen(AKey, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    FWork.Rollback;
    raise;
  end;
end;

function TPaymentSimulatorService.Act(const AKey, AIntentId, AAction: string): string;
begin
  if not MatchStr(AAction, ['approve', 'decline', 'cancel', 'busy', 'timeout', 'delay', 'duplicate',
    'refund_approve', 'refund_reject']) then
    raise EDomainValidation.Create('invalid_field:action');
  FWork.BeginTransaction;
  try
    if not FSimulator.Act(AKey, LowerCase(AIntentId), AAction, Result) then
      raise EOrderConflict.Create('simulator_action_unavailable');
    FWork.Commit;
  except
    FWork.Rollback;
    raise;
  end;
end;

constructor TCardPaymentService.Create(const AWork: IUnitOfWork; const ACards: ICardPaymentRepository;
  const AOrders: TOrderService; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
  const ASessions: ISessionAuthenticator; const AVault: ICardSecrets; const ASimulator, ASmartTef: IPaymentGateway);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FCards := ACards;
  FOrders := AOrders;
  FVault := AVault;
  FSimulator := ASimulator;
  FSmartTef := ASmartTef;
end;

destructor TCardPaymentService.Destroy;
begin
  FOrders.Free;
  FSimulator := nil;
  FSmartTef := nil;
  FCards := nil;
  inherited;
end;

function TCardPaymentService.Gateway(const AEnvironment: string): IPaymentGateway;
begin
  if AEnvironment = CardSimulation then
    Result := FSimulator
  else
    Result := FSmartTef;
end;

function TCardPaymentService.Account(const AIntent: TCardIntent): TGatewayAccount;
var
  Row: TCardSettingsRow;
begin
  Result := Default(TGatewayAccount);
  Result.EstablishmentId := AIntent.EstablishmentId;
  Result.Environment := AIntent.View.Environment;
  if Result.Environment = CardSimulation then
    Exit;
  InTransaction(
    procedure
    begin
      if not FCards.LoadSettings(AIntent.EstablishmentId, Row) then
        Row := Default(TCardSettingsRow);
    end);
  if (Length(Row.StoreToken) = 0) or (Length(Row.GatewayKey) = 0) then
    raise EGatewayRejected.Create('card_credentials_missing');
  Result.StoreToken := TEncoding.UTF8.GetString(FVault.Unprotect(Row.StoreToken));
  Result.GatewayKey := TEncoding.UTF8.GetString(FVault.Unprotect(Row.GatewayKey));
end;

function TCardPaymentService.Load(const AEstablishmentId, AId: string; const ALock: Boolean): TCardIntent;
begin
  if not FCards.FindIntent(AEstablishmentId, RecordId(AId), ALock, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TCardPaymentService.Reload(const AEstablishmentId, AId: string): TCardIntent;
var
  Found: TCardIntent;
begin
  InTransaction(
    procedure
    begin
      Found := Load(AEstablishmentId, AId, False);
    end);
  Result := Found;
end;

// Resultado do provedor sobre a situação gravada. Repetir o mesmo retorno não muda nada.
procedure TCardPaymentService.Apply(const AEstablishmentId, AId: string; const AResult: TCardResult);
begin
  InTransaction(
    procedure
    var
      Intent: TCardIntent;
      Status, Reason: string;

    begin
      Intent := Load(AEstablishmentId, AId, True);
      Status := Intent.View.Status;
      Reason := Intent.View.Reason;
      if MatchStr(Status, ['sending', 'pending', 'processing', 'unknown', 'declined', 'cancelled', 'failed']) then
        case AResult.State of
          gsPending:
            if MatchStr(Status, ['sending', 'unknown']) then Status := 'pending';
          gsProcessing:
            if MatchStr(Status, ['sending', 'unknown', 'pending']) then Status := 'processing';
          // Aprovação atrasada vale mesmo sobre uma cobrança já dada por encerrada.
          gsApproved, gsRefundRejected:
            begin
              Status := 'approved';
              Reason := '';
              if (AResult.AmountCents > 0) and (AResult.AmountCents <> Intent.View.AmountCents) then
                Reason := 'card_amount_mismatch';
            end;
          gsDeclined: Status := 'declined';
          gsCancelled: Status := 'cancelled';
          gsRefunded: Status := 'refunded';
          gsRefundPending: Status := 'refund_pending';
          gsNotFound:
            if MatchStr(Status, ['sending', 'unknown']) and (Intent.AgeSeconds >= MissingSeconds) then
            begin
              Status := 'failed';
              Reason := 'card_not_received';
            end;
          gsUnrecognized:
            if MatchStr(Status, ['sending', 'pending', 'processing']) then Status := 'unknown';
        end
      else if MatchStr(Status, ['approved', 'recorded']) then
        case AResult.State of
          gsRefunded: Status := 'refunded';
          gsRefundPending: Status := 'refund_pending';
        end
      else if Status = 'refund_pending' then
        if AResult.State = gsRefunded then
        begin
          Status := 'refunded';
          Reason := '';
        end
        else if (AResult.State = gsRefundRejected) or
          ((AResult.State = gsApproved) and (Intent.AgeSeconds >= MissingSeconds)) then
        begin
          Status := IfThen(Intent.View.PaymentId = '', 'approved', 'recorded');
          Reason := 'card_refund_rejected';
        end;
      if MatchStr(Status, ['declined', 'cancelled', 'failed']) and (AResult.Reason <> '') then
        Reason := Copy(AResult.Reason, 1, 140);
      if (Status = Intent.View.Status) and (Reason = Intent.View.Reason) and
        ((AResult.ExternalId = '') or (AResult.ExternalId = Intent.View.ExternalId)) then
        Exit;
      Intent.View.Status := Status;
      Intent.View.Reason := Reason;
      Keep(Intent.View.ExternalId, AResult.ExternalId, 64);
      Keep(Intent.View.Nsu, AResult.Nsu, 40);
      Keep(Intent.View.AuthorizationCode, AResult.AuthorizationCode, 40);
      Keep(Intent.View.Brand, AResult.Brand, 30);
      Keep(Intent.View.Acquirer, AResult.Acquirer, 40);
      Keep(Intent.AcquirerDocument, AResult.AcquirerDocument, 20);
      FCards.UpdateIntent(Intent);
    end);
end;

// Muda a situação somente se ainda for a esperada (outro processo pode ter avançado).
procedure TCardPaymentService.Mark(const AEstablishmentId, AId, AFrom, AStatus, AReason: string);
begin
  InTransaction(
    procedure
    var
      Intent: TCardIntent;
    begin
      Intent := Load(AEstablishmentId, AId, True);
      if (Intent.View.Status <> AFrom) or
        ((AStatus = AFrom) and (AReason = Intent.View.Reason)) then
        Exit;
      Intent.View.Status := AStatus;
      Intent.View.Reason := Copy(AReason, 1, 140);
      FCards.UpdateIntent(Intent);
    end);
end;

procedure TCardPaymentService.TryRecord(const AContext: TAccessContext; const AId, ACashSessionId: string);
var
  Refusal: string;
begin
  Refusal := '';
  try
    InTransaction(
      procedure
      var
        Intent: TCardIntent;
        Request: TPaymentRequest;
      begin
        Intent := Load(AContext.Scope.EstablishmentId, AId, True);
        if Intent.View.Status <> 'approved' then
          Exit;
        Request := Default(TPaymentRequest);
        Request.PaymentMethodId := Intent.View.PaymentMethodId;
        Request.AmountCents := Intent.View.AmountCents;
        Request.Reference := Copy(IfThen(Intent.View.Nsu <> '', Intent.View.Nsu,
          IfThen(Intent.View.AuthorizationCode <> '', Intent.View.AuthorizationCode, Intent.View.Id)), 1, 60);
        Request.Note := Intent.Note;
        Request.IdempotencyKey := 'card:' + Intent.View.Id;
        Request.Items := ItemsOf(Intent.Items);
        Intent.View.PaymentId := FOrders.RecordCardPayment(AContext, Intent.View.OrderId, Request,
          IfThen(ACashSessionId <> '', ACashSessionId, Intent.CashSessionId));
        Intent.View.Status := 'recorded';
        Intent.View.Reason := '';
        FCards.UpdateIntent(Intent);
      end);
  except
    on E: EOrderConflict do Refusal := E.Message;
    on E: EDomainValidation do Refusal := E.Message;
  end;
  if Refusal <> '' then
    Mark(AContext.Scope.EstablishmentId, AId, 'approved', 'approved', Refusal);
end;

// Estorno confirmado desfaz o recebimento; se não puder agora, fica o motivo para nova consulta.
procedure TCardPaymentService.TryReverse(const AContext: TAccessContext; const AId: string);
var
  Refusal: string;
begin
  Refusal := '';
  try
    InTransaction(
      procedure
      var
        Intent: TCardIntent;
      begin
        Intent := Load(AContext.Scope.EstablishmentId, AId, True);
        if (Intent.View.Status <> 'refunded') or (Intent.View.PaymentId = '') then
          Exit;
        FOrders.ReverseCardPayment(AContext, Intent.View.OrderId, Intent.View.PaymentId, Intent.CashSessionId);
        if Intent.View.Reason <> '' then
        begin
          // O motivo calculado para a tela (nota por cancelar) não é gravado.
          Intent.View.Reason := '';
          FCards.UpdateIntent(Intent);
        end;
      end);
  except
    on E: EOrderConflict do Refusal := E.Message;
  end;
  if Refusal <> '' then
    Mark(AContext.Scope.EstablishmentId, AId, 'refunded', 'refunded', Refusal);
end;

function TCardPaymentService.SystemContext(const AIntent: TCardIntent): TAccessContext;
begin
  Result := Default(TAccessContext);
  Result.Identity.UserId := AIntent.CreatedBy;
  Result.Permission := 'payments.write';
  Result.RequestId := 'card-' + Copy(AIntent.View.Id, 1, 8);
  Result.Origin := 'server';
  Result.Scope.CompanyId := AIntent.CompanyId;
  Result.Scope.EstablishmentId := AIntent.EstablishmentId;
  Result.At := DateTimeToUnix(TTimeZone.Local.ToUniversalTime(Now), True);
end;

// Consulta o provedor (fora de transação), aplica o retorno e lança o que foi aprovado.
procedure TCardPaymentService.Follow(const AEstablishmentId, AId: string);
var
  Intent: TCardIntent;
begin
  Intent := Reload(AEstablishmentId, AId);
  if TCardRules.Watched(Intent.View.Status) or
    MatchStr(Intent.View.Status, ['declined', 'cancelled', 'failed']) then
  try
    Apply(AEstablishmentId, AId, Gateway(Intent.View.Environment).Query(Account(Intent), Intent.Charge));
  except
    on E: EGatewayUnknown do
      if MatchStr(Intent.View.Status, ['sending', 'pending', 'processing']) and
        (Intent.AgeSeconds >= SilentSeconds) then
        Mark(AEstablishmentId, AId, Intent.View.Status, 'unknown', 'card_no_answer');
    on E: EGatewayRejected do
      Mark(AEstablishmentId, AId, Intent.View.Status, Intent.View.Status, E.Message);
  end;
  Intent := Reload(AEstablishmentId, AId);
  if (Intent.View.Status = 'approved') and (Intent.View.Reason = '') then
    TryRecord(SystemContext(Intent), Intent.View.Id, '');
  if Intent.View.Status = 'refunded' then
    TryReverse(SystemContext(Intent), Intent.View.Id);
end;

function TCardPaymentService.Watched: TArray<TCardIntent>;
var
  Found: TArray<TCardIntent>;
begin
  InTransaction(
    procedure
    begin
      Found := FCards.Watched;
    end);
  Result := Found;
end;

procedure TCardPaymentService.Reconcile(const AEstablishmentId, AId: string);
begin
  Follow(AEstablishmentId, AId);
end;

function TCardPaymentService.Settings(const AEstablishmentId: string; const AWithKeys: Boolean): TCardSettingsView;
var
  Row: TCardSettingsRow;
  I: Integer;
begin
  Result := Default(TCardSettingsView);
  Result.Environment := CardSimulation;
  if FCards.LoadSettings(AEstablishmentId, Row) then
  begin
    Result.Enabled := Row.Enabled;
    Result.BlockManual := Row.BlockManual;
    Result.Environment := Row.Environment;
    Result.HasCredentials := (Length(Row.StoreToken) > 0) and (Length(Row.GatewayKey) > 0);
  end;
  Result.Methods := FCards.Methods(AEstablishmentId);
  Result.Terminals := FCards.Terminals(AEstablishmentId);
  if not AWithKeys then
    for I := 0 to High(Result.Terminals) do
      Result.Terminals[I].SimulatorKey := '';
end;

function TCardPaymentService.GetSettings(const ACaller: TCaller; const AEstablishmentId: string): TCardSettingsView;
var
  View: TCardSettingsView;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'payment_integration.write', False,
    procedure(AContext: TAccessContext)
    begin
      View := Settings(AContext.Scope.EstablishmentId, True);
    end);
  Result := View;
end;

function TCardPaymentService.SaveSettings(const ACaller: TCaller; const AEstablishmentId: string;
  const AInput: TCardSettingsInput): TCardSettingsView;
var
  View: TCardSettingsView;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'payment_integration.write', False,
    procedure(AContext: TAccessContext)
    var
      Row: TCardSettingsRow;
      Terminal: TCardTerminal;
      Existing: TArray<TCardTerminal>;
      Method: TCardMethod;
      Info: TPaymentMethodInfo;
      Known: TCardTerminal;
      Establishment: string;
    begin
      Establishment := AContext.Scope.EstablishmentId;
      if not TCardRules.ValidEnvironment(AInput.Environment) then
        raise EDomainValidation.Create('invalid_field:environment');
      if (AInput.Environment = CardSimulation) and AInput.Enabled and FCards.FiscalProduction(Establishment) then
        raise EDomainValidation.Create('simulator_forbidden_in_production');
      if not FCards.LoadSettings(Establishment, Row) then
        Row := Default(TCardSettingsRow);
      Row.Enabled := AInput.Enabled;
      Row.BlockManual := AInput.BlockManual;
      Row.Environment := AInput.Environment;
      if AInput.StoreToken <> '' then
        Row.StoreToken := FVault.Protect(TEncoding.UTF8.GetBytes(AInput.StoreToken));
      if AInput.GatewayKey <> '' then
        Row.GatewayKey := FVault.Protect(TEncoding.UTF8.GetBytes(AInput.GatewayKey));
      FCards.SaveSettings(AContext.Scope.CompanyId, Establishment, Row);
      Existing := FCards.Terminals(Establishment);
      for Terminal in AInput.Terminals do
      begin
        if (Trim(Terminal.Name) = '') or (Length(Terminal.Name) > 60) or (Length(Terminal.SerialPos) > 40) then
          raise EDomainValidation.Create('invalid_field:terminals');
        Known := Default(TCardTerminal);
        for var Candidate in Existing do
          if Candidate.Id = Terminal.Id then
            Known := Candidate;
        if (Terminal.Id <> '') and (Known.Id = '') then
          raise EDomainValidation.Create('invalid_reference:terminal_id');
        if Known.Id = '' then
        begin
          Known.Id := NewId;
          Known.SimulatorKey := (NewId + NewId).Replace('-', '');
        end;
        Known.Name := Trim(Terminal.Name);
        Known.SerialPos := Trim(Terminal.SerialPos);
        Known.Active := Terminal.Active;
        FCards.SaveTerminal(AContext.Scope.CompanyId, Establishment, Known);
      end;
      for Method in AInput.Methods do
        if not TCardRules.ValidKind(Method.Kind) or not IsCanonicalId(Method.PaymentMethodId) or
          not FOrders.FindCardMethod(AContext.Scope.CompanyId, Method.PaymentMethodId, Info) or Info.OnAccount then
          raise EDomainValidation.Create('invalid_reference:payment_method_id');
      FCards.ReplaceMethods(Establishment, AInput.Methods);
      Audit('payment_integration.update', Establishment, AContext);
      View := Settings(Establishment, True);
    end);
  Result := View;
end;

function TCardPaymentService.Options(const ACaller: TCaller; const AEstablishmentId: string): TCardSettingsView;
var
  View: TCardSettingsView;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'payments.write', False,
    procedure(AContext: TAccessContext)
    begin
      View := Settings(AContext.Scope.EstablishmentId, False);
    end);
  Result := View;
end;

function TCardPaymentService.List(const ACaller: TCaller; const AEstablishmentId,
  AOrderId: string): TArray<TCardPaymentView>;
var
  Found: TArray<TCardPaymentView>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'payments.write', False,
    procedure(AContext: TAccessContext)
    begin
      Found := FCards.Intents(AContext.Scope.EstablishmentId, LowerCase(AOrderId));
    end);
  Result := Found;
end;

function TCardPaymentService.Start(const ACaller: TCaller; const AEstablishmentId, AOrderId: string;
  const AInput: TCardStart): TCardPaymentView;
var
  Intent: TCardIntent;
  Replayed: Boolean;
  Answer: TCardResult;
begin
  Replayed := False;
  RunEstablishment(ACaller, AEstablishmentId, 'payments.write', False,
    procedure(AContext: TAccessContext)
    var
      Row: TCardSettingsRow;
      Terminal: TCardTerminal;
      Method: TCardMethod;
      Kind: string;
      Order: TOrder;
      Request: TPaymentRequest;
      Establishment, OrderId: string;
    begin
      Establishment := AContext.Scope.EstablishmentId;
      OrderId := RecordId(AOrderId);
      if (Length(AInput.IdempotencyKey) < 8) or (Length(AInput.IdempotencyKey) > 64) then
        raise EDomainValidation.Create('invalid_field:idempotency_key');
      if FCards.FindIntentByKey(OrderId, AInput.IdempotencyKey, Intent) then
      begin
        if Intent.EstablishmentId <> Establishment then
          raise ERecordNotFound.Create('not_found');
        Replayed := True;
        Exit;
      end;
      if not FCards.LoadSettings(Establishment, Row) or not Row.Enabled then
        raise EOrderConflict.Create('card_integration_disabled');
      if (Row.Environment = CardSimulation) and FCards.FiscalProduction(Establishment) then
        raise EOrderConflict.Create('simulator_forbidden_in_production');
      Request := Default(TPaymentRequest);
      Request.PaymentMethodId := LowerCase(AInput.PaymentMethodId);
      Request.AmountCents := AInput.AmountCents;
      Request.Note := Trim(AInput.Note);
      Request.Items := AInput.Items;
      Intent := Default(TCardIntent);
      Order := FOrders.CheckCardPayment(AContext, OrderId, Request, Intent.CashSessionId);
      if FCards.HasUnknown(OrderId) then
        raise EOrderConflict.Create('card_payment_unknown');
      Kind := '';
      for Method in FCards.Methods(Establishment) do
        if Method.PaymentMethodId = Request.PaymentMethodId then
          Kind := Method.Kind;
      if Kind = '' then
        raise EDomainValidation.Create('card_method_not_integrated');
      if not TCardRules.ValidInstallments(Kind, AInput.Installments) then
        raise EDomainValidation.Create('invalid_field:installments');
      if not FCards.LockTerminal(Establishment, LowerCase(AInput.TerminalId), Terminal) then
        raise EDomainValidation.Create('invalid_reference:terminal_id');
      if FCards.TerminalBusy(Terminal.Id) then
        raise EOrderConflict.Create('terminal_busy');
      if Row.Environment <> CardSimulation then
      begin
        if Terminal.SerialPos = '' then
          raise EDomainValidation.Create('card_terminal_serial_missing');
        // Mínimo documentado pelo Smart TEF para o card de pagamento: R$ 1,00.
        if AInput.AmountCents < 100 then
          raise EDomainValidation.Create('card_amount_below_minimum');
      end;
      Intent.View.Id := NewId;
      Intent.View.OrderId := OrderId;
      Intent.View.PaymentMethodId := Request.PaymentMethodId;
      Intent.View.TerminalId := Terminal.Id;
      Intent.View.Environment := Row.Environment;
      Intent.View.Kind := Kind;
      Intent.View.Status := 'sending';
      Intent.View.AmountCents := AInput.AmountCents;
      Intent.View.Installments := AInput.Installments;
      Intent.View.OrderNumber := Order.Number;
      Intent.View.TableIdentification := Order.TableIdentification;
      Intent.CompanyId := AContext.Scope.CompanyId;
      Intent.EstablishmentId := Establishment;
      Intent.TerminalSerial := Terminal.SerialPos;
      Intent.Note := Request.Note;
      Intent.IdempotencyKey := AInput.IdempotencyKey;
      Intent.Items := ItemsText(AInput.Items);
      Intent.CreatedBy := AContext.Identity.UserId;
      FCards.InsertIntent(Intent);
      Audit('card_payments.start', Intent.View.Id, AContext);
    end);
  if not Replayed then
  begin
    // A intenção já está gravada; a partir daqui qualquer dúvida vira "unknown", sem reenvio.
    try
      Answer := Gateway(Intent.View.Environment).CreateCharge(Account(Intent), Intent.Charge);
      Apply(Intent.EstablishmentId, Intent.View.Id, Answer);
    except
      on E: EGatewayRejected do
        Mark(Intent.EstablishmentId, Intent.View.Id, 'sending', 'failed', E.Message);
      on E: Exception do
        Mark(Intent.EstablishmentId, Intent.View.Id, 'sending', 'unknown', 'card_no_answer');
    end;
  end;
  Result := Reload(Intent.EstablishmentId, Intent.View.Id).View;
end;

function TCardPaymentService.Authorize(const ACaller: TCaller; const AEstablishmentId, APermission,
  AId: string; out AContext: TAccessContext): TCardIntent;
var
  Context: TAccessContext;
  Intent: TCardIntent;
begin
  RunEstablishment(ACaller, AEstablishmentId, APermission, False,
    procedure(AGranted: TAccessContext)
    begin
      Context := AGranted;
      Intent := Load(AGranted.Scope.EstablishmentId, AId, False);
    end);
  AContext := Context;
  Result := Intent;
end;

function TCardPaymentService.Sync(const ACaller: TCaller; const AEstablishmentId, AId: string): TCardPaymentView;
var
  Context: TAccessContext;
  Intent: TCardIntent;
begin
  Intent := Authorize(ACaller, AEstablishmentId, 'payments.write', AId, Context);
  Follow(Intent.EstablishmentId, Intent.View.Id);
  Result := Reload(Intent.EstablishmentId, Intent.View.Id).View;
end;

function TCardPaymentService.Cancel(const ACaller: TCaller; const AEstablishmentId, AId: string): TCardPaymentView;
var
  Context: TAccessContext;
  Intent: TCardIntent;
begin
  Intent := Authorize(ACaller, AEstablishmentId, 'payments.write', AId, Context);
  if Intent.View.Status <> 'pending' then
    raise EOrderConflict.Create('card_cancel_unavailable');
  try
    Apply(Intent.EstablishmentId, Intent.View.Id,
      Gateway(Intent.View.Environment).Cancel(Account(Intent), Intent.Charge));
    InTransaction(
      procedure
      begin
        Audit('card_payments.cancel', Intent.View.Id, Context);
      end);
  except
    on E: EGatewayRejected do
    begin
      Follow(Intent.EstablishmentId, Intent.View.Id);
      raise EOrderConflict.Create('card_cancel_unavailable');
    end;
    on E: EGatewayUnknown do
      raise EOrderConflict.Create('card_no_answer');
  end;
  Result := Reload(Intent.EstablishmentId, Intent.View.Id).View;
end;

function TCardPaymentService.RecordApproved(const ACaller: TCaller; const AEstablishmentId,
  AId: string): TCardPaymentView;
var
  Context: TAccessContext;
  Intent: TCardIntent;
  Session: string;
begin
  Intent := Authorize(ACaller, AEstablishmentId, 'payments.write', AId, Context);
  if Intent.View.Status <> 'approved' then
    raise EOrderConflict.Create('card_not_approved');
  if Intent.View.Reason = 'card_amount_mismatch' then
    raise EOrderConflict.Create('card_amount_mismatch');
  InTransaction(
    procedure
    begin
      Session := FOrders.OpenCashSession(Context);
    end);
  if Session = '' then
    raise EOrderConflict.Create('cash_not_open');
  TryRecord(Context, Intent.View.Id, Session);
  Result := Reload(Intent.EstablishmentId, Intent.View.Id).View;
end;

function TCardPaymentService.Refund(const ACaller: TCaller; const AEstablishmentId, AId: string): TCardPaymentView;
var
  Context: TAccessContext;
  Intent: TCardIntent;
  Previous, Session: string;
begin
  Intent := Authorize(ACaller, AEstablishmentId, 'payments.refund', AId, Context);
  Previous := Intent.View.Status;
  if not MatchStr(Previous, ['approved', 'recorded']) then
    raise EOrderConflict.Create('card_refund_unavailable');
  // Antes de estornar no provedor, confere que o recebimento pode ser desfeito aqui.
  if Intent.View.PaymentId <> '' then
    InTransaction(
      procedure
      var
        Current: TCardIntent;
      begin
        Session := FOrders.CheckCardReversal(Context, Intent.View.OrderId, Intent.View.PaymentId);
        if Session = '' then
          Exit;
        Current := Load(Context.Scope.EstablishmentId, Intent.View.Id, True);
        Current.CashSessionId := Session;
        FCards.UpdateIntent(Current);
      end);
  // Gravado antes da chamada: uma queda no meio deixa o estorno sob acompanhamento.
  Mark(Intent.EstablishmentId, Intent.View.Id, Previous, 'refund_pending', '');
  InTransaction(
    procedure
    begin
      Audit('card_payments.refund', Intent.View.Id, Context);
    end);
  try
    Apply(Intent.EstablishmentId, Intent.View.Id,
      Gateway(Intent.View.Environment).Refund(Account(Intent), Intent.Charge));
  except
    on E: EGatewayRejected do
      Mark(Intent.EstablishmentId, Intent.View.Id, 'refund_pending', Previous, E.Message);
    on E: EGatewayUnknown do
      Mark(Intent.EstablishmentId, Intent.View.Id, 'refund_pending', 'refund_pending', 'card_no_answer');
  end;
  TryReverse(Context, Intent.View.Id);
  Result := Reload(Intent.EstablishmentId, Intent.View.Id).View;
end;

end.
