unit RhemAliceFood.Application.Organization.DemoData;

// Dados de demonstração (restaurante fictício) a pedido do administrador da instalação, pelo
// assistente inicial. Fluxo: autenticar -> autorizar (instalação, users.write) -> confirmar a
// transação -> carregar. A carga roda fora da transação do pedido porque a migração de exemplo
// exige uma conexão sem transação ativa. Repetir não duplica nada (histórico sample_migrations).

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service;

type
  TDemoDataResult = record
    CompanyId: string;
    // Fotos de demonstração gravadas agora (0 quando já existiam ou a pasta não veio no pacote).
    Images: Integer;
  end;

  // Porta implementada pela infraestrutura (migração de exemplo e cópia das fotos).
  IDemoDataLoader = interface
    ['{7D2C91B4-3E58-4A06-9F1D-B64A20C8E573}']
    function Load: TDemoDataResult;
  end;

  TDemoDataService = class
  strict private
    FWork: IUnitOfWork;
    FLoader: IDemoDataLoader;
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
  public
    constructor Create(const AWork: IUnitOfWork; const ALoader: IDemoDataLoader; const AAuthorizer: IAuthorizer;
      const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function Load(const ACaller: TCaller): TDemoDataResult;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Transactions;

constructor TDemoDataService.Create(const AWork: IUnitOfWork; const ALoader: IDemoDataLoader;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FLoader := ALoader;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

destructor TDemoDataService.Destroy;
begin
  // Quem usa a conexão do contexto sai antes dele.
  FLoader := nil;
  FSessions := nil;
  FAuthorizer := nil;
  FWork := nil;
  inherited;
end;

function TDemoDataService.Load(const ACaller: TCaller): TDemoDataResult;
var
  Identity: TSessionIdentity;
begin
  Identity := FSessions.Authenticate(ACaller.Token, ACaller.Origin, ACaller.RequestId);
  FWork.BeginTransaction;
  try
    FAuthorizer.Demand(Identity, 'users.write', Default(TRecordScope), False, ACaller.RequestId, ACaller.Origin);
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
  Result := FLoader.Load;
end;

end.
