unit RhemAliceFood.Domain.Interfaces.EstablishmentRepository;

interface

uses
  RhemAliceFood.Domain.Interfaces.Common, RhemAliceFood.Domain.Entities.Establishment;

type
  IEstablishmentRepository = interface
    ['{5B0C0E7A-3C51-4E8F-9A1D-6F2B7C4D8E03}']
    function New: TEstablishment;
    function FindById(const AId: string): TEstablishment;
    // ParentId da consulta filtra por empresa.
    function List(const AQuery: TListQuery): TListResult<TEstablishment>;
    procedure Add(const AEstablishment: TEstablishment);
    procedure Update(const AEstablishment: TEstablishment);
  end;

implementation

end.
