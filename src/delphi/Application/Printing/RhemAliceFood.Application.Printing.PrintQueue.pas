unit RhemAliceFood.Application.Printing.PrintQueue;

// Adaptador que liga pedidos a esta feature.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Rules.Printing, RhemAliceFood.Application.Printing.Ports;

type
  // Implementa a fila que o serviço de pedidos chama ao enviar itens à produção.
  TProductionQueue = class(TInterfacedObject, IOrderPrintQueue)
  private
    FRepository: IPrintRepository;
  public
    constructor Create(const ARepository: IPrintRepository);
    procedure OrderSent(const AOrder: TOrder; const AItemIds: TArray<string>; const AUserId: string;
      const ATerminalId: string = '');
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Core.Formats;

{ TProductionQueue }

constructor TProductionQueue.Create(const ARepository: IPrintRepository);
begin
  inherited Create;
  FRepository := ARepository;
end;

procedure TProductionQueue.OrderSent(const AOrder: TOrder; const AItemIds: TArray<string>; const AUserId,
  ATerminalId: string);
begin
  EnqueueProduction(FRepository, AOrder, AItemIds, 'auto', False, True, AUserId, ATerminalId);
end;

end.
