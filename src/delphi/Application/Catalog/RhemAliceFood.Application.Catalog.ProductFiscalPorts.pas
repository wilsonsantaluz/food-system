unit RhemAliceFood.Application.Catalog.ProductFiscalPorts;

// Porta de persistência e base dos casos de uso de dados fiscais do produto.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.ProductFiscal;

type
  IProductFiscalRepository = interface
    ['{326DBB8E-B257-5B9D-8286-4FA4E35F0D70}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductFiscal: TProductFiscal): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductFiscal>;
    procedure Insert(const AProductFiscal: TProductFiscal);
    // False quando a versão esperada não é a atual.
    function Update(const AProductFiscal: TProductFiscal; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TProductFiscalUseCase = class(TScopedUseCase<IProductFiscalRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AProductFiscal, APrevious: TProductFiscal; const AIsNew: Boolean);
  end;

  TProductFiscalUseCaseClass = class of TProductFiscalUseCase;

implementation

procedure TProductFiscalUseCase.CheckReferences(const AProductFiscal, APrevious: TProductFiscal; const AIsNew: Boolean);
begin
  if AProductFiscal.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AProductFiscal.CompanyId, '',
      AProductFiscal.ProductId), 'product_id', AIsNew or (AProductFiscal.ProductId <> APrevious.ProductId));
  if AProductFiscal.TaxProfileId <> '' then
    CheckTarget(FRepository.ReferenceState('tax_profile_id', AProductFiscal.CompanyId, '',
      AProductFiscal.TaxProfileId), 'tax_profile_id', AIsNew or (AProductFiscal.TaxProfileId <> APrevious.TaxProfileId));
end;

end.
