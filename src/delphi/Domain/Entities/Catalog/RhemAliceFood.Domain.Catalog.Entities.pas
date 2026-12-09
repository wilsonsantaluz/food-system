unit RhemAliceFood.Domain.Catalog.Entities;

// Cadastros do catálogo. Da empresa: categorias, unidades, produtos, grupos de opções e suas
// opções, vínculo produto x grupo, dados fiscais do produto e perfis tributários. Da filial:
// cardápios e seus itens, preços por canal/vigência e disponibilidade de produto.
// Texto vazio = não informado. Dinheiro em centavos; alíquotas em pontos-base.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TCategoryData = record
    Name: string;
    Position: Integer;
  end;

  TCategory = class(TRecordEntity<TCategoryData>)
  strict protected
    procedure Validate(const AData: TCategoryData); override;
  end;

  TUnitOfMeasureData = record
    Code, Description: string;
  end;

  TUnitOfMeasure = class(TRecordEntity<TUnitOfMeasureData>)
  strict protected
    procedure Validate(const AData: TUnitOfMeasureData); override;
  end;

  TProductData = record
    Code, Description, CategoryId, UnitId, Composition: string;
    RequiresPreparation: Boolean;
  end;

  TProduct = class(TRecordEntity<TProductData>)
  strict protected
    procedure Validate(const AData: TProductData); override;
  end;

  TMenuData = record
    Name, Channel: string;
  end;

  TMenu = class(TRecordEntity<TMenuData>)
  strict protected
    procedure Validate(const AData: TMenuData); override;
  end;

  TMenuEntryData = record
    MenuId, ProductId: string;
    Position: Integer;
    Available: TFlagOn;
  end;

  TMenuEntry = class(TRecordEntity<TMenuEntryData>)
  strict protected
    procedure Validate(const AData: TMenuEntryData); override;
  end;

  TOptionGroupData = record
    Question: string;
    MinAnswers, MaxAnswers, MinQuantity, MaxQuantity: Integer;
    Pricing: string;
  end;

  TOptionGroup = class(TRecordEntity<TOptionGroupData>)
  strict protected
    procedure Validate(const AData: TOptionGroupData); override;
  end;

  TOptionGroupItemData = record
    OptionGroupId, ProductId, Description: string;
    AdditionalCents: Int64;
    Included: Boolean;
    Position: Integer;
  end;

  TOptionGroupItem = class(TRecordEntity<TOptionGroupItemData>)
  strict protected
    procedure Validate(const AData: TOptionGroupItemData); override;
  end;

  TPriceData = record
    ProductId, SizeId, Channel, ValidFrom, ValidUntil: string;
    AmountCents: Int64;
  end;

  // Vigência semiaberta [valid_from, valid_until); instantes gravados em UTC com segundos.
  TPrice = class(TRecordEntity<TPriceData>)
  strict protected
    procedure Prepare(var AData: TPriceData); override;
    procedure Validate(const AData: TPriceData); override;
  end;

  TProductAvailabilityData = record
    ProductId: string;
    Available: Boolean;
  end;

  TProductAvailability = class(TRecordEntity<TProductAvailabilityData>)
  strict protected
    procedure Validate(const AData: TProductAvailabilityData); override;
  end;

  TProductFiscalData = record
    ProductId, TaxProfileId, Ncm, Cest, Cfop, Origin, IcmsCst, PisCst, CofinsCst, IbsCbsCst, IbsCbsClass: string;
    ServiceFeeExempt: Boolean;
  end;

  TProductFiscal = class(TRecordEntity<TProductFiscalData>)
  strict protected
    procedure Validate(const AData: TProductFiscalData); override;
  end;

  // Tamanho de um produto (Pequena, Grande, 500 ml...): o preço de cada tamanho vem de prices.size_id.
  TProductSizeData = record
    ProductId, Name, Code: string;
    Position: Integer;
  end;

  TProductSize = class(TRecordEntity<TProductSizeData>)
  strict protected
    procedure Validate(const AData: TProductSizeData); override;
  end;

  TProductOptionGroupData = record
    ProductId, OptionGroupId: string;
    Position: Integer;
  end;

  TProductOptionGroup = class(TRecordEntity<TProductOptionGroupData>)
  strict protected
    procedure Validate(const AData: TProductOptionGroupData); override;
  end;

  TTaxProfileData = record
    Name, Ncm, Cest, Cfop, Origin, IcmsCst: string;
    IcmsRateBps: Integer;
    PisCst: string;
    PisRateBps: Integer;
    CofinsCst: string;
    CofinsRateBps: Integer;
    IbsCbsCst, IbsCbsClass: string;
    IsDefault: Boolean;
  end;

  TTaxProfile = class(TRecordEntity<TTaxProfileData>)
  strict protected
    procedure Validate(const AData: TTaxProfileData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Validation, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

const
  Channels: array[0..1] of string = ('salon', 'delivery');
  Origins: array[0..8] of string = ('0', '1', '2', '3', '4', '5', '6', '7', '8');
  ContributionCsts: array[0..7] of string = ('01', '04', '06', '07', '08', '09', '49', '99');

procedure TCategory.Validate(const AData: TCategoryData);
begin
  CheckText(AData.Name, 'name', True, 80);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

procedure TUnitOfMeasure.Validate(const AData: TUnitOfMeasureData);
begin
  CheckCode(AData.Code, 'code', True, 10);
  CheckText(AData.Description, 'description', True, 60);
end;

procedure TProduct.Validate(const AData: TProductData);
begin
  CheckCode(AData.Code, 'code', True, 30);
  CheckText(AData.Description, 'description', True, 160);
  CheckReference(AData.CategoryId, 'category_id', True);
  CheckReference(AData.UnitId, 'unit_id', True);
  CheckText(AData.Composition, 'composition', False, 500);
end;

procedure TMenu.Validate(const AData: TMenuData);
begin
  CheckText(AData.Name, 'name', True, 80);
  CheckChoice(AData.Channel, 'channel', True, Channels);
end;

procedure TMenuEntry.Validate(const AData: TMenuEntryData);
begin
  CheckReference(AData.MenuId, 'menu_id', True);
  CheckReference(AData.ProductId, 'product_id', True);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

procedure TOptionGroup.Validate(const AData: TOptionGroupData);
begin
  CheckText(AData.Question, 'question', True, 160);
  CheckRange(AData.MinAnswers, 'min_answers', 0, 100);
  CheckRange(AData.MaxAnswers, 'max_answers', 1, 100);
  CheckRange(AData.MinQuantity, 'min_quantity', 0, 9999);
  CheckRange(AData.MaxQuantity, 'max_quantity', 1, 9999);
  CheckChoice(AData.Pricing, 'pricing', True, ['additional', 'average']);
  if AData.MinAnswers > AData.MaxAnswers then
    InvalidField('max_answers');
  if AData.MinQuantity > AData.MaxQuantity then
    InvalidField('max_quantity');
end;

procedure TOptionGroupItem.Validate(const AData: TOptionGroupItemData);
begin
  CheckReference(AData.OptionGroupId, 'option_group_id', True);
  CheckReference(AData.ProductId, 'product_id', False);
  CheckText(AData.Description, 'description', True, 160);
  CheckRange(AData.AdditionalCents, 'additional_cents', 0, 99999999999);
  CheckRange(AData.Position, 'position', 0, 9999);
  if AData.Included and (AData.AdditionalCents <> 0) then
    InvalidField('additional_cents');
end;

function NormalizedInstant(const AValue, AField: string): string;
begin
  if AValue = '' then
    Exit('');
  try
    Result := TResourceValidator.NormalizeInstant(AValue);
  except
    on EResourceValidation do
      raise EDomainValidation.Create('invalid_field:' + AField);
  end;
end;

procedure TPrice.Prepare(var AData: TPriceData);
begin
  AData.ValidFrom := NormalizedInstant(AData.ValidFrom, 'valid_from');
  AData.ValidUntil := NormalizedInstant(AData.ValidUntil, 'valid_until');
end;

procedure TPrice.Validate(const AData: TPriceData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
  CheckReference(AData.SizeId, 'size_id', False);
  CheckChoice(AData.Channel, 'channel', True, Channels);
  if AData.ValidFrom = '' then
    raise EDomainValidation.Create('required_field:valid_from');
  CheckRange(AData.AmountCents, 'amount_cents', 0, 99999999999);
  if (AData.ValidUntil <> '') and (AData.ValidUntil <= AData.ValidFrom) then
    InvalidField('valid_until');
end;

procedure TProductAvailability.Validate(const AData: TProductAvailabilityData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
end;

procedure TProductFiscal.Validate(const AData: TProductFiscalData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
  CheckReference(AData.TaxProfileId, 'tax_profile_id', False);
  CheckDigits(AData.Ncm, 'ncm', False, 8, 8);
  CheckDigits(AData.Cest, 'cest', False, 7, 7);
  CheckDigits(AData.Cfop, 'cfop', False, 4, 4);
  CheckChoice(AData.Origin, 'origin', False, Origins);
  CheckDigits(AData.IcmsCst, 'icms_cst', False, 2, 3);
  CheckDigits(AData.PisCst, 'pis_cst', False, 2, 2);
  CheckDigits(AData.CofinsCst, 'cofins_cst', False, 2, 2);
  CheckDigits(AData.IbsCbsCst, 'ibs_cbs_cst', False, 3, 3);
  CheckDigits(AData.IbsCbsClass, 'ibs_cbs_class', False, 6, 6);
end;

procedure TProductSize.Validate(const AData: TProductSizeData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
  CheckText(AData.Name, 'name', True, 40);
  CheckCode(AData.Code, 'code', False, 30);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

procedure TProductOptionGroup.Validate(const AData: TProductOptionGroupData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
  CheckReference(AData.OptionGroupId, 'option_group_id', True);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

procedure TTaxProfile.Validate(const AData: TTaxProfileData);
begin
  CheckText(AData.Name, 'name', True, 80);
  CheckDigits(AData.Ncm, 'ncm', False, 8, 8);
  CheckDigits(AData.Cest, 'cest', False, 7, 7);
  CheckDigits(AData.Cfop, 'cfop', True, 4, 4);
  CheckChoice(AData.Origin, 'origin', False, Origins);
  CheckChoice(AData.IcmsCst, 'icms_cst', True, ['00', '20', '40', '41', '60', '102', '103', '300', '400', '500', '900']);
  CheckRange(AData.IcmsRateBps, 'icms_rate_bps', 0, 10000);
  CheckChoice(AData.PisCst, 'pis_cst', False, ContributionCsts);
  CheckRange(AData.PisRateBps, 'pis_rate_bps', 0, 10000);
  CheckChoice(AData.CofinsCst, 'cofins_cst', False, ContributionCsts);
  CheckRange(AData.CofinsRateBps, 'cofins_rate_bps', 0, 10000);
  CheckDigits(AData.IbsCbsCst, 'ibs_cbs_cst', False, 3, 3);
  CheckDigits(AData.IbsCbsClass, 'ibs_cbs_class', False, 6, 6);
end;

end.
