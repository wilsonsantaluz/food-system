unit RhemAliceFood.Application.Floor.DiningTablePorts;

// Porta de persistência e base dos casos de uso de mesa.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Floor.DiningTable;

type
  IDiningTableRepository = interface
    ['{BF85B649-665E-5489-8614-7976649AA366}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ADiningTable: TDiningTable): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TDiningTable>;
    procedure Insert(const ADiningTable: TDiningTable);
    // False quando a versão esperada não é a atual.
    function Update(const ADiningTable: TDiningTable; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TDiningTableUseCase = class(TScopedUseCase<IDiningTableRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const ADiningTable, APrevious: TDiningTable; const AIsNew: Boolean);
  end;

  TDiningTableUseCaseClass = class of TDiningTableUseCase;

implementation

procedure TDiningTableUseCase.CheckReferences(const ADiningTable, APrevious: TDiningTable; const AIsNew: Boolean);
begin
  if ADiningTable.RoomId <> '' then
    CheckTarget(FRepository.ReferenceState('room_id', ADiningTable.CompanyId, ADiningTable.EstablishmentId,
      ADiningTable.RoomId), 'room_id', AIsNew or (ADiningTable.RoomId <> APrevious.RoomId));
end;

end.
