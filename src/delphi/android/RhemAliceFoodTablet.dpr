program RhemAliceFoodTablet;

uses
  System.StartUpCopy,
  FMX.Forms,
  RhemAliceFoodTablet.Main in 'RhemAliceFoodTablet.Main.pas' {TabletForm};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TTabletForm, TabletForm);
  Application.Run;
end.
