unit RhemAliceFood.Domain.Catalog.Views;

// Leituras do catálogo (resumo e cardápio vigente) e imagens de produto, com as portas.

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Listing;

type
  TMenuViewItem = record
    MenuId, MenuName, ProductId, Code, Description, CategoryName, UnitCode: string;
    Position: Integer;
    HasPrice: Boolean;
    AmountCents: Int64;
    ImageId: string;
  end;

  TCategoryCount = record
    CategoryName: string;
    Count: Integer;
  end;

  TCatalogSummary = record
    Categories, Units, Products, ActiveProducts: Integer;
    ProductsByCategory: TArray<TCategoryCount>;
  end;

  TProductImage = record
    Id, ProductId, MediaType, Sha256, CreatedAt: string;
    ByteSize, Width, Height, Position: Integer;
  end;

  // Armazenamento dos arquivos de imagem (fora do banco, no diretório de dados).
  IImageStore = interface
    ['{6D41A2E7-0C93-4B5F-8E1A-3F29C7B05D84}']
    procedure Save(const AId: string; const ABytes: TBytes);
    function Load(const AId: string): TBytes;
    procedure Delete(const AId: string);
  end;

  ICatalogViews = interface
    ['{91C7E4B2-5A38-4D06-B9F1-2E8A7C13D5F9}']
    function MenuView(const ACompanyId, AEstablishmentId, AChannel, AAt: string): TArray<TMenuViewItem>;
    function Summary(const ACompanyId: string): TCatalogSummary;
    function ProductState(const ACompanyId, AProductId: string): TReferenceState;
    function ListImages(const ACompanyId, AProductId: string): TArray<TProductImage>;
    function FindImage(const ACompanyId, AId: string; out AImage: TProductImage): Boolean;
    procedure InsertImage(const ACompanyId: string; const AImage: TProductImage);
    procedure DeleteImage(const ACompanyId, AId: string);
  end;

implementation

end.
