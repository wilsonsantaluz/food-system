unit RhemAliceFood.Application.PublicPanel.Ports;

// Fase F: projeções públicas do salão/retirada e rastreamento individual.
// O painel autentica por credencial de terminal tipo display; o rastreamento usa um token opaco
// por pedido. Nenhuma entidade comercial, evento interno, valor ou dado pessoal sai daqui.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes;

type
  TPublicPanelSettings = record
    DisplayName, Mode, Theme, InstitutionalMessage: string;
    ShowCounter, ShowPickup, ShowDelivery, AudioEnabled: Boolean;
    RefreshSeconds, HighlightSeconds, RemainSeconds, CredentialDays, TrackingAfterHours,
      TrackingAbsoluteHours, Version: Integer;
  end;

  TPublicOrder = record
    OrderId, PublicCode, DisplayLabel, Channel, Status, StatusText, OpenedAt, UpdatedAt,
      ReadyAt, DeliveredAt: string;
    TotalItems, ReadyItems, DeliveredItems: Integer;
    Highlight: Boolean;
  end;

  TPublicEvent = record
    EventType, EventLabel, OccurredAt: string;
  end;

  TPublicTracking = record
    CompanyId, PublicCode, DisplayLabel, Status, StatusText, Message, UpdatedAt, DeliveredAt: string;
    Events: TArray<TPublicEvent>;
  end;

  TPublicPanelSnapshot = record
    Settings: TPublicPanelSettings;
    CompanyName, EstablishmentName, DisplayName: string;
    HasLogo: Boolean;
    Orders: TArray<TPublicOrder>;
    GeneratedAt: string;
  end;

  TIssuedTracking = record
    Token, ExpiresAt: string;
  end;

  EPublicPanelNotFound = class(Exception);
  EPublicPanelConflict = class(Exception);
  EPublicPanelThrottled = class(Exception)
  private
    FRetryAfter: Integer;
  public
    constructor Create(const ARetryAfter: Integer);
    property RetryAfter: Integer read FRetryAfter;
  end;

  IPublicPanelRepository = interface
    ['{D5A8C2F4-9E71-4B3A-8C6D-1F0E7A2B5C94}']
    function ReadSettings(const AEstablishmentId, ANow: string; out ASettings: TPublicPanelSettings;
      out ACompanyId, ACompanyName, AEstablishmentName: string; out AHasLogo: Boolean): Boolean;
    procedure SaveSettings(const AEstablishmentId, ACompanyId: string; const ASettings: TPublicPanelSettings;
      const AExpectedVersion: Integer; const ANow: string);
    function Projection(const AEstablishmentId, AOrderId: string; const ANow: string): TArray<TPublicOrder>;
    function Events(const AOrderId: string): TArray<TPublicEvent>;
    function OrderForTracking(const AEstablishmentId, AOrderId: string; out ACompanyId, AChannel, AStatus,
      ADeliveredAt: string): Boolean;
    procedure RevokeTracking(const AEstablishmentId, AOrderId, AUserId, AReason, AAt: string);
    procedure InsertTracking(const AEstablishmentId, ACompanyId, AOrderId, AUserId, AHash, AAt,
      AExpiresAt: string);
    function FindTracking(const AHash, ANow: string; out AEstablishmentId, ACompanyId, AOrderId,
      AExpiresAt, ARevokedAt: string): Boolean;
    procedure TouchTracking(const AHash, ANow: string);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    function ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
    procedure SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
    procedure ClearAttempt(const AKey, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

constructor EPublicPanelThrottled.Create(const ARetryAfter: Integer);
begin
  inherited Create('tracking_temporarily_limited');
  FRetryAfter := ARetryAfter;
end;

end.
