unit RhemAliceFood.Application.Floor.RoomPorts;

// Porta de persistência e base dos casos de uso de ambiente.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Floor.Room;

type
  IRoomRepository = interface
    ['{D45EBA02-466E-5F86-A1B5-D225B1214144}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ARoom: TRoom): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TRoom>;
    procedure Insert(const ARoom: TRoom);
    // False quando a versão esperada não é a atual.
    function Update(const ARoom: TRoom; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TRoomUseCase = class(TScopedUseCase<IRoomRepository>)
  end;

  TRoomUseCaseClass = class of TRoomUseCase;

implementation

end.
