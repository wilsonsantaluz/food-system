unit RhemAliceFood.Application.Fiscal.DocumentPorts;

// Caso de uso: NFC-e do pedido (Fase 8). Fluxo herdado do gb_dfe (nfeserver), agora no sistema:
//
// 1. Transação curta: autoriza, confere o pedido pago e os parâmetros da filial, reserva o número
//    (establishment_fiscal.nfce_next_number, linha travada) e grava o documento "pending".
// 2. Fora da transação (ADR-0013): monta, assina e valida o XML; grava a chave e o XML antes de
//    enviar (se o processo cair, a nota não se perde); transmite.
// 3. Resposta:
//    100/150            autorizada: protocolo e nfeProc.
//    204/539            duplicidade: consulta a chave (ou a citada na mensagem, quando o código
//                       numérico diverge) e adota o protocolo, como o gb_dfe fazia.
//    sem comunicação,
//    108/109            contingência offline (tpEmis 9): a nota é refeita com dhCont/xJust, sai
//                       impressa e fica "contingency" até ser transmitida.
//    110/301/302        denegada (o número fica usado).
//    demais             rejeitada: código e motivo gravados; corrige-se o cadastro e retransmite
//                       com o mesmo número.
//    Falha ao montar    rejeitada sem código (dados fiscais do produto ou da filial).
// 4. Autorizada ou em contingência: o DANFE NFC-e entra na fila de impressão (kind fiscal).
//
// Retransmissão manual ou em lote (pendentes e contingências), consulta (detecta cancelamento),
// cancelamento (evento 110111) e inutilização de faixa. Pedido que nunca foi pago não emite.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings;

type
  TFiscalDocument = record
    Id, CompanyId, EstablishmentId, OrderId, Status, AccessKey, IssuedAt, AuthorizedAt, Protocol: string;
    StatusReason, CustomerDocument, QrCode, ConsultUrl, CancelProtocol, CancelReason, CancelledAt: string;
    ContingencyAt, ContingencyReason, LastAttemptAt, CreatedAt, Xml: string;
    Model, Series, Number, Environment, EmissionType, StatusCode, Attempts, Version, OrderNumber: Integer;
    TotalCents: Int64;
  end;

  TFiscalInvalidation = record
    Id, Status, Reason, StatusReason, Protocol, CreatedAt: string;
    Series, FirstNumber, LastNumber, StatusCode, Environment: Integer;
  end;

  // Tributação resolvida de um item do pedido (product_fiscal → perfil do produto → perfil padrão).
  TItemTax = record
    ItemId, Ncm, Cest, Cfop, Origin, IcmsCst, PisCst, CofinsCst: string;
    IcmsRateBps, PisRateBps, CofinsRateBps: Integer;
  end;

  TRetransmitSummary = record
    Processed, Authorized, Contingency, Pending, Rejected: Integer;
  end;

  TFiscalEventResult = record
    Document: TFiscalDocument;
    Code: Integer;
    Reason, Protocol: string;
  end;

  // Recusa da SEFAZ num evento (cancelamento, inutilização): 422 com código e motivo.
  EFiscalEventRejected = class(Exception);

  IFiscalDocumentRepository = interface
    ['{3E7A1C95-2B48-4D0F-9A63-8C1E5F7D2B40}']
    function FindByOrder(const AEstablishmentId, AOrderId: string; out ADocument: TFiscalDocument): Boolean;
    function Find(const AEstablishmentId, AId: string; const AWithXml: Boolean; out ADocument: TFiscalDocument): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function List(const AEstablishmentId, AStatus: string; const ALimit: Integer): TArray<TFiscalDocument>;
    // Trava a configuração da filial e reserva o próximo número (série e número).
    function ReserveNumber(const AEstablishmentId: string; out ASeries, ANumber: Integer): Boolean;
    function ItemTaxes(const ACompanyId, AOrderId: string): TArray<TItemTax>;
    procedure Insert(const ADocument: TFiscalDocument);
    procedure Save(const ADocument: TFiscalDocument);
    procedure InsertEvent(const AEstablishmentId, ADocumentId, AKind: string; const ACode: Integer;
      const AReason, AProtocol, AUserId: string);
    // Números usados (não rejeitados) dentro da faixa; para recusar inutilização de nota válida.
    function NumbersInUse(const AEstablishmentId: string; const ASeries, AFirst, ALast, AEnvironment: Integer): Integer;
    procedure InsertInvalidation(const ACompanyId, AEstablishmentId: string; const AInvalidation: TFiscalInvalidation;
      const AUserId: string);
    function Invalidations(const AEstablishmentId: string): TArray<TFiscalInvalidation>;
    // Logotipo da empresa (DANFE).
    procedure SaveLogo(const ACompanyId, AMediaType: string; const AContent: TBytes; const AUserId: string);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    procedure DeleteLogo(const ACompanyId: string);
  end;

implementation



end.
