unit RhemAliceFood.Application.Catalog.MenuPorts;

// Porta de persistência e base dos casos de uso de cardápio.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.Menu;

type
  IMenuRepository = interface
    ['{275CA36A-1E07-5B2E-9DD6-02549BCFCC21}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AMenu: TMenu): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TMenu>;
    procedure Insert(const AMenu: TMenu);
    // False quando a versão esperada não é a atual.
    function Update(const AMenu: TMenu; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TMenuUseCase = class(TScopedUseCase<IMenuRepository>)
  end;

  TMenuUseCaseClass = class of TMenuUseCase;

implementation

end.
