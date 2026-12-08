unit RhemAliceFood.Infrastructure.Catalog.ImageStore;

// Arquivos em <diretório do banco>\images\<id>.bin. O nome vem só de IDs gerados e validados no
// servidor. Backup: copiar banco e pasta juntos.

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Infrastructure.Context.Database;

type
  TFileImageStore = class(TInterfacedObject, IImageStore)
  private
    FDirectory: string;
    function PathOf(const AId: string): string;
  public
    constructor Create(const ADirectory: string);
    procedure Save(const AId: string; const ABytes: TBytes);
    function Load(const AId: string): TBytes;
    procedure Delete(const AId: string);
    class function ForDatabase(const AConfig: TDatabaseConfig): TFileImageStore; static;
  end;

implementation

uses
  System.IOUtils, RhemAliceFood.Domain.Rules.Resources;

constructor TFileImageStore.Create(const ADirectory: string);
begin
  inherited Create;
  FDirectory := ADirectory;
end;

class function TFileImageStore.ForDatabase(const AConfig: TDatabaseConfig): TFileImageStore;
begin
  Result := TFileImageStore.Create(TPath.Combine(ExtractFileDir(AConfig.DatabasePath), 'images'));
end;

function TFileImageStore.PathOf(const AId: string): string;
begin
  if not IsCanonicalId(AId) then raise EArgumentException.Create('invalid_image_id');
  Result := TPath.Combine(FDirectory, AId + '.bin');
end;

procedure TFileImageStore.Save(const AId: string; const ABytes: TBytes);
var Target, Temporary: string;
begin
  Target := PathOf(AId);
  TDirectory.CreateDirectory(FDirectory);
  if TFile.Exists(Target) then raise EInvalidOpException.Create('image_already_exists');
  // Grava em arquivo temporário e renomeia: não fica imagem parcial com o nome final.
  Temporary := Target + '.tmp';
  TFile.WriteAllBytes(Temporary, ABytes);
  TFile.Move(Temporary, Target);
end;

function TFileImageStore.Load(const AId: string): TBytes;
begin
  Result := TFile.ReadAllBytes(PathOf(AId));
end;

procedure TFileImageStore.Delete(const AId: string);
begin
  try
    if TFile.Exists(PathOf(AId)) then TFile.Delete(PathOf(AId));
  except
    on E: Exception do
      // Arquivo órfão sem metadado: registrado no log do servidor para limpeza manual.
      WriteLn(ErrOutput, 'image_delete_failed ' + AId + ' ' + E.ClassName);
  end;
end;

end.
