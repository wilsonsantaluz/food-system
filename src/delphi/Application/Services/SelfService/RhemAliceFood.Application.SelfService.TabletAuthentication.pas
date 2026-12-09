unit RhemAliceFood.Application.SelfService.TabletAuthentication;

// Adaptador que liga pedidos a esta feature.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports;

type
  // Fase 9.4: credencial do tablet conferida na transação do pedido (TOrderService), sobre o
  // mesmo repositório e a mesma conexão; auditoria sem usuário (o terminal vai em resource_id).
  TTabletAuthenticator = class(TInterfacedObject, ITabletAuthenticator)
  private
    FRepository: ITableTerminalRepository;
    FClock: IClock;
  public
    constructor Create(const ARepository: ITableTerminalRepository; const AClock: IClock);
    function Identify(const ASecret: string; out AActor: TTabletActor): Boolean;
    procedure Audit(const AAction, AOutcome: string; const AActor: TTabletActor; const ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

{ TTabletAuthenticator }

constructor TTabletAuthenticator.Create(const ARepository: ITableTerminalRepository; const AClock: IClock);
begin
  inherited Create;
  FRepository := ARepository;
  FClock := AClock;
end;

function TTabletAuthenticator.Identify(const ASecret: string; out AActor: TTabletActor): Boolean;
var
  Identity: TTerminalIdentity;
begin
  AActor := Default(TTabletActor);
  Result := TTerminalRules.ValidSecret(ASecret) and
    FRepository.Identify(SecretHash(ASecret), 'tablet', UtcNowText, Identity);
  if Result then
  begin
    AActor.TerminalId := Identity.TerminalId;
    AActor.CompanyId := Identity.CompanyId;
    AActor.EstablishmentId := Identity.EstablishmentId;
    AActor.TableId := Identity.TableId;
    AActor.AttendanceId := Identity.AttendanceId;
  end;end;

procedure TTabletAuthenticator.Audit(const AAction, AOutcome: string; const AActor: TTabletActor;
  const ARequestId, AOrigin: string);
begin
  FRepository.AuditTablet(AAction, AOutcome, AActor.CompanyId, AActor.EstablishmentId, AActor.TerminalId, ARequestId,
    AOrigin, FClock.UnixSeconds);
end;

end.
