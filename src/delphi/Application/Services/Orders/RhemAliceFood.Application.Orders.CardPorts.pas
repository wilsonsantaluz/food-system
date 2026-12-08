unit RhemAliceFood.Application.Orders.CardPorts;

// Porta da autorização financeira externa (maquininha) e persistência das cobranças. O simulador e
// o Smart TEF implementam o mesmo contrato IPaymentGateway; as regras não mudam entre eles.

interface

uses
  System.SysUtils;

type
  TGatewayState = (gsPending, gsProcessing, gsApproved, gsDeclined, gsCancelled, gsRefundPending,
    gsRefunded, gsRefundRejected, gsNotFound, gsUnrecognized);

  // Credenciais já decifradas: existem só no servidor, durante a chamada.
  TGatewayAccount = record
    EstablishmentId, Environment, StoreToken, GatewayKey: string;
  end;

  TCardCharge = record
    IntentId, TerminalId, TerminalSerial, Kind, ExternalId: string;
    AmountCents: Int64;
    Installments, OrderNumber: Integer;
    TableIdentification, MethodDescription: string;
  end;

  TCardResult = record
    State: TGatewayState;
    ExternalId, Nsu, AuthorizationCode, Brand, Acquirer, AcquirerDocument, Reason: string;
    // Valor confirmado pelo provedor; 0 = não informado.
    AmountCents: Int64;
  end;

  // Não se sabe se o provedor recebeu o pedido (rede, tempo esgotado, erro interno): nunca reenviar.
  EGatewayUnknown = class(Exception);
  // Recusa definitiva do provedor: nada foi criado ou alterado. A mensagem é um código curto.
  EGatewayRejected = class(Exception);

  IPaymentGateway = interface
    ['{2B6C0D84-71EA-4C39-9F0B-5A8D3E2C1B47}']
    function CreateCharge(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    // Consulta pela identificação da própria cobrança; gsNotFound se o provedor não a conhece.
    function Query(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Cancel(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Refund(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
  end;

  TCardSettingsRow = record
    Enabled, BlockManual: Boolean;
    Environment: string;
    StoreToken, GatewayKey: TBytes; // cifrados
  end;

  TCardTerminal = record
    Id, Name, SerialPos, SimulatorKey: string;
    Active: Boolean;
  end;

  TCardMethod = record
    PaymentMethodId, Kind: string;
  end;

  TCardPaymentView = record
    Id, OrderId, PaymentMethodId, TerminalId, Environment, Kind, Status, Reason: string;
    AmountCents: Int64;
    Installments, OrderNumber: Integer;
    TableIdentification, MethodDescription, TerminalName: string;
    ExternalId, Nsu, AuthorizationCode, Brand, Acquirer, PaymentId, CreatedAt: string;
    // Nota ainda autorizada de um recebimento estornado.
    FiscalDocumentId: string;
  end;

  // Linha completa da cobrança: o que a tela vê mais o necessário para lançar o recebimento.
  TCardIntent = record
    View: TCardPaymentView;
    CompanyId, EstablishmentId, CashSessionId, TerminalSerial: string;
    Note, IdempotencyKey, Items, CreatedBy, AcquirerDocument: string;
    AgeSeconds: Int64; // desde a última mudança
    function Charge: TCardCharge;
  end;

  TSimulatorCharge = record
    Id, State, Kind, TableIdentification, MethodDescription: string;
    AmountCents: Int64;
    Installments, OrderNumber: Integer;
  end;

  TSimulatorScreen = record
    TerminalName: string;
    Charges: TArray<TSimulatorCharge>;
  end;

  // O que a pessoa faz na maquininha virtual. Só terminais de filial em simulação.
  ICardSimulator = interface
    ['{93D5C1A8-2F47-4B0E-A6C9-7E15B8D40F62}']
    function Screen(const AKey: string; out AScreen: TSimulatorScreen): Boolean;
    function Act(const AKey, AIntentId, AAction: string; out AEstablishmentId: string): Boolean;
  end;

  // Credenciais do provedor cifradas em repouso.
  ICardSecrets = interface
    ['{6A2F9D31-8B54-4E07-A1C3-5D9E7B20F486}']
    function Protect(const AData: TBytes): TBytes;
    function Unprotect(const AData: TBytes): TBytes;
  end;

  ICardPaymentRepository = interface
    ['{E4A1B7D2-5C38-4F90-8B6E-3D2A9C7F1058}']
    function LoadSettings(const AEstablishmentId: string; out ARow: TCardSettingsRow): Boolean;
    procedure SaveSettings(const ACompanyId, AEstablishmentId: string; const ARow: TCardSettingsRow);
    function Terminals(const AEstablishmentId: string): TArray<TCardTerminal>;
    procedure SaveTerminal(const ACompanyId, AEstablishmentId: string; const ATerminal: TCardTerminal);
    // Trava o terminal até o fim da transação; False se não existir ou estiver inativo.
    function LockTerminal(const AEstablishmentId, AId: string; out ATerminal: TCardTerminal): Boolean;
    function TerminalBusy(const ATerminalId: string): Boolean;
    function Methods(const AEstablishmentId: string): TArray<TCardMethod>;
    procedure ReplaceMethods(const AEstablishmentId: string; const AMethods: TArray<TCardMethod>);
    function FiscalProduction(const AEstablishmentId: string): Boolean;
    procedure InsertIntent(const AIntent: TCardIntent);
    function FindIntent(const AEstablishmentId, AId: string; const ALock: Boolean;
      out AIntent: TCardIntent): Boolean;
    function FindIntentByKey(const AOrderId, AKey: string; out AIntent: TCardIntent): Boolean;
    procedure UpdateIntent(const AIntent: TCardIntent);
    function HasUnknown(const AOrderId: string): Boolean;
    function Intents(const AEstablishmentId, AOrderId: string): TArray<TCardPaymentView>;
    // Cobranças de todas as filiais que o servidor ainda precisa acompanhar.
    function Watched: TArray<TCardIntent>;
  end;

implementation

function TCardIntent.Charge: TCardCharge;
begin
  Result := Default(TCardCharge);
  Result.IntentId := View.Id;
  Result.TerminalId := View.TerminalId;
  Result.TerminalSerial := TerminalSerial;
  Result.Kind := View.Kind;
  Result.ExternalId := View.ExternalId;
  Result.AmountCents := View.AmountCents;
  Result.Installments := View.Installments;
  Result.OrderNumber := View.OrderNumber;
  Result.TableIdentification := View.TableIdentification;
  Result.MethodDescription := View.MethodDescription;
end;

end.
