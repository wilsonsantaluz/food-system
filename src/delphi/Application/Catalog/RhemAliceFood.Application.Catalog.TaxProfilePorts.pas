unit RhemAliceFood.Application.Catalog.TaxProfilePorts;

// Porta de persistência e base dos casos de uso de perfil tributário.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.TaxProfile;

type
  ITaxProfileRepository = interface
    ['{0E5F1861-54F6-5365-932F-FDA3A0588405}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ATaxProfile: TTaxProfile): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TTaxProfile>;
    procedure Insert(const ATaxProfile: TTaxProfile);
    // False quando a versão esperada não é a atual.
    function Update(const ATaxProfile: TTaxProfile; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TTaxProfileUseCase = class(TScopedUseCase<ITaxProfileRepository>)
  end;

  TTaxProfileUseCaseClass = class of TTaxProfileUseCase;

implementation

end.
