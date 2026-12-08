unit RhemAliceFood.Application.Core.ScopedUseCase;

// Legado: caso de uso de um repositório sobre TScopedService. Os contextos ainda não migrados
// para serviços de aplicação (ADR-0028) derivam daqui; sai quando o último migrar.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service;

type
  TScopedUseCase<TRepository: IInterface> = class(TScopedService)
  protected
    FRepository: TRepository;
    procedure RunCompany(const AToken, ACompanyId, APermission: string; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>); overload;
    procedure RunEstablishment(const AToken, AEstablishmentId, APermission: string; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>); overload;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: TRepository; const ADirectory: IScopeDirectory;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator); virtual;
    destructor Destroy; override;
  end;

implementation

constructor TScopedUseCase<TRepository>.Create(const AWork: IUnitOfWork; const ARepository: TRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FRepository := ARepository;
end;

destructor TScopedUseCase<TRepository>.Destroy;
begin
  FRepository := Default(TRepository);
  inherited;
end;

procedure TScopedUseCase<TRepository>.RunCompany(const AToken, ACompanyId, APermission: string;
  const ABranchRead: Boolean; const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
begin
  RunCompany(TCaller.Create(AToken, ARequestId, AOrigin), ACompanyId, APermission, ABranchRead, AAction);
end;

procedure TScopedUseCase<TRepository>.RunEstablishment(const AToken, AEstablishmentId, APermission: string;
  const ABranchRead: Boolean; const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
begin
  RunEstablishment(TCaller.Create(AToken, ARequestId, AOrigin), AEstablishmentId, APermission, ABranchRead,
    AAction);
end;

end.
