unit RhemAliceFood.Desktop.Core.Icons;

// Módulo de dados com os ícones do administrativo (TImageCollection), um por variante
// de cor: Light (fundos escuros/menu lateral), Dark (tema claro), Accent e White.
// Formulários e frames usam TVirtualImageList apontando para estas coleções; o
// TVirtualImageList escala os ícones conforme o DPI do monitor.
// Os PNG são gerados a partir dos SVG originais por scripts\generate-icons.cmd.

interface

uses
  System.Classes, Vcl.BaseImageCollection, Vcl.ImageCollection;

type
  TIconsModule = class(TDataModule)
    ImageCollectionLight: TImageCollection;
    ImageCollectionDark: TImageCollection;
    ImageCollectionAccent: TImageCollection;
    ImageCollectionWhite: TImageCollection;
  public
    // Coleção adequada ao tema atual para ícones sobre superfícies do conteúdo.
    function ForSurface(const ADark: Boolean): TImageCollection;
  end;

var
  IconsModule: TIconsModule;

implementation

{%CLASSGROUP 'Vcl.Controls.TControl'}

{$R *.dfm}

function TIconsModule.ForSurface(const ADark: Boolean): TImageCollection;
begin
  if ADark then Result := ImageCollectionLight else Result := ImageCollectionDark;
end;

end.
