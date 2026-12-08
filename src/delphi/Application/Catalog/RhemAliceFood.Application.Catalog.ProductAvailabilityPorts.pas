unit RhemAliceFood.Application.Catalog.ProductAvailabilityPorts;

// Porta de persistência e base dos casos de uso de disponibilidade.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.ProductAvailability;

type
  IProductAvailabilityRepository = interface
    ['{37866451-BF84-5535-BAC9-F4A6FD5297ED}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductAvailability: TProductAvailability): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductAvailability>;
    procedure Insert(const AProductAvailability: TProductAvailability);
    // False quando a versão esperada não é a atual.
    function Update(const AProductAvailability: TProductAvailability; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TProductAvailabilityUseCase = class(TScopedUseCase<IProductAvailabilityRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AProductAvailability, APrevious: TProductAvailability; const AIsNew: Boolean);
  end;

  TProductAvailabilityUseCaseClass = class of TProductAvailabilityUseCase;

implementation

procedure TProductAvailabilityUseCase.CheckReferences(const AProductAvailability, APrevious: TProductAvailability; const AIsNew: Boolean);
begin
  if AProductAvailability.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AProductAvailability.CompanyId, AProductAvailability.EstablishmentId,
      AProductAvailability.ProductId), 'product_id', AIsNew or (AProductAvailability.ProductId <> APrevious.ProductId));
end;

end.
