program editor_mod;

{$mode delphi}

uses
  Interfaces, Forms,
  u_edit {GtaEditor}, u_updates;

{$R *.res}

begin
  Application.Scaled := False;
  Application.Initialize;
  Application.Title := 'SA:MP Konstruction: Map Editor';
  Application.CreateForm(TGtaEditor, GtaEditor);
  Application.Run;
  Relaunch;     // si se ha instalado una version nueva
end.
