unit RhemAliceFood.Desktop.Catalog.Tests;

// Controllers do catálogo (validação, opções e imagens) com gateway falso.

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, System.Generics.Collections,
  RhemAliceFood.Desktop.Catalog.Gateway, RhemAliceFood.Desktop.Catalog.Controller,
  RhemAliceFood.Desktop.Catalog.OptionsController, RhemAliceFood.Desktop.Catalog.MenusController;

type
  [TestFixture]
  TCatalogControllerTests = class
  private
    FGateway: ICatalogGateway;
    function Provider: TFunc<ICatalogGateway>;
    function Catalog: TCatalogController;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure ProductReportsEveryMissingField;
    [Test] procedure OptionItemNeedsAGroup;
    [Test] procedure ThumbnailsAreAskedOnlyOnce;
    [Test] procedure PriceWithoutEndSendsNull;
  end;

implementation

uses
  RhemAliceFood.Desktop.TestSupport, RhemAliceFood.Desktop.Core.Fields;

type
  TFakeGateway = class(TInterfacedObject, ICatalogGateway)
  public
    ImageCalls: Integer;
    function Context: string;
    function Lookups: TJSONObject;
    function ListAll(const AResource: string): TJSONArray;
    procedure Save(const AResource, AId, ABody: string; const AVersion: Integer);
    function MainImage(const AProductId: string): TJSONObject;
    procedure ReplaceImage(const AProductId, AMediaType: string; const ABytes: TBytes; const APreviousId: string);
    procedure DeleteImage(const AImageId: string);
  end;

function TFakeGateway.Context: string;
begin
  Result := 'x';
end;

function TFakeGateway.Lookups: TJSONObject;
begin
  Result := nil;
end;

function TFakeGateway.ListAll(const AResource: string): TJSONArray;
begin
  Result := TJSONArray.Create;
end;

procedure TFakeGateway.Save(const AResource, AId, ABody: string; const AVersion: Integer);
begin
end;

function TFakeGateway.MainImage(const AProductId: string): TJSONObject;
begin
  Inc(ImageCalls);
  Result := nil;
end;

procedure TFakeGateway.ReplaceImage(const AProductId, AMediaType: string; const ABytes: TBytes;
  const APreviousId: string);
begin
end;

procedure TFakeGateway.DeleteImage(const AImageId: string);
begin
end;

procedure TCatalogControllerTests.Setup;
begin
  FGateway := TFakeGateway.Create;
end;

procedure TCatalogControllerTests.TearDown;
begin
  FGateway := nil;
end;

function TCatalogControllerTests.Provider: TFunc<ICatalogGateway>;
begin
  Result := function: ICatalogGateway
    begin
      Result := FGateway;
    end;
end;

function TCatalogControllerTests.Catalog: TCatalogController;
begin
  Result := TCatalogController.Create(TImmediateRunner.Create, TImmediateRunner.Create,
    TImmediateRunner.Create, Provider());
  Result.OnStatus := procedure(AText: string) begin end;
  Result.OnThumbnailsLoaded := procedure begin end;
end;

procedure TCatalogControllerTests.ProductReportsEveryMissingField;
var
  Controller: TCatalogController;
begin
  Controller := Catalog;
  try
    try
      Controller.ProductBody(Default(TProductForm), True).Free;
      Assert.Fail('esperava erro');
    except
      on E: EFieldError do
        Assert.AreEqual(4, Integer(Length(E.Hints)));
    end;
  finally
    Controller.Free;
  end;
end;

procedure TCatalogControllerTests.OptionItemNeedsAGroup;
var
  Controller: TOptionsController;
begin
  Controller := TOptionsController.Create(TImmediateRunner.Create, Provider());
  try
    Controller.Kind := okItem;
    Assert.WillRaise(
      procedure
      begin
        Controller.BuildBody(Default(TOptionForm)).Free;
      end, EFieldError);
  finally
    Controller.Free;
  end;
end;

procedure TCatalogControllerTests.ThumbnailsAreAskedOnlyOnce;
var
  Controller: TCatalogController;
begin
  Controller := Catalog;
  try
    Controller.LoadThumbnails(['p1', 'p2']);
    Controller.LoadThumbnails(['p1', 'p2']);
    Assert.AreEqual(2, TFakeGateway(FGateway).ImageCalls);
  finally
    Controller.Free;
  end;
end;

procedure TCatalogControllerTests.PriceWithoutEndSendsNull;
var
  Controller: TMenusController;
  Form: TPriceForm;
  Body: TJSONObject;
begin
  Controller := TMenusController.Create(TImmediateRunner.Create, TImmediateRunner.Create, nil);
  try
    Form := Default(TPriceForm);
    Form.ProductId := 'p1';
    Form.Amount := '12,50';
    Form.ValidFrom := EncodeDate(2026, 3, 1);
    Body := Controller.PriceBody(Form, True);
    try
      Assert.AreEqual('1250', Body.GetValue('amount_cents').Value);
      Assert.IsTrue(Body.GetValue('valid_until') is TJSONNull);
    finally
      Body.Free;
    end;
  finally
    Controller.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCatalogControllerTests);

end.
