unit RhemAliceFood.Application.Catalog.PricePorts;

// Porta de persistência e base dos casos de uso de preço.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.Price;

type
  IPriceRepository = interface
    ['{3E1D74F5-C999-5A67-9ED3-5CE9A9DF70EC}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out APrice: TPrice): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TPrice>;
    procedure Insert(const APrice: TPrice);
    // False quando a versão esperada não é a atual.
    function Update(const APrice: TPrice; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TPriceUseCase = class(TScopedUseCase<IPriceRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const APrice, APrevious: TPrice; const AIsNew: Boolean);
  end;

  TPriceUseCaseClass = class of TPriceUseCase;

implementation

procedure TPriceUseCase.CheckReferences(const APrice, APrevious: TPrice; const AIsNew: Boolean);
begin
  if APrice.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', APrice.CompanyId, APrice.EstablishmentId,
      APrice.ProductId), 'product_id', AIsNew or (APrice.ProductId <> APrevious.ProductId));
end;

end.
