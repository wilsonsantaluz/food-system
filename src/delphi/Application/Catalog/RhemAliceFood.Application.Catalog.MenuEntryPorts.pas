unit RhemAliceFood.Application.Catalog.MenuEntryPorts;

// Porta de persistência e base dos casos de uso de item de cardápio.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.MenuEntry;

type
  IMenuEntryRepository = interface
    ['{28D0B20F-9EC2-5BBA-AA36-4978D1DACDF8}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AMenuEntry: TMenuEntry): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TMenuEntry>;
    procedure Insert(const AMenuEntry: TMenuEntry);
    // False quando a versão esperada não é a atual.
    function Update(const AMenuEntry: TMenuEntry; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TMenuEntryUseCase = class(TScopedUseCase<IMenuEntryRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AMenuEntry, APrevious: TMenuEntry; const AIsNew: Boolean);
  end;

  TMenuEntryUseCaseClass = class of TMenuEntryUseCase;

implementation

procedure TMenuEntryUseCase.CheckReferences(const AMenuEntry, APrevious: TMenuEntry; const AIsNew: Boolean);
begin
  if AMenuEntry.MenuId <> '' then
    CheckTarget(FRepository.ReferenceState('menu_id', AMenuEntry.CompanyId, AMenuEntry.EstablishmentId,
      AMenuEntry.MenuId), 'menu_id', AIsNew or (AMenuEntry.MenuId <> APrevious.MenuId));
  if AMenuEntry.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AMenuEntry.CompanyId, AMenuEntry.EstablishmentId,
      AMenuEntry.ProductId), 'product_id', AIsNew or (AMenuEntry.ProductId <> APrevious.ProductId));
end;

end.
