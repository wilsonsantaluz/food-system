unit RhemAliceFood.Application.Stock.OrderStockConsumer;

// Adaptador que liga pedidos a esta feature.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  // Adaptador injetado em TOrderService. Compartilha a MESMA unidade de trabalho/conexão do
  // pedido: a baixa roda dentro da transação do pagamento e o rollback do pagamento desfaz a
  // baixa. O serviço interno não autentica de novo (o contexto já veio autorizado pelo pedido).
  TOrderStockConsumer = class(TInterfacedObject, IOrderStockConsumer)
  private
    FService: TStockUseCase;
  public
    constructor Create(const AService: TStockUseCase);
    destructor Destroy; override;
    procedure ConsumeOrder(const AContext: TAccessContext; const AOrderId: string;
      const ALines: TArray<TOrderStockLine>);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

constructor TOrderStockConsumer.Create(const AService: TStockUseCase);
begin
  inherited Create;
  FService := AService;
end;

destructor TOrderStockConsumer.Destroy;
begin
  FService.Free;
  inherited;
end;

procedure TOrderStockConsumer.ConsumeOrder(const AContext: TAccessContext; const AOrderId: string;
  const ALines: TArray<TOrderStockLine>);
begin
  if FService = nil then Exit;
  FService.ConsumeOrderWithin(AContext, AOrderId, ALines);
end;

end.
