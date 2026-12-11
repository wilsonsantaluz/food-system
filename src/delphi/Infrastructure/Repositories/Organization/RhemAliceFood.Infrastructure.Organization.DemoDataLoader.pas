unit RhemAliceFood.Infrastructure.Organization.DemoDataLoader;

// Aplica a migração de exemplo (histórico sample_migrations) e copia as fotos de demonstração
// de <pasta dos programas>\demo-images\<Código>.jpg para <banco>\images\<id>.bin, só para as
// imagens que a migração gravou e que ainda não têm arquivo. Sem a pasta, o exemplo segue sem fotos.

interface

uses
  FireDAC.Comp.Client, RhemAliceFood.Application.Organization.DemoData, RhemAliceFood.Infrastructure.Core.Database;

type
  TDemoDataLoader = class(TInterfacedObject, IDemoDataLoader)
  strict private
    FConnection: TFDConnection;
    FConfig: TDatabaseConfig;
    FSourceDir: string;
    function CopyImages: Integer;
  public
    constructor Create(const AConnection: TFDConnection; const AConfig: TDatabaseConfig; const ASourceDir: string);
    function Load: TDemoDataResult;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, RhemAliceFood.Infrastructure.Migrations.Runner,
  RhemAliceFood.Infrastructure.Migrations.SampleData;

constructor TDemoDataLoader.Create(const AConnection: TFDConnection; const AConfig: TDatabaseConfig;
  const ASourceDir: string);
begin
  inherited Create;
  FConnection := AConnection;
  FConfig := AConfig;
  FSourceDir := ASourceDir;
end;

function TDemoDataLoader.CopyImages: Integer;
var
  Image: TSampleImage;
  Photo, ImagesDir, Target: string;
begin
  Result := 0;
  if not TDirectory.Exists(FSourceDir) then
    Exit;
  ImagesDir := TPath.Combine(ExtractFileDir(FConfig.DatabasePath), 'images');
  for Image in SampleImages do
  begin
    Photo := TPath.Combine(FSourceDir, Image.Code + '.jpg');
    if not TFile.Exists(Photo) then
      Continue;
    if Integer(FConnection.ExecSQLScalar('SELECT COUNT(*) FROM product_images WHERE id = :i', [Image.Id])) = 0 then
      Continue;
    Target := TPath.Combine(ImagesDir, Image.Id + '.bin');
    if TFile.Exists(Target) then
      Continue;
    TDirectory.CreateDirectory(ImagesDir);
    TFile.Copy(Photo, Target);
    Inc(Result);
  end;
end;

function TDemoDataLoader.Load: TDemoDataResult;
begin
  TMigrationRunner.Apply(FConnection, TSampleMigrations.All, 'sample_migrations');
  Result.CompanyId := SampleCompanyId;
  Result.Images := CopyImages;
end;

end.
