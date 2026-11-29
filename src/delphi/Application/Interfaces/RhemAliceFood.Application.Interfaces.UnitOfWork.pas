unit RhemAliceFood.Application.Interfaces.UnitOfWork;

interface

type
  IUnitOfWork = interface
    ['{7D632C53-CDF8-46AE-94A9-EFA0B35342A9}']
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
  end;

implementation

end.
