unit RhemAliceFood.Api.Floor.Controller;

// Rotas do salão (contratos HTTP inalterados):
//   /v1/establishments/{e}/rooms[/{id}]
//   /v1/establishments/{e}/tables[/{id}]     ?room_id=

interface

uses
  RhemAliceFood.Api.Core.Controller;

type
  TFloorController = class(TApiController)
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Domain.Floor.Entities, RhemAliceFood.Application.Floor.Services, RhemAliceFood.Api.Core.RecordRoutes;

procedure TFloorController.RegisterRoutes;
begin
  TRecordRoutes<TRoomData, TRoom>.Register('/v1/establishments/:establishment_id/rooms', TRoomService, [], []);
  TRecordRoutes<TDiningTableData, TDiningTable>.Register('/v1/establishments/:establishment_id/tables',
    TDiningTableService, ['room_id'], []);
end;

end.
