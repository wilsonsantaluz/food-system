unit RhemAliceFood.Api.Reports.Module;

// Composição da feature Reports: caso de uso por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TReportsModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Reports.GetSalesReport,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Infrastructure.Reports.Repository,
  RhemAliceFood.Infrastructure.Organization.Authorizer;

class function TReportsModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TGetSalesReport,
        function: TObject
        var
          Database: TDbUnitOfWork;
          Work: IUnitOfWork;
        begin
          Database := TDbUnitOfWork.Create(Context.Config);
          Work := Database;
          Result := TGetSalesReport.Create(Work, TSalesReportRepository.Create(Database.Connection),
            TScopedAuthorizer.Create(Database.Connection, Context.IdleSeconds),
            Context.Security.CreateAuthenticator);
        end);
    end;
end;

end.
