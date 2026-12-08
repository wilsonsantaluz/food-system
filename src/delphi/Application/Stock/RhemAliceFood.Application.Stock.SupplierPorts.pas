unit RhemAliceFood.Application.Stock.SupplierPorts;

// Porta de persistência e base dos casos de uso de fornecedor.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Stock.Supplier;

type
  ISupplierRepository = interface
    ['{A45ED30D-710C-5A65-A8BC-E8E477C119F2}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ASupplier: TSupplier): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TSupplier>;
    procedure Insert(const ASupplier: TSupplier);
    // False quando a versão esperada não é a atual.
    function Update(const ASupplier: TSupplier; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TSupplierUseCase = class(TScopedUseCase<ISupplierRepository>)
  end;

  TSupplierUseCaseClass = class of TSupplierUseCase;

implementation

end.
